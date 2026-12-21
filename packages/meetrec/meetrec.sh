# meetrec: local meeting recorder + transcriber (PipeWire + sherpa-onnx).
#
# Two tracks are recorded side by side: the default microphone ("me") and the monitor
# of the default sink ("others", i.e. everything the call plays). Both are cut into
# phrases by a VAD and recognised by GigaAM v4 (Russian + English, with punctuation).
# The call track is also split into speakers (pyannote segmentation + speaker
# embeddings), so every phrase gets my name (MEETREC_ME, default "Я") or the
# speaker's; the result is transcript.md.
# While recording, the name Zoom shows on the active speaker's video is read off the
# meeting window once a second (speakers.tsv), and each voice found by the diarization
# is named after whoever Zoom showed while that voice was talking.
#
#   meetrec start [name]   start recording into ~/Meetings/<date>_<time>[_name]
#   meetrec stop           stop and transcribe in the background
#   meetrec toggle         start or stop (bound to a key)
#   meetrec status         is a recording running, and where
#   meetrec last           path of the newest meeting directory
#   meetrec transcribe DIR (re)transcribe a meeting directory
#   meetrec setup          download the models now
#   meetrec watch          when a Zoom meeting opens, ask (a notification with buttons)
#                          whether to record it; a recording it starts stops with the meeting
#
# Environment: MEETREC_DIR (default ~/Meetings); MEETREC_ME, the name my own phrases
# get (the package sets the default); MEETREC_SPEAKERS=N when the number
# of other participants is known (otherwise it is guessed); MEETREC_KEEP_WAV=1 keeps
# the raw 16 kHz tracks next to the compressed audio.

set -euo pipefail

MEET_DIR="${MEETREC_DIR:-$HOME/Meetings}"
SPEAKERS="${MEETREC_SPEAKERS:-0}"
ME="${MEETREC_ME:-${MEETREC_ME_DEFAULT:-Я}}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/meetrec"
ASR_DIR="$DATA_DIR/sherpa-onnx-nemo-transducer-punct-giga-am-v4-ru-en-2026-11-28"
SEG_MODEL="$DATA_DIR/sherpa-onnx-pyannote-segmentation-3-0/model.onnx"
EMB_MODEL="$DATA_DIR/3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx"
VAD_MODEL="$DATA_DIR/silero_vad.onnx"
STATE="${XDG_RUNTIME_DIR:-/tmp}/meetrec.current"
ASK="${XDG_RUNTIME_DIR:-/tmp}/meetrec.ask"
REC_UNIT=meetrec-rec
RELEASES=https://github.com/k2-fsa/sherpa-onnx/releases/download

notify() { notify-send -a meetrec -i audio-input-microphone "$@" 2>/dev/null || true; }
log() { printf 'meetrec: %s\n' "$*" >&2; }

recording() { systemctl --user -q is-active "$REC_UNIT" 2>/dev/null; }

fetch() { # url dest
  [[ -s "$2" ]] && return 0
  log "downloading $(basename "$1")"
  curl -fL --retry 3 -C - -o "$2.part" "$1"
  mv "$2.part" "$2"
}

fetch_tar() { # url; unpacks into $DATA_DIR, the archive's top directory must match
  local name
  name="$(basename "$1" .tar.bz2)"
  [[ -d "$DATA_DIR/$name" ]] && return 0
  fetch "$1" "$DATA_DIR/$name.tar.bz2"
  tar -xjf "$DATA_DIR/$name.tar.bz2" -C "$DATA_DIR"
  rm -f "$DATA_DIR/$name.tar.bz2"
}

models_ready() { [[ -s "$ASR_DIR/encoder.int8.onnx" && -s "$SEG_MODEL" && -s "$EMB_MODEL" && -s "$VAD_MODEL" ]]; }

ensure_models() {
  mkdir -p "$DATA_DIR"
  # A transcription can start while the setup unit is still downloading; wait for it.
  exec 9>"$DATA_DIR/.lock"
  flock 9
  fetch_tar "$RELEASES/asr-models/$(basename "$ASR_DIR").tar.bz2"
  fetch_tar "$RELEASES/speaker-segmentation-models/sherpa-onnx-pyannote-segmentation-3-0.tar.bz2"
  fetch "$RELEASES/speaker-recongition-models/$(basename "$EMB_MODEL")" "$EMB_MODEL"
  fetch "$RELEASES/asr-models/silero_vad.onnx" "$VAD_MODEL"
  exec 9>&-
}

# Settings that the transient units must see too (they do not inherit our environment).
UNIT_ENV=(-E "MEETREC_DIR=$MEET_DIR" -E "MEETREC_ME=$ME" -E "MEETREC_SPEAKERS=$SPEAKERS" -E "MEETREC_KEEP_WAV=${MEETREC_KEEP_WAV:-0}")

cmd_start() {
  if recording; then log "already recording: $(cat "$STATE" 2>/dev/null)"; return 0; fi
  local name="${1:-}" dir
  name="${name//[^[:alnum:]_.-]/_}"
  dir="$MEET_DIR/$(date +%F_%H-%M-%S)${name:+_$name}"
  mkdir -p "$dir"
  printf '%s\n' "$dir" >"$STATE"
  systemd-run --user -q --collect "${UNIT_ENV[@]}" --unit="$REC_UNIT" \
    -p KillSignal=SIGINT -p TimeoutStopSec=15 \
    "$SELF" _record "$dir"
  notify "Запись началась" "$dir"
  log "recording into $dir"
  # Have the models ready by the time the meeting ends.
  if ! models_ready; then
    systemd-run --user -q --collect "${UNIT_ENV[@]}" --unit="meetrec-setup-$(date +%s)" "$SELF" setup || true
  fi
}

# Runs inside the transient meetrec-rec unit; SIGINT from `systemctl stop` reaches both
# pw-record processes, which then finalise their WAV headers.
cmd__record() {
  local dir="$1"
  "$SELF" _speakers "$dir" "$EPOCHREALTIME" &
  pw-record --rate 16000 --channels 1 --format s16 \
    -P '{ node.name = "meetrec-me" node.description = "meetrec mic" }' \
    "$dir/me.wav" &
  pw-record --rate 16000 --channels 1 --format s16 \
    -P '{ node.name = "meetrec-others" node.description = "meetrec call audio" stream.capture.sink = true }' \
    "$dir/others.wav" &
  wait
}

# The active speaker's name label in a Zoom meeting window (screenshot): in speaker
# view it is the only text that starts at the left edge of the video panel. Prints
# nothing when that is not unambiguous (gallery view, screen sharing with text, ...).
zoom_label() { # ppm png
  local x0
  # In a wide window the panel (grey 34 in the dark theme) sits in margins of the
  # window background (21); find where it starts on the middle row.
  x0="$(ffmpeg -nostdin -loglevel error -i "$1" -frames:v 1 -vf 'crop=iw:1:0:ih/2,format=gray' -f rawvideo - 2>/dev/null \
    | od -An -tu1 -v | awk '{ for (i = 1; i <= NF; i++) if (++x > 3 && $i >= 28) { print x - 1; exit } }')" || true
  ffmpeg -nostdin -loglevel error -y -i "$1" -frames:v 1 \
    -vf "crop=min(iw*35/100\,iw-${x0:-0}):ih-265:${x0:-0}:200,format=gray,lut=c0=255-clip((val-51)*255/153\,0\,255),scale=iw*3:ih*3:flags=lanczos" \
    "$2" 2>/dev/null || return 0
  tesseract "$2" - -l eng+rus --psm 11 tsv 2>/dev/null | awk -F'\t' '
    NR > 1 && $1 == 5 && $12 ~ /[^[:space:]]/ {
      k = $3 " " $4 " " $5
      if (!(k in left) || $7 < left[k]) left[k] = $7
      text[k] = k in text ? text[k] " " $12 : $12
    }
    END { for (k in left) if (left[k] < 120) { n++; t = text[k] } if (n == 1) print t }'
}

# Runs next to pw-record in the meetrec-rec unit: "seconds-since-start<TAB>name" for
# every frame in which the Zoom window shows whose video is on. Zoom runs under
# XWayland here, so its window can be read through X11 (xwin-grab).
cmd__speakers() { # dir start-epoch
  local out="$1/speakers.tsv" start="${2/./}" frame="${XDG_RUNTIME_DIR:-/tmp}/meetrec-frame" id now name
  [[ -n "${DISPLAY:-}" ]] || return 0
  export OMP_THREAD_LIMIT=1
  while sleep 1; do
    id="$(xwininfo -root -tree 2>/dev/null | awk '/\("zoom" "zoom"\)/ && /"(Zoom )?Meeting"/ { print $1; exit }')" || true
    [[ -n "$id" ]] || continue
    now="${EPOCHREALTIME/./}"
    xwin-grab "$id" >"$frame.ppm" 2>/dev/null || continue
    name="$(zoom_label "$frame.ppm" "$frame.png")"
    if [[ -n "$name" ]]; then
      printf '%d.%d\t%s\n' $(((now - start) / 1000000)) $(((now - start) / 100000 % 10)) "$name" >>"$out"
    fi
  done
}

cmd_stop() {
  if ! recording; then log "not recording"; return 0; fi
  local dir
  dir="$(cat "$STATE")"
  systemctl --user stop "$REC_UNIT"
  rm -f "$STATE"
  systemd-run --user -q --collect "${UNIT_ENV[@]}" --unit="meetrec-tx-$(date +%s)" -p Nice=10 \
    "$SELF" transcribe "$dir"
  notify "Запись остановлена" "Распознаю речь…"
  log "stopped; transcribing $dir (journalctl --user -u 'meetrec-tx-*' -f)"
}

cmd_toggle() { if recording; then cmd_stop; else cmd_start "$@"; fi; }

cmd_status() {
  if recording; then echo "recording: $(cat "$STATE")"; else echo "idle"; fi
}

cmd_last() { find "$MEET_DIR" -mindepth 1 -maxdepth 1 -type d | sort | tail -1; }

# "s -- e: text" lines from sherpa-onnx-vad-with-offline-asr -> "s<TAB>e<TAB>text",
# without the English fillers the ru-en model writes for "угу" and sighs.
asr() { # wav
  sherpa-onnx-vad-with-offline-asr --num-threads="$(nproc)" \
    --silero-vad-model="$VAD_MODEL" --silero-vad-min-silence-duration=0.4 \
    --encoder="$ASR_DIR/encoder.int8.onnx" --decoder="$ASR_DIR/decoder.onnx" \
    --joiner="$ASR_DIR/joiner.onnx" --tokens="$ASR_DIR/tokens.txt" \
    --model-type=nemo_transducer "$1" 2>/dev/null \
    | sed -E ':a; s/(^|[[:space:]:])(Mm-hmm|Mhm|Uh-huh|Ohh|Oh|Hmm|Uh|Um)[.,!?]*( |$)/\1/; ta; s/[[:space:]]+$//' \
    | sed -nE 's/^([0-9.]+) -- ([0-9.]+): (.*[^[:space:][:punct:]].*)$/\1\t\2\t\3/p'
}

# "s -- e speaker_NN" lines for the call track.
diarize() { # wav
  local clusters=(--clustering.cluster-threshold=0.85)
  ((SPEAKERS > 0)) && clusters=(--clustering.num-clusters="$SPEAKERS")
  sherpa-onnx-offline-speaker-diarization \
    --segmentation.pyannote-model="$SEG_MODEL" --embedding.model="$EMB_MODEL" \
    --segmentation.num-threads="$(nproc)" --embedding.num-threads="$(nproc)" \
    "${clusters[@]}" "$1" 2>/dev/null | grep -E '^[0-9.]+ -- [0-9.]+ speaker_'
}

# Gives each phrase of the call track the voice cluster that talks most during it
# (nearest one if none overlaps). A cluster is named after the Zoom label that was on
# screen during most of its phrases (OCR misreads are outvoted). The label trails the
# audio, by a second up to 15 s or so (seen on a daily: Gleb started at 805 s, his
# label came at 818 s), so it is first shifted by the lag under which labels and
# clusters agree best (mutual information); with too few labels to tell, by 1 s. A phrase of a cluster that got no name takes
# the label on screen during that phrase, if one name holds it most of the time: the
# label alone is not trusted over a named cluster, since it can stay on one person
# while another talks. Unnamed clusters with under 8 s of speech in all are mostly
# stray "угу"s and noise, so the rest of their phrases are "Кто-то"; the remaining
# clusters are numbered in order of their first phrase, unless someone handed the word
# to them by name ("передаю слово Максиму") and I did not speak in between.
label_speakers() { # diar-file asr-file speakers-file my-asr-file
  # A UTF-8 locale whatever the unit runs with, so that Cyrillic letters are letters.
  LC_ALL=C.UTF-8 awk -F'\t' '
    BEGIN {
      split("А В Е К М Н О Р С Т Х а в е к м н о р с т х у", cyr, " ")
      split("A B E K M H O P C T X a b e k m h o p c t x y", lat, " ")
    }
    function clean(x) {
      sub(/^[-[:space:][:digit:]\/\\|.,:;!?*_~=+<>"`@#$%^&]+/, "", x); sub(/[[:space:]|]+$/, "", x)
      # A stray letter before the name is a misread icon (mic, hand): "Я A-CTO", "Y Artem".
      if (x ~ /^[^[:space:]][[:space:]]+[^[:space:]][^[:space:]]/) sub(/^[^[:space:]][[:space:]]+/, "", x)
      return x
    }
    function valid(x,   i) {
      if (length(x) < 2 || x ~ /[\/\\{}<>=;@#$%^&*_~`"|]|[[]|[]]/) return 0
      for (i = 1; i + 3 <= length(x); i++)
        if (substr(x, i, 1) == substr(x, i + 1, 1) && substr(x, i, 1) == substr(x, i + 2, 1) && substr(x, i, 1) == substr(x, i + 3, 1)) return 0
      return 1
    }
    # The name in "передаю слово Косте" back in the nominative, or the matching Zoom
    # label ("Дане" -> "Данил").
    function called(x,   st, c) {
      st = x; sub(/(у|ю|е|и)$/, "", st)
      for (c in cand) if (index(disp[c], st) == 1 && length(st) >= 3) return disp[c]
      if (x ~ /(а|е|и|о|у|я)ю$/) sub(/ю$/, "й", x)
      else if (x ~ /ю$/) sub(/ю$/, "ь", x)
      else if (x ~ /у$/) sub(/у$/, "", x)
      else if (x ~ /(т|н|с|л)е$/) sub(/е$/, "я", x)
      else if (x ~ /е$/) sub(/е$/, "а", x)
      return x
    }
    # "передаю слово Косте", "передаю Саше", "слово Артёму передаём" -> "Косте"
    function handed(t,   g) {
      if (match(t, /(П|п)ереда[^[:space:]]*[[:space:]]+((слово|эстафету|микрофон)[[:space:]]+)?([[:upper:]][^[:space:][:punct:]]+)/, g)) return g[4]
      if (match(t, /слово[[:space:]]+([[:upper:]][^[:space:][:punct:]]+)[[:space:]]+переда/, g)) return g[1]
      return ""
    }
    function handover(x, t, k,   i) {
      if (ps[k] - t > 15) return
      for (i = 1; i <= nm; i++) if (ms[i] > t && ms[i] < ps[k]) return
      hv[pl[k], x]++; hw[x]
    }
    function key(x,   i) { # spelling-insensitive: OCR mixes up Cyrillic and Latin look-alikes
      gsub(/[[:space:][:punct:]]/, "", x)
      for (i in cyr) gsub(cyr[i], lat[i], x)
      return tolower(x)
    }
    FILENAME == ARGV[1] { split($0, f, " "); ds[n] = f[1]; de[n] = f[3]; sp[n] = f[4]; n++; next }
    FILENAME == ARGV[3] {
      x = clean($2)
      if (!valid(x)) next
      ot[++no] = $1; ok[no] = key(x); spell[ok[no], x]++
      if (spell[ok[no], x] > bs[ok[no]]) { bs[ok[no]] = spell[ok[no], x]; disp[ok[no]] = x }
      next
    }
    FILENAME == ARGV[4] { ms[++nm] = $1; me[nm] = $2; mt[nm] = $3; next }
    {
      s = $1; e = $2; delete ov; best = ""; bo = 0
      for (i = 0; i < n; i++) {
        o = (e < de[i] ? e : de[i]) - (s > ds[i] ? s : ds[i])
        if (o > 0) ov[sp[i]] += o
      }
      for (k in ov) if (ov[k] > bo) { bo = ov[k]; best = k }
      if (best == "") {
        bd = 1e9
        for (i = 0; i < n; i++) {
          d = ds[i] > e ? ds[i] - e : (s > de[i] ? s - de[i] : 0)
          if (d < bd) { bd = d; best = sp[i] }
        }
      }
      m++; ps[m] = s; pe[m] = e; pt[m] = $3; pl[m] = best; talk[best] += e - s
    }
    END {
      lag = 1; bmi = -1
      for (d = 0; d <= 30; d += 0.5) {
        delete jn; delete na; delete nb; nn = 0; mi = 0
        for (i = 1; i <= no; i++)
          for (k = 0; k < n; k++)
            if (ot[i] - d >= ds[k] && ot[i] - d <= de[k]) { jn[ok[i], sp[k]]++; na[ok[i]]++; nb[sp[k]]++; nn++; break }
        for (x in jn) { split(x, q, SUBSEP); mi += jn[x] / nn * log(jn[x] * nn / (na[q[1]] * nb[q[2]])) }
        if (d == 1) mi1 = mi
        if (mi > bmi) { bmi = mi; bd = d }
      }
      if (no >= 50 && bmi > 1.05 * mi1) lag = bd
      printf "meetrec: Zoom labels trail the audio by %s s\n", lag > "/dev/stderr"
      for (j = 1; j <= m; j++) {
        l = pl[j]; delete pv; ns = 0
        for (i = 1; i <= no; i++)
          if (ot[i] >= ps[j] + lag && ot[i] <= pe[j] + lag) { votes[l, ok[i]]++; seen[l]++; cand[ok[i]]; pv[ok[i]]++; ns++ }
        # The label during this phrase, if one name holds it most of the time.
        bv = 0
        for (c in pv) if (pv[c] > bv) { bv = pv[c]; lab[j] = c }
        if (bv < 0.6 * ns) delete lab[j]
        nlab[j] = bv
      }
      for (l in talk) {
        bv = 0
        for (c in cand) if (votes[l, c] > bv) { bv = votes[l, c]; name[l] = disp[c] }
        if (bv < 3 || bv < 0.4 * seen[l]) delete name[l]
      }
      # Hand-overs, in my phrases and in the call: the next voice in the call within
      # 15 s is the one named, unless I spoke in between.
      for (j = 1; j < m; j++) {
        if (!(x = handed(pt[j]))) continue
        for (k = j + 1; k <= m && pl[k] == pl[j]; k++) ;
        if (k <= m) handover(x, pe[j], k)
      }
      for (i = 1; i <= nm; i++) {
        if (!(x = handed(mt[i]))) continue
        for (k = 1; k <= m && ps[k] <= me[i]; k++) ;
        if (k <= m) handover(x, me[i], k)
      }
      for (l in talk) {
        bv = 0
        for (x in hw) if (hv[l, x] > bv) { bv = hv[l, x]; hname[l] = called(x) }
      }
      for (j = 1; j <= m; j++) {
        l = pl[j]
        if ((j in lab) && nlab[j] >= 2 && pe[j] - ps[j] >= 3) who = disp[lab[j]]
        else if (l in name) who = name[l]
        else if (j in lab) who = disp[lab[j]]
        else if (l in hname) who = hname[l]
        else if (l == "") who = "Собеседник"
        else if (talk[l] < 8) who = "Кто-то"
        else { if (!(l in num)) num[l] = ++k2; who = "Спикер " num[l] }
        print ps[j] "\t" pe[j] "\t" who "\t" pt[j]
      }
    }' "$1" "$2" "$3" "$4"
}

# Phrases of all speakers by time; one speaker's phrases are glued into a paragraph
# unless there is a long pause between them.
render() {
  sort -t$'\t' -k1,1g | awk -F'\t' '
    function hms(t) { t = int(t); return sprintf("%02d:%02d:%02d", t / 3600, t % 3600 / 60, t % 60) }
    $3 == who && $1 - end < 4 { text = text " " $4; end = $2; next }
    { if (who != "") print "**[" hms(from) "] " who ":** " text "\n"; who = $3; from = $1; end = $2; text = $4 }
    END { if (who != "") print "**[" hms(from) "] " who ":** " text }'
}

cmd_transcribe() {
  local dir="${1:?usage: meetrec transcribe DIR}" t
  dir="$(realpath "$dir")"
  ensure_models
  work="$(mktemp -d)" # global: the EXIT trap runs after this function returns
  trap 'rm -rf "$work"' EXIT

  # Plain 16 kHz mono PCM for sherpa-onnx (it rejects extended WAV headers); an old
  # meeting whose raw tracks are gone is split back out of audio.ogg.
  for t in me others; do
    if [[ -f "$dir/$t.wav" ]]; then
      ffmpeg -nostdin -loglevel error -y -i "$dir/$t.wav" -ac 1 -ar 16000 -c:a pcm_s16le -bitexact -map_metadata -1 "$work/$t.wav"
    fi
  done
  if [[ ! -f "$work/me.wav" && -f "$dir/audio.ogg" ]]; then
    ffmpeg -nostdin -loglevel error -y -i "$dir/audio.ogg" \
      -filter_complex '[0:a]channelsplit=channel_layout=stereo[l][r]' \
      -map '[l]' -ac 1 -ar 16000 -c:a pcm_s16le -bitexact -map_metadata -1 "$work/me.wav" \
      -map '[r]' -ac 1 -ar 16000 -c:a pcm_s16le -bitexact -map_metadata -1 "$work/others.wav"
  fi

  : >"$work/all.tsv"
  if [[ -f "$work/me.wav" ]]; then
    log "recognising me"
    asr "$work/me.wav" >"$work/me.tsv"
    awk -F'\t' -v OFS='\t' -v me="$ME" '{ print $1, $2, me, $3 }' "$work/me.tsv" >>"$work/all.tsv"
  else
    : >"$work/me.tsv"
  fi
  if [[ -f "$work/others.wav" ]]; then
    log "recognising the call"
    asr "$work/others.wav" >"$work/others.tsv"
    log "telling speakers apart"
    diarize "$work/others.wav" >"$work/diar.txt" || true
    [[ -f "$dir/speakers.tsv" ]] && cp "$dir/speakers.tsv" "$work/speakers.tsv" || : >"$work/speakers.tsv"
    label_speakers "$work/diar.txt" "$work/others.tsv" "$work/speakers.tsv" "$work/me.tsv" >>"$work/all.tsv"
  fi

  {
    printf '# Встреча %s\n\n' "$(basename "$dir")"
    render <"$work/all.tsv"
  } >"$dir/transcript.md"
  cp "$work/all.tsv" "$dir/segments.tsv"
  rm -f "$dir/me.json" "$dir/others.json"

  # One stereo file to listen to (left: me, right: the call); the raw tracks go.
  if [[ -f "$dir/me.wav" && -f "$dir/others.wav" ]]; then
    ffmpeg -nostdin -loglevel error -y -i "$dir/me.wav" -i "$dir/others.wav" \
      -filter_complex '[0:a][1:a]amerge=inputs=2[a]' -map '[a]' \
      -c:a libopus -b:a 48k "$dir/audio.ogg"
  fi
  if [[ "${MEETREC_KEEP_WAV:-0}" != 1 && -s "$dir/audio.ogg" ]]; then
    rm -f "$dir/me.wav" "$dir/others.wav"
  fi

  notify "Транскрипт готов" "$dir/transcript.md"
  log "done: $dir/transcript.md"
}

cmd_setup() { ensure_models; log "models ready in $DATA_DIR"; }

# A Zoom meeting is open while the Zoom client has an audio stream (capture or
# playback). It must be seen for a few polls in a row before recording starts, and be
# gone for a while before it stops, so ringtones and short glitches do not count.
zoom_in_call() {
  pw-dump 2>/dev/null | jq -e 'any(.[];
      .type == "PipeWire:Interface:Node"
      and ((.info.props["application.name"] // "") | test("zoom"; "i"))
      and ((.info.props["media.class"] // "") | test("^Stream/(Input|Output)/Audio")))' >/dev/null
}

# The question "record this meeting?": a notification with two buttons. notify-send
# waits for the answer in the background; it prints the notification id, then the
# chosen action (nothing when the notification is closed without one) into $ASK.
ask_record() {
  rm -f "$ASK" "$ASK.part"
  { notify-send -a meetrec -i audio-input-microphone -u critical -t 0 -p \
      -A rec="Записывать" -A skip="Не записывать" \
      "Встреча в Zoom" "Записать и расшифровать?" >"$ASK.part" 2>/dev/null || true
    # Gone when ask_close took the question back.
    mv -f "$ASK.part" "$ASK" 2>/dev/null || true; } &
}

# The answer: rec, skip (also a dismissed question) or nothing yet.
ask_answer() {
  [[ -e "$ASK" ]] || return 0
  [[ "$(sed -n 2p "$ASK")" == rec ]] && echo rec || echo skip
}

# Take back a question nobody answered (the meeting ended, a recording began by hand).
ask_close() {
  local id
  id="$(sed -n 1p "$ASK.part" 2>/dev/null)"
  [[ "$id" =~ ^[0-9]+$ ]] && busctl --user call org.freedesktop.Notifications \
    /org/freedesktop/Notifications org.freedesktop.Notifications CloseNotification u "$id" \
    >/dev/null 2>&1
  rm -f "$ASK" "$ASK.part"
}

cmd_watch() {
  # asked: 0 not yet for this meeting, 1 the question is up, 2 answered.
  local seen=0 gone=0 auto=0 asked=0 answer
  # A rebuild restarts the watcher mid-meeting; a Zoom recording it finds running is
  # one an earlier watcher started, so it is still stopped when the meeting ends.
  if recording && [[ "$(cat "$STATE" 2>/dev/null)" == *_zoom ]]; then auto=1; fi
  trap 'ask_close; exit 0' TERM INT
  log "watching for Zoom meetings"
  while sleep 3; do
    if zoom_in_call; then
      gone=0; seen=$((seen + 1))
      if ((seen >= 3 && asked == 0)); then
        if recording; then asked=2; else ask_record; asked=1; fi
      elif ((asked == 1)); then
        answer="$(ask_answer)"
        if [[ "$answer" == rec ]]; then
          recording || { cmd_start zoom; auto=1; }
          asked=2
        elif [[ -n "$answer" ]]; then
          log "not recording this meeting"; asked=2
        elif recording; then
          ask_close; asked=2
        fi
      fi
    else
      seen=0; gone=$((gone + 1))
      if ((gone >= 7)); then
        # The meeting is over: the next one is asked about again.
        ((asked == 1)) && ask_close
        asked=0
        # Only stop what the watcher started; a manual recording is left alone.
        if ((auto)) && recording; then cmd_stop; fi
        auto=0
      fi
      recording || auto=0
    fi
  done
}

# Absolute path: the transient units re-run this script and do not share our PATH.
SELF="$(realpath "$0")"
cmd="${1:-status}"
shift || true
case "$cmd" in
  start | stop | toggle | status | last | transcribe | setup | watch | _record | _speakers)
    "cmd_${cmd}" "$@" ;;
  *) sed -n '2,/^$/s/^# \{0,1\}//p' "$SELF" >&2; exit 2 ;;
esac
