# Lumen — zsh theme
# Source this at the end of ~/.zshrc, after the plugins:
#   source ~/.config/zsh/lumen.zsh

# Prompt ----------------------------------------------------------------
if [[ -o interactive ]] && (( $+commands[starship] )) && (( ! $+functions[starship_precmd] && ! $+functions[prompt_starship_precmd] )); then
  eval "$(starship init zsh)"
fi

# One refraction per screen: once a command runs, its prompt folds to a grey
# chevron, so only the live prompt carries colour.
# Turn off with LUMEN_TRANSIENT=0 before sourcing.
if [[ -o interactive && ${LUMEN_TRANSIENT:-1} == 1 && ${widgets[zle-line-init]:-} != user:_lumen_line_init ]]; then
  # Keep whatever line-init hook another plugin has installed
  (( $+widgets[zle-line-init] )) && zle -A zle-line-init _lumen_prev_line_init

  _lumen_line_init() {
    emulate -L zsh
    (( $+widgets[_lumen_prev_line_init] )) && zle _lumen_prev_line_init
    [[ $CONTEXT == start ]] || return 0

    local -i ret
    while true; do
      zle .recursive-edit
      ret=$?
      # Ctrl-D on an empty line closes the shell, as usual
      [[ $ret == 0 && $KEYS == $'\4' ]] || break
      [[ -o ignore_eof ]] || exit 0
    done

    local saved_prompt=$PROMPT saved_rprompt=$RPROMPT
    PROMPT='%F{#808080}❯%f ' RPROMPT=''
    # An unaccepted suggestion was not part of the command
    POSTDISPLAY=''
    zle .reset-prompt
    PROMPT=$saved_prompt RPROMPT=$saved_rprompt

    if (( ret )); then
      zle .send-break
    else
      zle .accept-line
    fi
    return ret
  }
  zle -N zle-line-init _lumen_line_init
fi

# Line editor -----------------------------------------------------------
zle_highlight=(
  'region:bg=#2E2E2E,fg=#FFFFFF'
  'isearch:bg=#5A5A5A,fg=#FFFFFF'
  'special:fg=#808080'
  'suffix:fg=#FFFFFF,bold'
  'paste:none'
)

# zsh-autosuggestions
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#808080'

# zsh-history-substring-search
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_FOUND='bg=#5A5A5A,fg=#FFFFFF'
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_NOT_FOUND='fg=#808080,underline'

# zsh-syntax-highlighting / fast-syntax-highlighting use the same four steps
# as the editor: white, code grey, muted, subtle. An unknown command is
# dimmed and underlined, not red.
typeset -gA ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES+=(
  default                        'fg=#D4D4D4'
  command                        'fg=#FFFFFF,bold'
  builtin                        'fg=#FFFFFF,bold'
  function                       'fg=#FFFFFF,bold'
  alias                          'fg=#FFFFFF,bold'
  suffix-alias                   'fg=#FFFFFF,bold'
  global-alias                   'fg=#FFFFFF'
  hashed-command                 'fg=#FFFFFF,bold'
  precommand                     'fg=#FFFFFF'
  reserved-word                  'fg=#FFFFFF,bold'
  unknown-token                  'fg=#808080,underline'
  commandseparator               'fg=#808080'
  redirection                    'fg=#808080'
  path                           'fg=#D4D4D4,underline'
  path_prefix                    'fg=#D4D4D4'
  autodirectory                  'fg=#D4D4D4,underline'
  globbing                       'fg=#FFFFFF'
  history-expansion              'fg=#FFFFFF'
  single-hyphen-option           'fg=#A1A1A1'
  double-hyphen-option           'fg=#A1A1A1'
  single-quoted-argument         'fg=#A1A1A1'
  double-quoted-argument         'fg=#A1A1A1'
  dollar-quoted-argument         'fg=#A1A1A1'
  back-quoted-argument           'fg=#A1A1A1'
  dollar-double-quoted-argument  'fg=#FFFFFF'
  back-double-quoted-argument    'fg=#FFFFFF'
  back-dollar-quoted-argument    'fg=#FFFFFF'
  assign                         'fg=#D4D4D4'
  named-fd                       'fg=#808080'
  numeric-fd                     'fg=#808080'
  comment                        'fg=#808080'
  bracket-error                  'fg=#FFFFFF,underline'
  bracket-level-1                'fg=#A1A1A1'
  bracket-level-2                'fg=#808080'
  bracket-level-3                'fg=#A1A1A1'
  bracket-level-4                'fg=#808080'
  cursor-matchingbracket         'bg=#5A5A5A,fg=#FFFFFF'
)

# Lists and completion --------------------------------------------------
# Directories are bright, files are quiet, links are underlined.
export LS_COLORS='rs=0:no=0:fi=38;2;161;161;161:di=1;38;2;255;255;255:ln=4;38;2;212;212;212:or=9;38;2;128;128;128:mi=9;38;2;128;128;128:ex=38;2;255;255;255:pi=38;2;128;128;128:so=38;2;128;128;128:bd=38;2;128;128;128:cd=38;2;128;128;128:su=1;38;2;255;255;255:sg=1;38;2;255;255;255:tw=1;38;2;255;255;255:ow=1;38;2;255;255;255:st=1;38;2;255;255;255'

# eza: metadata steps back, git marks are the only colour (reset: no colours per file type)
export EZA_COLORS='reset:ur=38;5;8:uw=38;5;8:ux=38;5;8:ue=38;5;8:gr=38;5;8:gw=38;5;8:gx=38;5;8:tr=38;5;8:tw=38;5;8:tx=38;5;8:sn=38;5;7:sb=38;5;7:uu=38;5;8:un=38;5;8:gu=38;5;8:gn=38;5;8:da=38;5;8:hd=38;5;8:xx=38;5;8:ga=32:gm=34:gd=34:gv=34:gt=34:gc=31'

zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS} 'ma=48;2;46;46;46;38;2;255;255;255'
zstyle ':completion:*:descriptions' format '%F{#808080}%U%d%u%f'
zstyle ':completion:*:messages' format '%F{#A1A1A1}%d%f'
zstyle ':completion:*:warnings' format '%F{#808080}No matches%f'

# fzf -------------------------------------------------------------------
# Later --color entries win, so sourcing twice is harmless.
_lumen_fzf='--color=dark,bg:#0A0A0A,bg+:#161616,fg:#A1A1A1,fg+:#FFFFFF:regular,hl:#FFFFFF:underline,hl+:#FFFFFF:regular:underline,border:#2E2E2E,separator:#222222,scrollbar:#5A5A5A,label:#808080,query:#FFFFFF:regular,prompt:#808080,pointer:#FFFFFF,marker:#FFFFFF,spinner:#808080,info:#808080,header:#808080,gutter:#0A0A0A'
[[ ${FZF_DEFAULT_OPTS:-} == *"$_lumen_fzf"* ]] || export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }$_lumen_fzf"
unset _lumen_fzf
