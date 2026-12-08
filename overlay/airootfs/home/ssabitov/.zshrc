# ===== Терминал Ssabitov =====
HISTFILE=~/.zsh_history; HISTSIZE=20000; SAVEHIST=20000
setopt share_history hist_ignore_dups hist_ignore_space autocd interactive_comments
autoload -Uz compinit && compinit -d ~/.cache/zcompdump
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zа-я}={A-ZА-Я}'
bindkey -e
bindkey '^[[H' beginning-of-line; bindkey '^[[F' end-of-line; bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word; bindkey '^[[1;5D' backward-word
# подсказка с веткой git
autoload -Uz vcs_info; precmd() { vcs_info }
zstyle ':vcs_info:git:*' formats ' %F{141} %b%f'
setopt prompt_subst
PROMPT='%F{39}%n%f %F{245}%~%f${vcs_info_msg_0_} %(?.%F{39}.%F{203})❯%f '
alias ls='ls --color=auto' ll='ls -lah --color=auto' la='ls -A --color=auto'
alias grep='grep --color=auto' open='ssabitov-open' files='ssabitov-run files'
alias update='ssabitov-update'
[ -z "$SSABITOV_FF" ] && [ -n "$WAYLAND_DISPLAY" ] && export SSABITOV_FF=1 && fastfetch
