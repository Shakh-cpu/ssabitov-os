# ===== Терминал Ssabitov (zsh) =====
HISTFILE=~/.zsh_history; HISTSIZE=50000; SAVEHIST=50000
setopt share_history hist_ignore_dups hist_ignore_space hist_reduce_blanks inc_append_history
setopt autocd auto_pushd pushd_ignore_dups interactive_comments extended_glob no_beep prompt_subst
zmodload zsh/datetime 2>/dev/null

# ---- автодополнение: меню со стрелками, подсветка, регистр не важен ----
autoload -Uz compinit
# дампы обновляем раз в сутки — запуск терминала остаётся мгновенным
_zd=~/.cache/zcompdump; mkdir -p ~/.cache
if [[ -n $_zd(#qN.mh-24) ]]; then compinit -C -d $_zd; else compinit -d $_zd; fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zа-я}={A-ZА-Я}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*:descriptions' format '%F{75}── %d ──%f'
zstyle ':completion:*:warnings' format '%F{203}ничего не найдено%f'
zstyle ':completion:*' group-name ''
zstyle ':completion:*' use-cache yes; zstyle ':completion:*' cache-path ~/.cache/zcomp

# ---- клавиши ----
bindkey -e
bindkey '^[[H' beginning-of-line; bindkey '^[[F' end-of-line; bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word; bindkey '^[[1;5D' backward-word; bindkey '^[[Z' reverse-menu-complete
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search; zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search; bindkey '^[[B' down-line-or-beginning-search   # ↑↓ ищут по уже набранному началу
sudo-prefix() { [[ $BUFFER == sudo\ * ]] && BUFFER=${BUFFER#sudo } || BUFFER="sudo $BUFFER"; CURSOR=${#BUFFER}; }
zle -N sudo-prefix; bindkey '\e\e' sudo-prefix                                              # Esc Esc — добавить/убрать sudo

# ---- цвета ----
export LS_COLORS='di=1;38;5;75:ln=38;5;80:ex=1;38;5;114:so=35:pi=33:bd=33:cd=33:*.zip=38;5;203:*.tar=38;5;203:*.gz=38;5;203:*.xz=38;5;203:*.7z=38;5;203:*.png=38;5;141:*.jpg=38;5;141:*.jpeg=38;5;141:*.webp=38;5;141:*.mp4=38;5;176:*.mkv=38;5;176:*.mp3=38;5;176:*.flac=38;5;176:*.md=38;5;180:*.txt=38;5;180'
export GREP_COLORS='mt=1;38;5;215' LESS='-R --mouse' MANPAGER='less -R'
export LESS_TERMCAP_md=$'\e[1;38;5;75m' LESS_TERMCAP_us=$'\e[4;38;5;114m' LESS_TERMCAP_me=$'\e[0m' LESS_TERMCAP_ue=$'\e[0m'
export EDITOR=nano PAGER=less

# ---- приглашение: user@host:путь  ветка  $   (справа — код ошибки, время работы, часы) ----
autoload -Uz vcs_info
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' formats ' %F{141} %b%f'
zstyle ':vcs_info:git:*' actionformats ' %F{141} %b%f %F{203}(%a)%f'
_ssb_t0=0; _ssb_dur=''
preexec() { _ssb_t0=$EPOCHREALTIME; }
precmd() {
  local rc=$?
  vcs_info
  _ssb_dur=''
  if (( _ssb_t0 )); then
    local d=$(( EPOCHREALTIME - _ssb_t0 )); _ssb_t0=0
    if (( d >= 3 )); then
      local s=${d%.*}
      if (( s >= 3600 )); then _ssb_dur="$((s/3600))ч $((s%3600/60))м"
      elif (( s >= 60 )); then _ssb_dur="$((s/60))м $((s%60))с"
      else _ssb_dur="${s}с"; fi
      _ssb_dur="%F{180}${_ssb_dur}%f "
    fi
  fi
  _ssb_rc=''
  (( rc )) && _ssb_rc="%F{203}✘ $rc%f "
  print -Pn "\e]2;%n@%m: %~\a"                     # заголовок окна = «user@host: путь»
}
PROMPT='%B%F{114}%n@%m%f%b:%B%F{75}%~%f%b${vcs_info_msg_0_} %(!.%F{203}#.%F{114}$)%f '
RPROMPT='${_ssb_rc}${_ssb_dur}%F{245}%D{%H:%M}%f'
PROMPT2='%F{245}… %f'
TRAPWINCH() { zle && zle reset-prompt 2>/dev/null }

# ---- команда не найдена — по-русски и с подсказкой ----
command_not_found_handler() { print -P "%F{203}zsh:%f команда не найдена: %B$1%b"; return 127 }

# ---- псевдонимы ----
alias ls='ls --color=auto --group-directories-first' ll='ls -lAh --color=auto --group-directories-first' la='ls -A --color=auto'
alias grep='grep --color=auto' diff='diff --color=auto' ip='ip -color=auto' ..='cd ..' ...='cd ../..' ....='cd ../../..'
alias df='df -h' du='du -h' free='free -h' mkdir='mkdir -p' cp='cp -i' mv='mv -i'
alias open='ssabitov-open' files='ssabitov-run files' update='ssabitov-update' c='clear'
alias gs='git status -sb' gl='git log --oneline --graph --decorate -20' gd='git diff' ga='git add' gc='git commit' gp='git push'
mkcd() { mkdir -p -- "$1" && cd -- "$1"; }
extract() { case $1 in *.tar.*|*.tgz|*.tbz2|*.txz|*.zip|*.7z|*.rar|*.gz|*.xz|*.zst) bsdtar -xvf "$1";; *) echo "не знаю такой формат: $1";; esac }

# ---- подсказки по истории (серым) и подсветка команд — лёгкие плагины, если установлены ----
for f in /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do [[ -r $f ]] && { source $f; break }; done
ZSH_AUTOSUGGEST_STRATEGY=(history completion); ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=240'; ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200
bindkey '^[[1;5C' forward-word; bindkey '^ ' autosuggest-accept
ZSH_HIGHLIGHT_HIGHLIGHTERS=(main)
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[command]='fg=114,bold'; ZSH_HIGHLIGHT_STYLES[builtin]='fg=114,bold'; ZSH_HIGHLIGHT_STYLES[alias]='fg=114,bold'
ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=203,bold'; ZSH_HIGHLIGHT_STYLES[path]='fg=75,underline'
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=180'; ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=180'
ZSH_HIGHLIGHT_STYLES[commandseparator]='fg=141'; ZSH_HIGHLIGHT_STYLES[globbing]='fg=215'
for f in /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do [[ -r $f ]] && { source $f; break }; done

# ---- приветствие: сведения о системе один раз за сеанс (первое окно терминала) ----
_ff=${XDG_RUNTIME_DIR:-/tmp}/ssabitov-ff
if [[ -n $WAYLAND_DISPLAY && ! -e $_ff ]] && command -v fastfetch >/dev/null; then : > $_ff; fastfetch; fi
unset _ff _zd
