# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="robbyrussell"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(git)
plugins=(autoswitch_virtualenv zsh-syntax-highlighting $plugins)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='nvim'
# fi
export EDITOR='vim'

# Compilation flags
# export ARCHFLAGS="-arch $(uname -m)"

# Set personal aliases, overriding those provided by Oh My Zsh libs,
# plugins, and themes. Aliases can be placed here, though Oh My Zsh
# users are encouraged to define aliases within a top-level file in
# the $ZSH_CUSTOM folder, with .zsh extension. Examples:
# - $ZSH_CUSTOM/aliases.zsh
# - $ZSH_CUSTOM/macos.zsh
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"
source /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet

export PATH="$(brew --prefix python)/libexec/bin:$PATH"
alias python='python3'
alias zshrc='vim ~/.zshrc && source ~/.zshrc'
alias sshconfig='vim ~/.ssh/config'
alias dev='cd ~/Develop/ && ls'
alias play='cd ~/Develop/playground'
alias pylint='python3 -m pylint'
alias lint='isort . && black . && pylint .'


export PATH=$PATH:/Users/lukael/.spicetify
eval "$(fnm env --use-on-cd --shell zsh)"
export CODER_NO_VERSION_WARNING=true

# ------------------------------------------------------------
# Remote path completion and command wrapper for:
#   code <ssh-config-host> <remote-path>
#
# Examples:
#   code work
#   code work /home/lukael/data/project
#   code rack1 /data/app
#   code ./
# ------------------------------------------------------------

# SSH timeout used by remote path completion.
# Lower it for faster failure, or increase it for slow networks.
VSCODE_REMOTE_COMPLETION_TIMEOUT="${VSCODE_REMOTE_COMPLETION_TIMEOUT:-2}"

# Default remote directory used when no path has been typed yet.
VSCODE_REMOTE_DEFAULT_DIR="${VSCODE_REMOTE_DEFAULT_DIR:-/home/lukael/data}"

# Load completion support only when it is not available yet.
autoload -Uz compinit
if ! typeset -f compdef >/dev/null 2>&1; then
  compinit
fi

# Read SSH aliases from ~/.ssh/config only.
# Included configuration files are intentionally ignored.
# Wildcard and negated Host patterns are excluded.
__vscode_ssh_hosts() {
  emulate -L zsh

  local config="${HOME}/.ssh/config"
  [[ -r "$config" ]] || return 0

  awk '
    /^[[:space:]]*[Hh][Oo][Ss][Tt][[:space:]]+/ {
      sub(/#.*/, "")

      for (i = 2; i <= NF; i++) {
        if ($i !~ /[*?!]/) {
          print $i
        }
      }
    }
  ' "$config"
}

# Apply color rules only to the actual SSH host aliases.
__vscode_configure_host_colors() {
  emulate -L zsh
  setopt extendedglob

  local host
  local -a rules

  zmodload -i zsh/complist

  for host in "${(@f)$(__vscode_ssh_hosts)}"; do
    rules+=("=${(b)host}=1;35")
  done

  # The final empty rule retains zsh's default file and directory colors.
  zstyle ':completion:*:*:code:*:ssh-hosts' list-colors \
    "${rules[@]}" ''
}

__vscode_configure_host_colors

# Keep SSH hosts in a separate completion group.
zstyle ':completion:*:*:code:*:ssh-hosts' group-name ssh-hosts
zstyle ':completion:*:*:code:*:*' group-order ssh-hosts -default-

# Return success when the argument is a Host declared in ~/.ssh/config.
__vscode_is_ssh_host() {
  emulate -L zsh

  local target="$1"
  local -a hosts

  hosts=("${(@f)$(__vscode_ssh_hosts)}")

  (( ${hosts[(Ie)$target]} ))
}

# Complete SSH hosts defined directly in ~/.ssh/config.
__vscode_complete_ssh_hosts() {
  emulate -L zsh

  local -a hosts expl
  hosts=("${(@f)$(__vscode_ssh_hosts)}")

  (( ${#hosts} )) || return 1

  _description ssh-hosts expl ''
  compadd "${expl[@]}" -a hosts
}

# Enable colored completion lists and color SSH hosts bright cyan.
zmodload -i zsh/complist

# List files and directories from a remote directory through SSH.
__vscode_remote_ls() {
  emulate -L zsh

  local host="$1"
  local dir="$2"

  [[ -z "$dir" ]] && dir="."

  ssh \
    -o BatchMode=yes \
    -o ConnectTimeout="${VSCODE_REMOTE_COMPLETION_TIMEOUT}" \
    "$host" \
    "LC_ALL=C command ls -1Ap -- ${(qqq)dir} 2>/dev/null"
}

# Complete the remote path argument.
__vscode_complete_remote_paths() {
  emulate -L zsh

  local host="$1"
  local cur="$words[CURRENT]"

  # Use the default remote directory when no path has been typed yet.
  if [[ -z "$cur" ]]; then
    cur="${VSCODE_REMOTE_DEFAULT_DIR%/}/"
  fi

  local list_dir partial candidate_prefix

  if [[ "$cur" == */ ]]; then
    list_dir="${cur%/}"
    [[ -z "$list_dir" ]] && list_dir="/"

    partial=""
    candidate_prefix="$cur"
  elif [[ "$cur" == */* ]]; then
    list_dir="${cur%/*}"
    partial="${cur##*/}"

    [[ -z "$list_dir" ]] && list_dir="/"

    if [[ "$list_dir" == "/" ]]; then
      candidate_prefix="/"
    else
      candidate_prefix="${list_dir}/"
    fi
  else
    # A relative path is completed from the remote login directory.
    list_dir="."
    partial="$cur"
    candidate_prefix=""
  fi

  local -a entries candidates
  entries=("${(@f)$(__vscode_remote_ls "$host" "$list_dir")}")
  candidates=()

  local entry
  for entry in "${entries[@]}"; do
    if [[ -z "$partial" || "$entry" == "$partial"* ]]; then
      candidates+=("${candidate_prefix}${entry}")
    fi
  done

  (( ${#candidates} )) || return 1

  # Do not append a space after completion.
  # Directory candidates already end with / and can be completed further.
  compadd -S '' -- "${candidates[@]}"
}

# Complete the code command.
__vscode_code_completion() {
  emulate -L zsh
  setopt extendedglob

  # Complete normal local paths and SSH hosts together.
  if (( CURRENT == 2 )); then
    _alternative \
      'ssh-hosts::__vscode_complete_ssh_hosts' \
      'local-files::_files'
    return
  fi

  # Complete remote paths for a Host declared in ~/.ssh/config.
  if (( CURRENT == 3 )) && __vscode_is_ssh_host "$words[2]"; then
    if [[ "$words[CURRENT]" == -* ]]; then
      _default
      return
    fi

    __vscode_complete_remote_paths "$words[2]"
    return
  fi

  _default
}

# Translate `code <ssh-host> <remote-path>` into VS Code Remote CLI syntax.
code() {
  emulate -L zsh

  local host="$1"

  if (( $# >= 1 )) && __vscode_is_ssh_host "$host"; then
    shift

    if (( $# == 0 )); then
      command code \
        --remote "ssh-remote+${host}" \
        "${VSCODE_REMOTE_DEFAULT_DIR}"
    else
      command code \
        --remote "ssh-remote+${host}" \
        "$@"
    fi

    return
  fi

  command code "$@"
}

compdef __vscode_code_completion code
