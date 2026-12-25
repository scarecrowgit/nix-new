# sudo asks for the password in the English keyboard layout (a password typed in the Russian one
# is wrong). niri switches the layout; without niri, without an English layout or without an answer
# in a moment nothing happens, and sudo runs all the same.

# Switch the keyboard to the English layout, found by its name ("English (US)").
_ashd_english_layout() {
  emulate -L zsh
  [[ -n $NIRI_SOCKET ]] || return 0
  local out names current
  local -i i
  out=$(command timeout 0.5 niri msg -j keyboard-layouts 2>/dev/null) || return 0
  # {"names":["English (US)","Russian"],"current_idx":1}
  [[ $out == *'"names":["'*'"]'* && $out == *'"current_idx":'<->* ]] || return 0
  current=${${out##*'"current_idx":'}%%[^0-9]*}
  names=${${out#*'"names":["'}%%'"]'*}
  local -a list=("${(@s:",":)names}")
  [[ $list[current+1] == English* ]] && return 0
  i=$list[(I)English*]
  (( i )) || return 0
  command timeout 0.5 niri msg action switch-layout $(( i - 1 )) >/dev/null 2>&1
  return 0
}

sudo() {
  # `-n` never asks and starts no face scan: it fails when a password (or the face) is due.
  command sudo -n true 2>/dev/null </dev/null || _ashd_english_layout
  command sudo "$@"
}
