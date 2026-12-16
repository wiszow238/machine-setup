#!/bin/bash
#
# setup-mac.sh - set up a new Mac from a checklist.
#
#   bash setup-mac.sh              pick from the checklist, then install
#   bash setup-mac.sh --help       all options
#
# Must stay a single file and run on the bash 3.2 that ships with macOS.
# Everything is inside functions, so a half-downloaded file does nothing.

set -o pipefail

# ---------------------------------------------------------------------------
# The checklist. To add something, add one line here.
#
#   add ID DEFAULT EMOJI "Label" "Description" "SPEC"
#
# DEFAULT  1 = checked, 0 = unchecked
# SPEC     space-separated: formula:NAME[:COMMAND]
#          or               cask:NAME[:App_Name.app[,Other.app][:COMMAND]]
#          App and command names find copies installed without Homebrew.
#          COMMAND defaults to NAME for formulas. "_" in an app name is a space.
#
# For setup beyond installing packages, define a function called post_ID.
# ---------------------------------------------------------------------------
define_items() {
  section "Essentials"
  add ghostty 1 👻 "Ghostty" "terminal" "cask:ghostty:Ghostty.app"
  add omz 1 🐚 "Oh My Zsh" "shell, default config" ""
  add zed 1 ⚡ "Zed" "default editor, JetBrains keys" "cask:zed:Zed.app"
  add git 1 🌳 "Git" "git, GitHub CLI, aliases" "formula:git formula:gh"
  add maccy 1 📋 "Maccy" "clipboard history" "cask:maccy:Maccy.app"
  add openlogi 1 🐭 "OpenLogi" "Logitech mouse settings" "cask:openlogi:OpenLogi.app"
  add tuple 0 👯 "Tuple" "pair programming" "cask:tuple:Tuple.app"
  add rectangle 1 🪟 "Rectangle" "window snapping" "cask:rectangle:Rectangle.app"
  add basics 1 🧰 "CLI basics" "jq, wget, watch, just" "formula:jq formula:wget formula:watch formula:just"
  add direnv 0 📁 "direnv" "per-folder env variables" "formula:direnv"

  add autoupdate 1 🔄 "Brew auto-update" "daily, in the background" ""

  section "Mac settings"
  add fnkeys 1 🎹 "Function keys" "F1, F2... work without fn" ""
  add dock 1 🚢 "Small hidden Dock" "small icons, hides by itself" ""
  add dockapps 1 🧲 "Dock apps" "pick what shows in your Dock" ""
  add finder 1 📑 "Finder list view" "opens folders as lists" ""

  section "Containers"
  add docker 1 🐳 "Docker Desktop" "paid licence at larger firms" "cask:docker-desktop:Docker.app"
  add colima 0 🦙 "Colima" "free Docker runtime, CLI only" "formula:colima formula:docker formula:docker-compose"

  section "Languages and infrastructure"
  add node 1 🟢 "Node" "fnm + current LTS" "formula:fnm"
  add python 0 🐍 "Python" "pyenv + latest Python 3" "formula:pyenv"
  add uv 0 🌞 "uv" "fast Python packages" "formula:uv"
  add java 0 ☕ "Java" "Temurin $JAVA_LTS LTS + jenv" "cask:temurin@$JAVA_LTS formula:jenv"
  add go 0 🐹 "Go" "latest Go" "formula:go"
  add ruby 0 💎 "Ruby" "rbenv + latest Ruby" "formula:rbenv"
  add rust 0 🦀 "Rust" "rustup + stable" "formula:rustup"
  add terraform 0 🧱 "Terraform" "tfenv + latest Terraform" "formula:tfenv"

  section "Cloud CLIs"
  add aws 0 🟠 "AWS CLI" "Amazon Web Services" "formula:awscli:aws"
  add gcloud 0 🔵 "Google Cloud CLI" "GCP" "cask:gcloud-cli::gcloud"
  add azure 0 🔷 "Azure CLI" "Microsoft Azure" "cask:azure-cli::az"

  section "AI tools"
  add claude 0 🤖 "Claude" "desktop app" "cask:claude:Claude.app"
  add claudecode 0 🤖 "Claude Code" "terminal agent" "cask:claude-code::claude"
  add chatgpt 0 🤖 "ChatGPT" "desktop app" "cask:chatgpt:ChatGPT.app"
  add codex 0 🤖 "Codex CLI" "terminal agent" "cask:codex::codex"
  add gemini 0 🤖 "Gemini" "desktop app" "cask:google-gemini:Gemini.app"
  add antigrav 0 🤖 "Antigravity CLI" "Google's terminal agent" "cask:antigravity-cli::agy"
  add cursor 0 🤖 "Cursor (Grok Build)" "AI editor, renamed on Mac" "cask:grok-build-app:Grok_Build.app,Cursor.app:cursor"

  if [[ "$(uname -m)" != "arm64" ]] || ((MACOS_MAJOR < 15)); then
    unavailable gemini "needs Apple Silicon and macOS 15+; use gemini.google.com"
  fi
}

define_demo_items() {
  section "Pretend installs (nothing is really installed)"
  add demo_quick 1 🐇 "Quick thing" "finishes fast" ""
  add demo_noisy 1 🥁 "Noisy thing" "prints far over 20 lines" ""
  add demo_wide 1 🦒 "Wide thing" "very long lines" ""
  add demo_fail 1 🍌 "Slippery thing" "always fails" ""
  add demo_slow 1 🐢 "Slow thing" "takes its time" ""
  add demo_off 0 💤 "Sleepy thing" "unchecked by default" ""
  add demo_no 0 🔒 "Locked thing" "cannot be chosen" ""
  unavailable demo_no "example of an unavailable item"
}

QUIPS=(
  "Convincing electrons to cooperate"
  "Untangling some cables"
  "Asking the internet nicely"
  "Blaming DNS, just in case"
  "Reticulating splines"
  "Good time for a coffee"
  "Feeding the package hamsters"
  "Turning it off and on again"
  "Reading the manual so you don't have to"
  "It works on my machine. Soon, on yours too"
  "Moving bits from there to here"
  "Polishing the pixels"
)

GIT_ALIASES=(
  "gst=status" # upstream sets this to just "git" by mistake
  "st=status"
  "di=diff"
  "co=checkout"
  "ci=commit"
  "cp=cherry-pick"
  "br=branch"
  "sta=stash"
  "llog=log --date=local"
  "flog=log --pretty=fuller --decorate"
  "lg=log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --date=relative"
  "lol=log --graph --decorate --oneline"
  "lola=log --graph --decorate --oneline --all"
  "blog=log origin/master... --left-right"
  "ds=diff --staged"
  "fixup=commit --fixup"
  "squash=commit --squash"
  "amendit=commit --amend --no-edit"
  "unstage=reset HEAD"
  "rum=rebase master@{u}"
)

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
IDS=()
DEFAULTS=()
EMOJIS=()
LABELS=()
DESCS=()
SPECS=()
SECTIONS=()
UNAVAIL=()
CHOSEN=()
PRESENT=()
COPIES=()
STATUS=()
REASON=()
LOGS=()
CURRENT_SECTION=""
QUEUE=()
NOTES=()

ASSUME_YES=0
DRY_RUN=0
PLAIN=0
NO_EMOJI=0
DEMO=0
ONLY=""
SKIP=""
INTERACTIVE=0
FULLSCREEN=0
INTERRUPTED=0
SAVED_STTY=""
CHILD_PID=""
CHANGED=0
GIT_NAME=""
GIT_EMAIL=""
BREW=""
BREW_FORMULAE=""
BREW_CASKS=""
BREW_PINNED=""
AUTOUPDATE_NAME=com.github.domt4.homebrew-autoupdate
AUTOUPDATE_PLIST="$HOME/Library/LaunchAgents/com.github.domt4.homebrew-autoupdate.plist"
LOG_DIR=""
TMP_DIR=""
MACOS_MAJOR="$(sw_vers -productVersion 2>/dev/null | cut -d. -f1)"
MACOS_MAJOR="${MACOS_MAJOR:-0}"
UNCHANGED_CODE=10
DOCK_SIZE=33
DOCK_DOMAIN=com.apple.dock
DOCK_SYSTEM_LIST=/System/Library/CoreServices/Dock.app/Contents/Resources/default.plist
# What a new Mac's Dock keeps. Ghostty is added when it's installed.
DOCK_KEEP="Apps|Safari|Calendar|Notes|System Settings|Ghostty"
DOCK_NAMES=()
DOCK_PATHS=()
DOCK_SHOW=()
# Where zsh reads its settings. Asking zsh also finds a ZDOTDIR set in .zshenv.
ZSH_DIR="$(zsh -c 'print -r -- "${ZDOTDIR:-$HOME}"' 2>/dev/null | tail -1)"
[[ -d "$ZSH_DIR" ]] || ZSH_DIR="$HOME"
ADDED_OMZ_LINES=0
JAVA_LTS=25 # the newest long-term release; raise it when the next one is out

section() { CURRENT_SECTION="$1"; }

add() {
  local n=${#IDS[@]}
  IDS[n]="$1"
  DEFAULTS[n]="$2"
  EMOJIS[n]="$3"
  LABELS[n]="$4"
  DESCS[n]="$5"
  SPECS[n]="$6"
  SECTIONS[n]="$CURRENT_SECTION"
  UNAVAIL[n]=""
  CHOSEN[n]="$2"
  PRESENT[n]=0
  COPIES[n]=""
  STATUS[n]=""
  REASON[n]=""
  LOGS[n]=""
}

index_of() {
  local i
  for ((i = 0; i < ${#IDS[@]}; i++)); do
    if [[ "${IDS[i]}" == "$1" ]]; then
      echo "$i"; return 0
    fi
  done
  return 1
}

unavailable() {
  local i
  i="$(index_of "$1")" || return 0
  UNAVAIL[i]="$2"
  DEFAULTS[i]=0
  CHOSEN[i]=0
}

is_chosen() {
  local i
  i="$(index_of "$1")" || return 1
  [[ "${CHOSEN[i]}" == 1 ]]
}

# ---------------------------------------------------------------------------
# Looks
# ---------------------------------------------------------------------------
ESC=$'\033'
setup_looks() {
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *UTF-8* | *utf-8* | *utf8*) ;;
    *)
      unset LC_ALL
      export LC_CTYPE=en_US.UTF-8
      ;;
  esac

  if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    BOLD="${ESC}[1m"
    DIM="${ESC}[2m"
    RESET="${ESC}[0m"
    RED="${ESC}[31m"
    GREEN="${ESC}[32m"
    YELLOW="${ESC}[33m"
    CYAN="${ESC}[36m"
  else
    BOLD=""
    DIM=""
    RESET=""
    RED=""
    GREEN=""
    YELLOW=""
    CYAN=""
  fi

  if ((NO_EMOJI)); then
    I_OK="[ok]"
    I_BAD="[x]"
    I_WARN="[!]"
    I_SAME="[=]"
    I_STOP="[-]"
    I_ROCKET=""
    I_PARTY=""
    I_LOG=""
    I_WAVE=""
    I_TODO=""
    I_CLOCK=""
    I_SEE=""
    BAR_FULL="#"
    BAR_EMPTY="-"
    RULE="-"
    SPINNER=('|' '/' '-' "\\")
    POINTER=">"
    BOX_ON="[x]"
    BOX_OFF="[ ]"
    BOX_NO=" - "
  else
    I_OK="✅"
    I_BAD="❌"
    I_WARN="⚠️ "
    I_SAME="👌"
    I_STOP="✋"
    I_ROCKET="🚀 "
    I_PARTY="🎉 "
    I_LOG="📜 "
    I_WAVE="👋 "
    I_TODO="📝 "
    I_CLOCK="⏳ "
    I_SEE="🔍 "
    BAR_FULL="█"
    BAR_EMPTY="░"
    RULE="─"
    SPINNER=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
    POINTER="❯"
    BOX_ON="◉"
    BOX_OFF="○"
    BOX_NO="·"
  fi
}

# "👻 Ghostty", or just "Ghostty" without emoji.
title_of() {
  if ((NO_EMOJI)); then
    printf '%s' "${LABELS[$1]}"
  else printf '%s %s' "${EMOJIS[$1]}" "${LABELS[$1]}"; fi
}

say() { printf '%s\n' "$*"; }
warn() { printf '%s%s %s%s\n' "$YELLOW" "$I_WARN" "$*" "$RESET"; }
die() {
  printf '%s%s %s%s\n' "$RED" "$I_BAD" "$*" "$RESET" >&2; exit 1
}

term_size() {
  local size
  size="$(stty size <&3 2>/dev/null)"
  ROWS="${size%% *}"
  COLS="${size##* }"
  [[ "$ROWS" =~ ^[0-9]+$ ]] && ((ROWS > 0)) || ROWS=24
  [[ "$COLS" =~ ^[0-9]+$ ]] && ((COLS > 0)) || COLS=80
}

# Full-screen mode: alternate screen, hidden cursor, no line wrapping.
enter_screen() {
  ((FULLSCREEN)) && return 0
  SAVED_STTY="$(stty -g <&3 2>/dev/null)"
  stty -echo -icanon min 1 time 0 <&3 2>/dev/null
  printf '%s' "${ESC}[?1049h${ESC}[?25l${ESC}[?7l${ESC}[2J${ESC}[H"
  FULLSCREEN=1
}

leave_screen() {
  ((FULLSCREEN)) || return 0
  printf '%s' "${ESC}[?7h${ESC}[?25h${ESC}[?1049l"
  if [[ -n "$SAVED_STTY" ]]; then stty "$SAVED_STTY" <&3 2>/dev/null; fi
  FULLSCREEN=0
}

FRAME=""
frame_start() {
  FRAME="${ESC}[H"
  FRAME_LINES=0
}
frame_line() {
  ((FRAME_LINES >= ROWS)) && return 0
  ((FRAME_LINES > 0)) && FRAME="${FRAME}"$'\r\n'
  FRAME="${FRAME}$1${RESET}${ESC}[K"
  FRAME_LINES=$((FRAME_LINES + 1))
}
frame_show() { printf '%s' "${FRAME}${ESC}[J"; }

# ---------------------------------------------------------------------------
# Checklist screen
# ---------------------------------------------------------------------------
draw_checklist() {
  local cursor="$1" i last="" row=0 cursor_row=0 view top line box note count=0
  local lines=()
  term_size
  for ((i = 0; i < ${#IDS[@]}; i++)); do
    if [[ "${SECTIONS[i]}" != "$last" ]]; then
      last="${SECTIONS[i]}"
      lines[row]="  ${BOLD}${CYAN}${last}${RESET}"
      row=$((row + 1))
    fi
    if [[ -n "${UNAVAIL[i]}" ]]; then
      box="${DIM}${BOX_NO}"
      note="${UNAVAIL[i]}"
    else
      note="${DESCS[i]}"
      if [[ -n "${COPIES[i]}" ]]; then
        note="$note ${RESET}${YELLOW}(other copy: ${COPIES[i]})"
      elif ((PRESENT[i])); then
        note="$note ${GREEN}(already here)"
      fi
      if [[ "${CHOSEN[i]}" == 1 ]]; then
        box="${GREEN}${BOX_ON}${RESET}"
        count=$((count + 1))
      else box="$BOX_OFF"; fi
    fi
    line="$(printf '%-20s' "${LABELS[i]}")"
    ((NO_EMOJI)) || line="${EMOJIS[i]} $line"
    if ((i == cursor)); then
      cursor_row=$row
      lines[row]=" ${YELLOW}${POINTER}${RESET} ${box} ${BOLD}${line}${RESET} ${DIM}${note}"
    else
      lines[row]="   ${box} ${line} ${DIM}${note}"
    fi
    row=$((row + 1))
  done

  view=$((ROWS - 5))
  ((view < 1)) && view=1
  top=$((cursor_row - view / 2))
  ((top > row - view)) && top=$((row - view))
  ((top < 0)) && top=0

  frame_start
  frame_line " ${BOLD}${I_ROCKET}What should this Mac have?${RESET}  ${DIM}${count} selected"
  if ((COLS >= 78)); then
    frame_line " ${DIM}up/down move   space toggle   a all   n none   d defaults   enter go   q quit"
  else frame_line " ${DIM}space toggle  enter go  q quit"; fi
  if ((top > 0)); then frame_line "   ${DIM}... more above"; else frame_line ""; fi
  for ((i = top; i < top + view && i < row; i++)); do frame_line "${lines[i]}"; done
  if ((top + view < row)); then frame_line "   ${DIM}... more below"; fi
  frame_show
}

set_all() {
  local i
  for ((i = 0; i < ${#IDS[@]}; i++)); do
    [[ -n "${UNAVAIL[i]}" ]] && continue
    if [[ "$1" == default ]]; then CHOSEN[i]="${DEFAULTS[i]}"; else CHOSEN[i]="$1"; fi
  done
}

DOCK_MIN_CELL=18
DOCK_PER_ROW=1
draw_dock_picker() {
  local cursor="$1" n=${#DOCK_NAMES[@]} i count=0 row rows view top line name box room full="" lines=() cell
  term_size
  # As many as fit, spread over the whole width.
  DOCK_PER_ROW=$(((COLS - 1) / DOCK_MIN_CELL))
  ((DOCK_PER_ROW > n)) && DOCK_PER_ROW=$n
  ((DOCK_PER_ROW < 1)) && DOCK_PER_ROW=1
  cell=$(((COLS - 1) / DOCK_PER_ROW))
  room=$((cell - ${#BOX_ON} - 4))
  ((room < 1)) && room=1
  rows=$(((n + DOCK_PER_ROW - 1) / DOCK_PER_ROW))
  for ((row = 0; row < rows; row++)); do
    line=" "
    for ((i = row * DOCK_PER_ROW; i < (row + 1) * DOCK_PER_ROW && i < n; i++)); do
      name="${DOCK_NAMES[i]}"
      case "$name" in
        "System Settings") name=Settings ;;
        "Visual Studio Code") name="VS Code" ;;
        "Microsoft "* | "Google "*) name="${name#* }" ;;
      esac
      if ((${#name} > room)); then
        ((i == cursor)) && full="${DOCK_NAMES[i]}"
        name="${name:0:room}"
      fi
      if ((DOCK_SHOW[i])); then
        box="${GREEN}${BOX_ON}${RESET}"
        count=$((count + 1))
      else box="$BOX_OFF"; fi
      if ((i == cursor)); then
        line="$line${YELLOW}${POINTER}${RESET} $box ${BOLD}$name${RESET}"
      else line="$line  $box $name"; fi
      # Not padded by printf, which counts bytes in bash 3.2.
      line="$line$(printf '%*s' "$((room - ${#name} + 1))" "")"
    done
    lines[row]="$line"
  done

  view=$((ROWS - 4))
  ((view < 1)) && view=1
  top=$((cursor / DOCK_PER_ROW - view / 2))
  ((top > rows - view)) && top=$((rows - view))
  ((top < 0)) && top=0

  frame_start
  frame_line " ${BOLD}What goes in your Dock?${RESET}  ${DIM}${count} of ${n} showing"
  if ((COLS >= 70)); then
    frame_line " ${DIM}arrows move   space show/hide   a all   n none   enter go   q quit"
  else frame_line " ${DIM}space show/hide  enter go  q quit"; fi
  if ((top > 0)); then
    frame_line "   ${DIM}... more above   $full"
  else frame_line "   ${DIM}$full"; fi
  for ((row = top; row < top + view && row < rows; row++)); do frame_line "${lines[row]}"; done
  if ((top + view < rows)); then frame_line "   ${DIM}... more below"; fi
  frame_show
}

dock_picker() {
  local cursor=0 i n=${#DOCK_NAMES[@]}
  ((n)) || return 0
  enter_screen
  trap - INT # see checklist
  while :; do
    draw_dock_picker "$cursor"
    read_key || break
    case "$KEY" in
      enter) break ;;
      h) cursor=$(((cursor + n - 1) % n)) ;;
      l) cursor=$(((cursor + 1) % n)) ;;
      k) if ((cursor >= DOCK_PER_ROW)); then cursor=$((cursor - DOCK_PER_ROW)); fi ;;
      j) if ((cursor + DOCK_PER_ROW < n)); then cursor=$((cursor + DOCK_PER_ROW)); fi ;;
      ' ') DOCK_SHOW[cursor]=$((1 - DOCK_SHOW[cursor])) ;;
      a) for ((i = 0; i < n; i++)); do DOCK_SHOW[i]=1; done ;;
      n) for ((i = 0; i < n; i++)); do DOCK_SHOW[i]=0; done ;;
      q) quit_screen ;;
    esac
  done
  end_screen
}

# Puts the next key in KEY: a letter, "enter", or h j k l for the arrows. KEY is
# empty when the window changed size and needs drawing again.
# Fails if the user interrupted or the terminal went away.
read_key() {
  local rest="" rows="$ROWS" cols="$COLS"
  KEY=""
  # Wakes up every second to look for a new window size.
  while ! IFS= read -rsn1 -t 1 -u 3 KEY; do
    KEY=""
    stty size <&3 >/dev/null 2>&1 || INTERRUPTED=1
    term_size
    if ((INTERRUPTED || ROWS != rows || COLS != cols)); then
      ((! INTERRUPTED)); return
    fi
  done
  if [[ -z "$KEY" ]]; then
    KEY=enter
  elif [[ "$KEY" == "$ESC" ]]; then
    IFS= read -rsn2 -t 1 -u 3 rest
    case "$rest" in
      '[A' | 'OA') KEY=k ;;
      '[B' | 'OB') KEY=j ;;
      '[C' | 'OC') KEY=l ;;
      '[D' | 'OD') KEY=h ;;
      *) KEY="" ;;
    esac
  fi
  ((! INTERRUPTED))
}

checklist() {
  local cursor=0 n=${#IDS[@]}
  enter_screen
  # A handler would make bash 3.2 ignore Ctrl-C while it waits for a key. Without
  # one, Ctrl-C ends the script and cleanup restores the screen.
  trap - INT
  while :; do
    draw_checklist "$cursor"
    read_key || break
    case "$KEY" in
      enter) break ;;
      k) cursor=$(((cursor + n - 1) % n)) ;;
      j) cursor=$(((cursor + 1) % n)) ;;
      ' ') [[ -n "${UNAVAIL[cursor]}" ]] || CHOSEN[cursor]=$((1 - CHOSEN[cursor])) ;;
      a) set_all 1 ;;
      n) set_all 0 ;;
      d) set_all default ;;
      q) quit_screen ;;
    esac
  done
  end_screen
}

quit_screen() {
  leave_screen
  say "${I_WAVE}Nothing was changed. Bye!"; exit 0
}

end_screen() {
  leave_screen
  trap 'INTERRUPTED=1' INT
  if ((INTERRUPTED)); then
    say "${I_WAVE}Nothing was changed. Bye!"; exit 130
  fi
}

# ---------------------------------------------------------------------------
# Helpers used by install steps. Each honours --dry-run and records a change.
# ---------------------------------------------------------------------------
run() {
  CHANGED=1
  if ((DRY_RUN)); then
    printf 'would run: %s\n' "$*"; return 0
  fi
  printf '$ %s\n' "$*"
  "$@"
}

# Here-strings, because "command | grep -q" can wrongly fail under pipefail.
in_list() { grep -qxF -- "$1" <<<"$2"; }
matches() { grep -Eq -- "$1" <<<"$2"; }

app_exists() { [[ -d "/Applications/$1" || -d "$HOME/Applications/$1" ]]; }

brew_has() { in_list "$1" "$BREW_FORMULAE" || in_list "$1" "$BREW_CASKS"; }

# Prints where Java is, whoever installed it and whatever the version.
java_copy() {
  local path
  if path="$(/usr/libexec/java_home 2>/dev/null)" && [[ -n "$path" ]]; then
    echo "${path%/Contents/Home}"
    return 0
  fi
  while IFS= read -r path; do
    # Apple's /usr/bin/java only offers to download Java.
    if [[ -n "$path" && "$path" != /usr/bin/java && "$path" != */shims/java ]]; then
      echo "$path"
      return 0
    fi
  done <<<"$(type -aP java 2>/dev/null)"
  return 1
}

# other_copy SPEC: prints where a copy from outside Homebrew is, if there is one.
other_copy() {
  local kind name apps cmd app path real prefix
  IFS=: read -r kind name apps cmd <<<"$1"
  if brew_has "$name"; then return 1; fi
  if [[ "$name" == temurin* ]]; then
    java_copy
    return
  fi
  if [[ "$kind" == formula ]]; then
    cmd="${apps:-$name}"
    apps=""
  fi
  while IFS= read -r app; do
    app="${app//_/ }"
    if [[ -n "$app" ]] && app_exists "$app"; then
      echo "$app"; return 0
    fi
  done <<<"${apps//,/$'\n'}"
  [[ -n "$cmd" ]] || return 1
  prefix="$(brew_prefix)"
  while IFS= read -r path; do
    case "$path" in
      # Apple's own versions are old, so they don't count as a copy.
      "" | /bin/* | /sbin/* | /usr/bin/* | /usr/sbin/*) continue ;;
    esac
    real="$(readlink -f "$path" 2>/dev/null)" || real="$path"
    case "$real" in
      "$prefix"/Cellar/* | "$prefix"/Caskroom/*) continue ;;
      */node_modules/*) echo "installed with npm" ;;
      *) if [[ "$path" == "$HOME"/* ]]; then echo "~${path#"$HOME"}"; else echo "$path"; fi ;;
    esac
    return 0
  done <<<"$(type -aP "$cmd" 2>/dev/null)"
  return 1
}

part_present() {
  local name
  IFS=: read -r _ name _ <<<"$1"
  brew_has "$name" || other_copy "$1" >/dev/null
}

# Fills in PRESENT and COPIES, and unchecks items that came from somewhere else.
# True if Homebrew installed any part of item number $1.
has_brew_part() {
  local part name
  for part in ${SPECS[$1]}; do
    name="${part#*:}"
    if brew_has "${name%%:*}"; then return 0; fi
  done
  return 1
}

detect_installed() {
  local i part copy dir
  # Usual homes for hand-installed tools, in case the shell doesn't know them yet.
  for dir in "$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/google-cloud-sdk/bin" /usr/local/bin /usr/local/go/bin; do
    if [[ -d "$dir" && ":$PATH:" != *":$dir:"* ]]; then PATH="$PATH:$dir"; fi
  done
  for ((i = 0; i < ${#IDS[@]}; i++)); do
    if [[ "${IDS[i]}" == autoupdate && -f "$AUTOUPDATE_PLIST" ]] && ! autoupdate_on; then
      DESCS[i]="stopped earlier; tick to turn it back on"
      DEFAULTS[i]=0
      CHOSEN[i]=0
    fi
    if item_present "$i"; then PRESENT[i]=1; elif [[ "${IDS[i]}" != java ]]; then continue; fi
    # Stays checked, so the parts from Homebrew keep getting upgrades.
    if has_brew_part "$i"; then continue; fi
    for part in ${SPECS[i]}; do
      if copy="$(other_copy "$part")"; then
        COPIES[i]="$copy"; break
      fi
    done
    # Git stays checked: it uses the copy that's there and adds the aliases.
    if [[ -n "${COPIES[i]}" && "${IDS[i]}" != git ]]; then
      DEFAULTS[i]=0
      CHOSEN[i]=0
    fi
  done
}

report_copies() {
  local i found=0
  for ((i = 0; i < ${#IDS[@]}; i++)); do
    [[ -n "${COPIES[i]}" ]] || continue
    if ((! found)); then
      say ""
      say "${I_SEE}Already installed another way. This script won't add a second copy:"
      found=1
    fi
    if [[ "${CHOSEN[i]}" == 1 ]]; then
      say "  - ${LABELS[i]} (${COPIES[i]}): only its extra setup will run"
    else
      say "  - ${LABELS[i]} (${COPIES[i]}): left unchecked"
    fi
  done
}

item_present() {
  local part
  case "${IDS[$1]}" in
    omz)
      omz_dir >/dev/null && ! zshrc_needs_omz; return
      ;;
    fnkeys)
      fnkeys_on; return
      ;;
    dock)
      dock_done; return
      ;;
    finder)
      finder_done; return
      ;;
    autoupdate)
      autoupdate_on; return
      ;;
  esac
  [[ -n "${SPECS[$1]}" ]] || return 1
  for part in ${SPECS[$1]}; do part_present "$part" || return 1; done
}

# ensure_part SPEC: install it, or upgrade it if Homebrew installed it earlier.
ensure_part() {
  local kind name copy flags=()
  IFS=: read -r kind name _ <<<"$1"
  if copy="$(other_copy "$1")"; then
    say "Not installing $name, because there's already a copy: $copy"
    return 0
  elif ! brew_has "$name"; then
    run "$BREW" install "--$kind" "$name"
    return
  fi
  if in_list "$name" "$BREW_FORMULAE"; then
    kind=formula
  else
    kind=cask
    flags=(--greedy-auto-updates)
  fi
  if in_list "$name" "$BREW_PINNED"; then
    say "$name is pinned in Homebrew, so it's left at its current version"
  elif [[ -n "$("$BREW" outdated --quiet "--$kind" ${flags[@]+"${flags[@]}"} "$name" 2>/dev/null)" ]]; then
    run "$BREW" upgrade "--$kind" ${flags[@]+"${flags[@]}"} "$name"
  else
    say "$name is already the latest version"
  fi
}

git_set() {
  local current
  current="$(git config --global --get "$1" 2>/dev/null)" || current=""
  if [[ "$current" == "$2" ]]; then return 0; fi
  run git config --global "$1" "$2"
}

git_set_if_empty() {
  if git config --global --get "$1" >/dev/null 2>&1; then return 0; fi
  run git config --global "$1" "$2"
}

# write_block FILE TEXT [NAME]: puts TEXT in our marked block and leaves every
# other line as it is. With a NAME, the block goes at the top of the file.
write_block() {
  local file="$1" text="$2" name="${3:+ $3}" old="" kept new start end
  start="# >>> machine-setup$name >>>"
  end="# <<< machine-setup$name <<<"
  [[ -f "$file" ]] && old="$(cat "$file")"
  # Stops if the markers don't pair up, instead of guessing which lines are ours.
  kept="$(printf '%s\n' "$old" | awk -v s="$start" -v e="$end" '
    $0 == s { if (skip) bad = 1; skip = 1; next }
    $0 == e { if (!skip) bad = 1; skip = 0; next }
    !skip { print }
    END { exit (bad || skip) }')" || {
    say "ERROR: the '$start' and '$end' lines in $file don't pair up. Fix that by hand, then re-run. Nothing was changed."
    return 1
  }
  new="$start"$'\n'"$text"$'\n'"$end"
  if [[ -n "$name" ]]; then
    while [[ "$kept" == $'\n'* ]]; do kept="${kept#$'\n'}"; done
    [[ -n "$kept" ]] && new="$new"$'\n\n'"$kept"
  elif [[ -n "$kept" ]]; then
    new="$kept"$'\n\n'"$new"
  fi
  if [[ "$new" == "$old" ]]; then
    say "$file is already up to date"
    return 0
  fi
  CHANGED=1
  if ((DRY_RUN)); then
    say "would update the machine-setup block in $file"
    return 0
  fi
  # Written in place so a symlinked dotfile stays a symlink.
  printf '%s\n' "$new" >"$file" || return 1
  say "Updated $file"
}

# ---------------------------------------------------------------------------
# Extra setup per item. These run with "set -e", so a failure fails the item.
# ---------------------------------------------------------------------------
omz_dir() {
  local dir
  for dir in "${ZSH:-}" "$HOME/.oh-my-zsh" "$ZSH_DIR/ohmyzsh"; do
    if [[ -n "$dir" && -f "$dir/oh-my-zsh.sh" ]]; then
      echo "$dir"
      return 0
    fi
  done
  return 1
}

# True if there is a .zshrc that doesn't load Oh My Zsh yet.
zshrc_needs_omz() { [[ -s "$ZSH_DIR/.zshrc" ]] && ! grep -Eq '^[^#]*oh-my-zsh\.sh' "$ZSH_DIR/.zshrc"; }

post_omz() {
  local dir add_lines=0 keep=()
  if zshrc_needs_omz; then add_lines=1; fi
  if [[ -s "$ZSH_DIR/.zshrc" ]]; then keep=(--keep-zshrc); fi
  if dir="$(omz_dir)"; then
    say "Oh My Zsh is already installed"
  else
    dir="$HOME/.oh-my-zsh"
    run curl -fsSL -o "$TMP_DIR/omz.sh" https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh
    run env ZSH="$dir" ZDOTDIR="$ZSH_DIR" sh "$TMP_DIR/omz.sh" --unattended ${keep[@]+"${keep[@]}"}
  fi
  if ((add_lines)); then
    # At the top, so everything already in the file still has the last word.
    write_block "$ZSH_DIR/.zshrc" "export ZSH=\"$dir\"
ZSH_THEME=\"robbyrussell\"
plugins=(git)
source \"\$ZSH/oh-my-zsh.sh\"" oh-my-zsh
  fi
}

fnkeys_on() { [[ "$(defaults read -g com.apple.keyboard.fnState 2>/dev/null)" == 1 ]]; }

# Same as System Settings > Keyboard > "Use F1, F2, etc. keys as standard
# function keys". Brightness, volume and so on then need fn held down.
post_fnkeys() {
  local apply=/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings
  if fnkeys_on; then
    say "Function keys are already on"; return 0
  fi
  run defaults write -g com.apple.keyboard.fnState -bool true
  # Applies it without logging out. If Apple removes this tool, logging out works.
  if [[ -x "$apply" ]]; then run "$apply" -u || say "Log out and back in to apply it"; fi
}

# Added to the queue automatically, always first.
post_brewupdate() { run "$BREW" update; }

autoupdate_on() { [[ "$(launchctl list 2>/dev/null)" == *"$AUTOUPDATE_NAME"* ]]; }

post_autoupdate() {
  local env_file="$HOME/.homebrew/brew.env" setting=HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS
  if autoupdate_on; then
    say "Homebrew auto-update is already on"
    return 0
  fi
  # Stops the background run from closing apps such as Docker while you work.
  # Those apps update themselves.
  if ! grep -qs "^$setting=" "$env_file"; then
    run mkdir -p "$HOME/.homebrew"
    if ((DRY_RUN)); then
      say "would add $setting=1 to $env_file"
    else
      # A missing final newline would glue our setting onto the last line.
      if [[ -s "$env_file" && -n "$(tail -c 1 "$env_file")" ]]; then echo >>"$env_file"; fi
      printf '%s=1\n' "$setting" >>"$env_file"
    fi
  fi
  run "$BREW" tap domt4/autoupdate
  # Trusts this one command, not everything in the tap.
  run "$BREW" trust --command domt4/autoupdate/autoupdate
  run mkdir -p "$HOME/Library/LaunchAgents"
  # It saves SUDO_ASKPASS for later runs, and ours is deleted when we finish.
  run env -u SUDO_ASKPASS "$BREW" autoupdate start 1d --upgrade --notify-on-error
}

pref() { defaults read "$1" "$2" 2>/dev/null; }

dock_done() { [[ "$(pref com.apple.dock autohide)" == 1 && "$(pref com.apple.dock tilesize)" == "$DOCK_SIZE" ]]; }

post_dock() {
  if dock_done; then
    say "The Dock is already small and hidden"; return 0
  fi
  run defaults write com.apple.dock autohide -bool true
  run defaults write com.apple.dock tilesize -int "$DOCK_SIZE"
  run killall Dock || say "The Dock isn't running, so this applies at the next login"
}

# Prints the app path of every Dock entry, one per line, in order. Entries that
# aren't apps, such as spacers, print an empty line.
dock_tiles() {
  local list="$1" count i url
  count="$(plutil -extract persistent-apps raw -o - "$list" 2>/dev/null)" || return 1
  for ((i = 0; i < count; i++)); do
    url="$(plutil -extract "persistent-apps.$i.tile-data.file-data._CFURLString" raw -o - "$list" 2>/dev/null)" || url=""
    if [[ "$url" == file://* ]]; then
      url="${url#file://}"
      url="$(printf '%b' "${url//%/\\x}")"
    fi
    printf '%s\n' "${url%/}"
  done
}

app_name() {
  local name="${1##*/}"
  name="${name%.app}"
  printf '%s' "${name% Creator Studio}"
}

add_dock_option() {
  local n=${#DOCK_NAMES[@]}
  DOCK_NAMES[n]="$(app_name "$1")"
  DOCK_PATHS[n]="$1"
  DOCK_SHOW[n]="$2"
}

# True if the Dock still has exactly the apps macOS put there.
dock_is_new() {
  local current="$1" standard="$2" path name names="" standard_names=""
  [[ -n "$standard" ]] || return 1
  while IFS= read -r path; do standard_names="$standard_names$(app_name "$path")"$'\n'; done <<<"$standard"
  while IFS= read -r path; do
    in_list "$(app_name "$path")" "$standard_names" || return 1
    names="$names$(app_name "$path")"$'\n'
  done <<<"$current"
  while IFS= read -r path; do
    name="$(app_name "$path")"
    # macOS hides iPhone Mirroring in some regions.
    if [[ -d "$path" && "$name" != "iPhone Mirroring" ]] && ! in_list "$name" "$names"; then return 1; fi
  done <<<"$standard"
}

# Fills the picker. A new Dock offers everything macOS puts there, with only
# DOCK_KEEP on. A Dock you've changed offers just what's in it, as it is now.
load_dock_options() {
  local list="$TMP_DIR/dock.plist" current="" standard path name ghostty i
  DOCK_NAMES=()
  DOCK_PATHS=()
  DOCK_SHOW=()
  standard="$(dock_tiles "$DOCK_SYSTEM_LIST")"
  defaults export "$DOCK_DOMAIN" "$list" 2>/dev/null
  if ! current="$(dock_tiles "$list")"; then current="$standard"; fi
  if ((DEMO)) || { [[ -n "$current" ]] && dock_is_new "$current" "$standard"; }; then
    while IFS= read -r path; do
      name="$(app_name "$path")"
      [[ -d "$path" ]] || continue
      if [[ "$name" == "iPhone Mirroring" && "$current" != *"/iPhone Mirroring.app"* ]]; then continue; fi
      add_dock_option "$path" "$([[ "|$DOCK_KEEP|" == *"|$name|"* ]] && echo 1 || echo 0)"
    done <<<"$standard"
    i=1
  else
    while IFS= read -r path; do
      if [[ -n "$path" ]]; then add_dock_option "$path" 1; fi
    done <<<"$current"
    i=0
  fi
  # Offered if it's here or about to be installed.
  if [[ "$current" != *"/Ghostty.app"* ]] && { app_exists Ghostty.app || is_chosen ghostty || ((DEMO)); }; then
    ghostty=/Applications/Ghostty.app
    if [[ ! -d "$ghostty" && -d "$HOME$ghostty" ]]; then ghostty="$HOME$ghostty"; fi
    add_dock_option "$ghostty" "$i"
  fi
}

post_dockapps() {
  local list="$TMP_DIR/dock-now.plist" current i n=0 path name wanted different=0 tile entries=()
  defaults export "$DOCK_DOMAIN" "$list" || return 1
  current="$(dock_tiles "$list")" || current=""
  # Entries that stay are copied as they are, in the same order.
  if [[ -n "$current" || "$(plutil -extract persistent-apps raw -o - "$list" 2>/dev/null)" == 1 ]]; then
    while IFS= read -r path; do
      wanted=1
      for ((i = 0; i < ${#DOCK_PATHS[@]}; i++)); do
        if [[ -n "$path" && "${DOCK_PATHS[i]##*/}" == "${path##*/}" ]]; then wanted="${DOCK_SHOW[i]}"; fi
      done
      if ((wanted)); then
        tile="$(plutil -extract "persistent-apps.$n" xml1 -o - "$list" | sed -e '/^<?xml/d' -e '/^<!DOCTYPE/d' -e 's/<plist[^>]*>//' -e 's/<\/plist>//')"
        [[ "$tile" == *"<dict>"* ]] || {
          say "ERROR: couldn't read the Dock's current apps, so nothing was changed"; return 1
        }
        entries[${#entries[@]}]="$tile"
      else
        different=1
        say "Removing $(app_name "$path")"
      fi
      n=$((n + 1))
    done <<<"$current"
  fi
  for ((i = 0; i < ${#DOCK_PATHS[@]}; i++)); do
    path="${DOCK_PATHS[i]}"
    name="${DOCK_NAMES[i]}"
    if ((! DOCK_SHOW[i])) || [[ $'\n'"$current"$'\n' == *"/${path##*/}"$'\n'* ]]; then continue; fi
    if [[ ! -d "$path" ]] && ((! DRY_RUN)); then
      say "$name isn't installed, so it wasn't added"; continue
    fi
    different=1
    say "Adding $name"
    path="${path//&/&amp;}"
    entries[${#entries[@]}]="<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>${path//</&lt;}</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"
  done
  if ((! different)); then
    say "The Dock already shows the apps you picked"; return 0
  fi
  CHANGED=1
  if ((DRY_RUN)); then
    say "would update the apps in the Dock"; return 0
  fi
  # Not through "run", which would fill the log with these long entries.
  defaults write "$DOCK_DOMAIN" persistent-apps -array ${entries[@]+"${entries[@]}"} || return 1
  run killall Dock || say "The Dock isn't running, so this applies at the next login"
}

finder_done() { [[ "$(pref com.apple.finder FXPreferredViewStyle)" == Nlsv ]]; }

post_finder() {
  if finder_done; then
    say "Finder already uses list view"; return 0
  fi
  run defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
  run killall Finder || say "Finder isn't running, so this applies at the next login"
}

post_zed() {
  # Zed installed by hand has no "zed" command, which git and EDITOR need.
  local cli="/Applications/Zed.app/Contents/MacOS/cli" link
  [[ -x "$cli" ]] || cli="$HOME$cli"
  link="$(brew_prefix)/bin/zed"
  if ! command -v zed >/dev/null 2>&1 && [[ -x "$cli" && ! -e "$link" && ! -L "$link" ]]; then
    run ln -s "$cli" "$link"
  fi
  zed_keymap "$HOME/.config/zed/settings.json"
}

# Gives Zed the JetBrains shortcuts, unless a keymap was already chosen.
zed_keymap() {
  local file="$1" setting='"base_keymap": "JetBrains"' new
  if [[ -f "$file" ]] && grep -Eq '^[^/]*"base_keymap"' "$file"; then
    say "Zed already has a keymap chosen, leaving it alone"; return 0
  fi
  if [[ -s "$file" ]]; then
    # The file can contain comments, so add a line instead of parsing it.
    new="$(awk -v line="  $setting," '!done && /^[ \t]*\{/ { sub(/\{/, "{\n" line); done = 1 } { print } END { exit !done }' "$file")" || {
      say "ERROR: couldn't read $file. Add $setting to it by hand."
      return 1
    }
  else
    new="{"$'\n'"  $setting"$'\n'"}"
  fi
  CHANGED=1
  if ((DRY_RUN)); then
    say "would set $setting in $file"; return 0
  fi
  mkdir -p "$(dirname "$file")"
  printf '%s\n' "$new" >"$file"
  say "Zed now uses the JetBrains shortcuts"
}

post_git() {
  local pair
  for pair in "${GIT_ALIASES[@]}"; do git_set "alias.${pair%%=*}" "${pair#*=}"; done
  git_set_if_empty init.defaultBranch main
  git_set_if_empty push.autoSetupRemote true
  git_set_if_empty rebase.autosquash true
  if [[ -n "$GIT_NAME" ]]; then git_set_if_empty user.name "$GIT_NAME"; fi
  if [[ -n "$GIT_EMAIL" ]]; then git_set_if_empty user.email "$GIT_EMAIL"; fi
  if command -v zed >/dev/null 2>&1 || { ((DRY_RUN)) && is_chosen zed; }; then
    git_set_if_empty core.editor "zed --wait"
  fi
}

post_colima() {
  # Lets "docker compose" find the Homebrew plugin. Docker Desktop brings its own.
  local plugin="$HOME/.docker/cli-plugins/docker-compose" compose
  if [[ -e "$plugin" ]] || app_exists Docker.app; then return 0; fi
  run mkdir -p "$HOME/.docker/cli-plugins"
  compose="$(brew_prefix)/opt/docker-compose/bin/docker-compose"
  if [[ ! -x "$compose" ]] && ((! DRY_RUN)); then compose="$(command -v docker-compose)"; fi
  # -f replaces a link that points nowhere; a working one was left alone above.
  run ln -sf "$compose" "$plugin"
}

post_node() {
  if ((! DRY_RUN)) && matches 'v[0-9]+\.' "$(fnm list 2>/dev/null)"; then
    say "fnm already has a Node version, leaving it alone"; return 0
  fi
  run fnm install --lts
  run fnm default lts-latest
}

post_python() {
  local dep
  if ((! DRY_RUN)) && matches '^3\.' "$(pyenv versions --bare 2>/dev/null)"; then
    say "pyenv already has a Python 3 version, leaving it alone"; return 0
  fi
  say "Python is compiled from source, so this one takes a few minutes"
  for dep in openssl@3 readline sqlite xz tcl-tk@8 zstd; do ensure_part "formula:$dep"; done
  run pyenv install --skip-existing 3
  if ((DRY_RUN)); then run pyenv global 3; else run pyenv global "$(pyenv latest 3)"; fi
}

post_java() {
  local home
  if ((DRY_RUN)); then
    run jenv add "<Java>"
    return 0
  fi
  # Temurin if we installed it, otherwise the Java that was already here.
  home="$(/usr/libexec/java_home -v "$JAVA_LTS" 2>/dev/null)" || home="$(/usr/libexec/java_home 2>/dev/null)" || {
    say "macOS doesn't list the Java that's already here, so add it to jenv yourself:  jenv add PATH"
    return 0
  }
  if [[ -n "$(jenv versions --bare 2>/dev/null)" ]]; then
    say "jenv already has a Java version, leaving it alone"
    return 0
  fi
  run mkdir -p "$HOME/.jenv/versions"
  run jenv add "$home"
  if [[ ! -f "$HOME/.jenv/version" ]]; then run jenv global "$(jenv versions --bare | head -1)"; fi
}

post_ruby() {
  local latest
  if ((DRY_RUN)); then
    run rbenv install "<latest Ruby>"; return 0
  fi
  if [[ -n "$(rbenv versions --bare 2>/dev/null)" ]]; then
    say "rbenv already has a Ruby version, leaving it alone"; return 0
  fi
  latest="$(rbenv install --list 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | tail -1)"
  run rbenv install --skip-existing "$latest"
  run rbenv global "$latest"
}

post_rust() {
  local rustup
  rustup="$(brew_prefix)/opt/rustup/bin/rustup"
  if [[ ! -x "$rustup" ]] && command -v rustup >/dev/null; then rustup=rustup; fi
  if ((! DRY_RUN)) && matches '^(stable|beta|nightly|[0-9])' "$("$rustup" toolchain list 2>/dev/null)"; then
    say "rustup already has a toolchain, leaving it alone"; return 0
  fi
  run "$rustup" default stable
}

post_terraform() {
  if ((! DRY_RUN)) && matches '[0-9]+\.[0-9]+' "$(tfenv list 2>/dev/null)"; then
    say "tfenv already has a Terraform version, leaving it alone"; return 0
  fi
  run tfenv install latest
  run tfenv use latest
}

# Added to the queue automatically, always last. Every line checks that the
# tool exists, so re-running with fewer boxes ticked never breaks the others.
post_shellconfig() {
  local profile rc
  # These are meant to expand when the shell starts, not now.
  # shellcheck disable=SC2016
  profile='for brew_path in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  if [ -x "$brew_path" ]; then eval "$("$brew_path" shellenv)"; break; fi
done
unset brew_path'
  # shellcheck disable=SC2016
  rc='if command -v zed >/dev/null; then
  export EDITOR="${EDITOR:-zed --wait}"
  export VISUAL="${VISUAL:-$EDITOR}"
fi
command -v fnm >/dev/null && eval "$(fnm env --use-on-cd --shell zsh)"
command -v pyenv >/dev/null && eval "$(pyenv init - zsh)"
command -v jenv >/dev/null && eval "$(jenv init -)"
command -v rbenv >/dev/null && eval "$(rbenv init - zsh)"
command -v direnv >/dev/null && eval "$(direnv hook zsh)"
[ -d "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/rustup/bin" ] && export PATH="${HOMEBREW_PREFIX:-/opt/homebrew}/opt/rustup/bin:$PATH"
true'
  write_block "$ZSH_DIR/.zprofile" "$profile"
  write_block "$ZSH_DIR/.zshrc" "$rc"
}

post_demo_quick() {
  CHANGED=1
  echo "Blink and you miss it"
  sleep 0.5
}
post_demo_noisy() {
  local n
  CHANGED=1
  for ((n = 1; n <= 120; n++)); do
    echo "noisy line $n"
    sleep 0.02
  done
}
post_demo_wide() {
  local n
  CHANGED=1
  for ((n = 1; n <= 12; n++)); do
    printf 'wide %s ' "$n"
    printf 'a-very-long-path/%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20
    echo
    printf '\033[31mcolour\033[0m and a progress bar: 10%%\r 50%%\r 100%% done\n'
    sleep 0.1
  done
}
post_demo_fail() {
  CHANGED=1
  echo "Warming up"
  sleep 0.5
  echo "Error: slipped on a banana peel"; return 1
}
post_demo_slow() {
  local n
  CHANGED=1
  for ((n = 1; n <= 12; n++)); do
    echo "step $n of 12"
    sleep 0.5
  done
}

# ---------------------------------------------------------------------------
# Running the queue
# ---------------------------------------------------------------------------
install_item() {
  local i="$1" part
  set -e
  CHANGED=0
  for part in ${SPECS[i]}; do ensure_part "$part"; done
  if declare -F "post_${IDS[i]}" >/dev/null; then "post_${IDS[i]}"; fi
  if ((! CHANGED)); then exit "$UNCHANGED_CODE"; fi
  exit 0
}

tail_log() {
  # Last N lines, keeping only what a terminal would show after a \r redraw.
  tail -c 24000 "$1" 2>/dev/null | LC_ALL=C sed \
    -e $'s/\033\\[[0-9;?]*[a-zA-Z]//g' -e $'s/\033][^\007]*\007//g' \
    -e $'s/\r*$//' -e $'s/.*\r//' -e $'s/\t/  /g' |
    LC_ALL=C tr -d '\000-\011\013-\037\177' | grep -av '^ *$' | tail -n "$2"
}

progress_bar() {
  local cells=$((COLS - 52)) filled c colours=(39 38 44 43 49 48 84 83 119 118)
  ((cells < 4)) && cells=4
  filled=$(($1 * cells / $2))
  BAR=""
  for ((c = 0; c < cells; c++)); do
    if ((c < filled)); then
      if [[ -n "$RESET" ]]; then BAR="${BAR}${ESC}[38;5;${colours[c * 10 / cells]}m"; fi
      BAR="${BAR}${BAR_FULL}"
    else
      BAR="${BAR}${DIM}${BAR_EMPTY}${RESET}"
    fi
  done
  BAR="[${BAR}${RESET}]"
}

status_icon() {
  case "$1" in
    ok) ICON="$I_OK" ;; same) ICON="$I_SAME" ;; fail) ICON="$I_BAD" ;; *) ICON="$I_STOP" ;;
  esac
}

draw_progress() {
  local pos="$1" tick="$2" total=${#QUEUE[@]} i q line width text room quip next="" rule
  local rows=()
  i=${QUEUE[pos]}
  term_size
  progress_bar "$pos" "$total"
  quip="${QUIPS[(tick / 30 + pos * 5) % ${#QUIPS[@]}]}"
  ((pos + 1 < total)) && next="   next: $(title_of "${QUEUE[pos + 1]}")"

  frame_start
  frame_line ""
  frame_line "  ${BOLD}${I_ROCKET}Setting up your Mac${RESET}  ${BAR} ${BOLD}${pos}/${total}${RESET} $((pos * 100 / total))% ${I_CLOCK}$(printf '%02d:%02d' $((SECONDS / 60)) $((SECONDS % 60)))"
  frame_line ""
  frame_line "  ${CYAN}${SPINNER[tick % ${#SPINNER[@]}]}${RESET} ${BOLD}Installing $(title_of "$i")...${RESET}${DIM}${next}"
  frame_line "    ${DIM}${quip}"

  # Finished items, wrapped to the window, newest rows kept.
  line=""
  width=0
  for ((q = 0; q < pos; q++)); do
    status_icon "${STATUS[QUEUE[q]]}"
    text="${LABELS[QUEUE[q]]}"
    if ((width > 0 && width + ${#text} + 9 > COLS)); then
      rows[${#rows[@]}]="$line"
      line=""
      width=0
    fi
    line="${line}  ${ICON} ${text}"
    width=$((width + ${#text} + 7))
  done
  [[ -n "$line" ]] && rows[${#rows[@]}]="$line"
  q=$((${#rows[@]} - 3))
  ((q < 0)) && q=0
  for (( ; q < ${#rows[@]}; q++)); do frame_line "${rows[q]}"; done

  room=$((COLS - 18))
  ((room < 1)) && room=1
  rule="$(printf '%*s' "$room" '')"
  rule="${rule// /$RULE}"
  frame_line "  ${DIM}${RULE}${RULE} ${I_LOG}live log ${rule}"

  room=$((ROWS - FRAME_LINES))
  ((room > 20)) && room=20
  if ((room > 0)); then
    while IFS= read -r line; do
      frame_line "  ${DIM}${line:0:$((COLS > 4 ? COLS - 4 : 1))}"
    done < <(tail_log "${LOGS[i]}" "$room")
  fi
  frame_show
}

stop_child() {
  local n
  [[ -n "$CHILD_PID" ]] || return 0
  kill -TERM -- "-$CHILD_PID" 2>/dev/null
  for ((n = 0; n < 30; n++)); do
    kill -0 -- "-$CHILD_PID" 2>/dev/null || break
    sleep 0.1
  done
  kill -KILL -- "-$CHILD_PID" 2>/dev/null
  return 0
}

# Turn a failed log into one plain sentence.
explain_failure() {
  local line recent errors
  # Only the end of the log, so a passing mention earlier isn't blamed.
  recent="$(tail_log "$1" 25)"
  errors="$(grep -Ei 'error|failed|does not run' <<<"$recent")"
  if grep -Eiq 'could not resolve host|curl: \((5|6|7|28|35|56|60|92)\)|failed to connect|network is unreachable|timed out' <<<"$recent"; then
    echo "Network problem. Check the connection, VPN or proxy, then re-run."
  elif grep -Eiq 'sha-?256 mismatch|checksum.*(mismatch|does not match)' <<<"$recent"; then
    echo "The download didn't match its checksum. Don't bypass this; try again later."
  elif grep -Eiq 'no password was provided|incorrect password|a password is required|not in the sudoers|sudo is disabled' <<<"$recent"; then
    echo "It needed an admin password and didn't get one. Re-run to try again."
  elif grep -Eiq 'macos' <<<"$errors" && grep -Eiq 'macos (>=|version|[a-z0-9 .]+ or (newer|later))|does not run on' <<<"$errors"; then
    echo "It needs a newer macOS than this Mac has."
  elif grep -Eiq 'no space left' <<<"$recent"; then
    echo "The disk is full."
  else
    line="$(tail_log "$1" 200 | grep -Ei '^(error|fatal|.*error:)' | tail -1)"
    [[ -n "$line" ]] || line="$(tail_log "$1" 1)"
    echo "${line:-Unknown problem, see the log}"
  fi
}

run_one() {
  local pos="$1" i="${QUEUE[$1]}" rc=0 tick=0
  LOGS[i]="$LOG_DIR/${IDS[i]}.log"
  : >"${LOGS[i]}"

  if ((FULLSCREEN)); then
    # Job control gives the install its own process group, so Ctrl-C can stop all of it.
    set -m
    (install_item "$i") >"${LOGS[i]}" 2>&1 </dev/null 3>&- &
    CHILD_PID=$!
    set +m
    while kill -0 "$CHILD_PID" 2>/dev/null; do
      if ((INTERRUPTED)); then
        stop_child; break
      fi
      draw_progress "$pos" "$tick"
      tick=$((tick + 1))
      sleep 0.12
    done
    wait "$CHILD_PID" 2>/dev/null
    rc=$?
    CHILD_PID=""
  else
    say ""
    say "${BOLD}[$((pos + 1))/${#QUEUE[@]}] $(title_of "$i")${RESET}"
    (install_item "$i") </dev/null 2>&1 | tee "${LOGS[i]}"
    rc=${PIPESTATUS[0]}
  fi

  if ((rc == 0)); then
    STATUS[i]=ok
  elif ((rc == UNCHANGED_CODE)); then
    STATUS[i]=same
  elif ((INTERRUPTED)); then
    STATUS[i]=stop
    REASON[i]="Stopped part-way"
  else
    STATUS[i]=fail
    REASON[i]="$(explain_failure "${LOGS[i]}")"
  fi
}

run_queue() {
  local pos
  if ((INTERACTIVE && ! PLAIN)); then enter_screen; fi
  for ((pos = 0; pos < ${#QUEUE[@]}; pos++)); do
    if ((INTERRUPTED)); then
      STATUS[QUEUE[pos]]=stop
      REASON[QUEUE[pos]]="Not started"; continue
    fi
    run_one "$pos"
  done
  leave_screen
}

# ---------------------------------------------------------------------------
# Before and after
# ---------------------------------------------------------------------------
brew_prefix() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    echo /opt/homebrew
  elif [[ -x /usr/local/bin/brew ]]; then
    echo /usr/local
  elif [[ "$(uname -m)" == arm64 ]]; then
    echo /opt/homebrew
  else echo /usr/local; fi
}

load_brew() {
  local prefix
  prefix="$(brew_prefix)"
  BREW="$prefix/bin/brew"
  [[ -x "$BREW" ]] || return 1
  eval "$("$BREW" shellenv bash)"
  export HOMEBREW_NO_ENV_HINTS=1
  # The queue starts with one "brew update", so the other steps needn't repeat it.
  export HOMEBREW_NO_AUTO_UPDATE=1
  BREW_PINNED="$("$BREW" list --pinned 2>/dev/null)"
  BREW_FORMULAE="$("$BREW" list --formula -1 2>/dev/null)"
  BREW_CASKS="$("$BREW" list --cask -1 2>/dev/null)"
}

ensure_brew() {
  local noninteractive=()
  if [[ -x "$BREW" ]]; then return 0; fi
  if ((DRY_RUN)); then
    say "would install Homebrew (and Apple's Command Line Tools)"; return 0
  fi
  if [[ " $(id -Gn) " != *" admin "* ]]; then
    die "Homebrew needs an administrator account and this one isn't. Ask IT for admin access, then re-run."
  fi
  say ""
  say "🍺 ${BOLD}Installing Homebrew first.${RESET} It will ask for your Mac password and may take a few minutes."
  curl -fsSL -o "$TMP_DIR/brew.sh" https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh ||
    die "Couldn't download Homebrew. Check the connection, VPN or proxy, then re-run."
  # In this mode Homebrew never asks for a password, so only use it when nobody is here.
  if ((! INTERACTIVE)); then noninteractive=(NONINTERACTIVE=1); fi
  if ((INTERACTIVE)); then
    env ${noninteractive[@]+"${noninteractive[@]}"} /bin/bash "$TMP_DIR/brew.sh" <&3
  else
    env ${noninteractive[@]+"${noninteractive[@]}"} /bin/bash "$TMP_DIR/brew.sh"
  fi || die "Homebrew didn't install, so nothing else can. The messages above say why."
  load_brew || die "Homebrew installed but can't be found in $(brew_prefix)."
}

# Homebrew drops sudo approval on every run, so later password requests come
# through a macOS dialog instead of a prompt hidden behind the progress screen.
setup_askpass() {
  ((DRY_RUN || ! INTERACTIVE || PLAIN)) && return 0
  cat >"$TMP_DIR/askpass" <<'EOF'
#!/bin/bash
exec /usr/bin/osascript \
  -e 'display dialog "setup-mac.sh needs your Mac password to finish installing an app." & return & return & "It goes straight to sudo and is not saved." with title "Machine setup" default answer "" with hidden answer with icon caution' \
  -e 'text returned of result'
EOF
  chmod 700 "$TMP_DIR/askpass"
  export SUDO_ASKPASS="$TMP_DIR/askpass"
}

# Avoids running git on a brand new Mac, where it pops up an Xcode dialog.
git_value() {
  if [[ -f "$HOME/.gitconfig" || -f "${XDG_CONFIG_HOME:-$HOME/.config}/git/config" ]] &&
    { [[ -x "$(brew_prefix)/bin/git" ]] || xcode-select -p >/dev/null 2>&1; }; then
    git config --global --get "$1" 2>/dev/null
  fi
}

# ask PROMPT: puts the reply in ANSWER. Ctrl-C ends the script; bash 3.2 would
# otherwise ignore it here.
ask() {
  trap - INT
  printf '%s' "$1"
  IFS= read -r ANSWER <&3
  trap 'INTERRUPTED=1' INT
}

ask_git_identity() {
  is_chosen git || return 0
  local name email
  name="$(git_value user.name)"
  email="$(git_value user.email)"
  if ((INTERACTIVE && ! ASSUME_YES)); then
    if [[ -z "$name" ]]; then
      ask $'\nName for your git commits (enter to skip): '
      GIT_NAME="$ANSWER"
      name="$ANSWER"
    fi
    if [[ -z "$email" ]]; then
      ask 'Email for your git commits (enter to skip): '
      GIT_EMAIL="$ANSWER"
      email="$ANSWER"
    fi
  fi
  if [[ -z "$name" ]]; then note 'Set your git name:   git config --global user.name "Your Name"'; fi
  if [[ -z "$email" ]]; then note 'Set your git email:  git config --global user.email you@example.com'; fi
}

note() { NOTES[${#NOTES[@]}]="$1"; }

succeeded() {
  local i
  i="$(index_of "$1")" || return 1
  [[ "${STATUS[i]}" == ok || "${STATUS[i]}" == same ]]
}

collect_notes() {
  ((DRY_RUN)) && return 0
  if succeeded shellconfig; then note "Open a new terminal window so the new shell settings load."; fi
  if ((ADDED_OMZ_LINES)) && succeeded omz; then note "Oh My Zsh was added to the top of your .zshrc. Everything that was in it is still there."; fi
  if succeeded fnkeys; then note "If F1, F2 and so on don't work yet, log out and back in."; fi
  if succeeded autoupdate; then note "Homebrew now upgrades daily in the background. To turn it off:  brew autoupdate delete"; fi
  if succeeded maccy || succeeded rectangle || succeeded openlogi; then
    note "Open Maccy, Rectangle and OpenLogi (whichever you installed) once and allow them in System Settings > Privacy & Security > Accessibility."
  fi
  if succeeded docker; then note "Open Docker Desktop once to accept its terms and finish its setup."; fi
  if succeeded colima; then note "Start Colima when you need containers:  colima start"; fi
  if succeeded aws; then note "Sign in to AWS:           aws configure sso"; fi
  if succeeded gcloud; then note "Sign in to Google Cloud:  gcloud init"; fi
  if succeeded azure; then note "Sign in to Azure:         az login"; fi
}

summary() {
  local q i failed=0 stopped=0
  say ""
  for ((q = 0; q < ${#QUEUE[@]}; q++)); do
    i=${QUEUE[q]}
    status_icon "${STATUS[i]}"
    case "${STATUS[i]}" in
      ok) if ((DRY_RUN)); then say "  $ICON ${LABELS[i]} ${DIM}(dry run)${RESET}"; else say "  $ICON ${LABELS[i]}"; fi ;;
      same) say "  $ICON ${LABELS[i]} ${DIM}(already set up)${RESET}" ;;
      fail)
        failed=$((failed + 1))
        say "  $ICON ${BOLD}${LABELS[i]}${RESET}: ${REASON[i]}"
        if ((! DRY_RUN && ! DEMO)); then say "       ${DIM}Log: ${LOGS[i]}${RESET}"; fi
        ;;
      *)
        stopped=$((stopped + 1))
        say "  $ICON ${LABELS[i]} ${DIM}(${REASON[i]})${RESET}"
        ;;
    esac
  done
  say ""
  if ((INTERRUPTED)); then
    say "${BOLD}Stopped early.${RESET} Re-run any time; finished items are skipped."
  elif ((failed)); then
    say "${BOLD}Finished with ${failed} problem(s)${RESET} in $((SECONDS / 60))m $((SECONDS % 60))s. Re-run any time; finished items are skipped."
  elif ((DRY_RUN)); then
    say "${BOLD}Dry run finished.${RESET} Nothing was changed."
  else
    say "${BOLD}${I_PARTY}All done in $((SECONDS / 60))m $((SECONDS % 60))s. Enjoy your new Mac!${RESET}"
  fi
  if ((${#NOTES[@]})); then
    say ""
    say "${BOLD}${I_TODO}Left for you${RESET}"
    for ((q = 0; q < ${#NOTES[@]}; q++)); do say "  - ${NOTES[q]}"; done
  fi
  if ((! DRY_RUN && ! DEMO)); then
    say ""
    say "${DIM}Full logs: $LOG_DIR${RESET}"
  fi
  ((failed == 0 && ! INTERRUPTED))
}

offer_gh_login() {
  ((DRY_RUN || INTERRUPTED)) && return 0
  succeeded git || return 0
  gh auth status >/dev/null 2>&1 && return 0
  if ((! INTERACTIVE || ASSUME_YES)); then
    say "Sign in to GitHub when ready:  gh auth login"; return 0
  fi
  say ""
  ask 'Sign in to GitHub now? [Y/n] '
  case "$ANSWER" in
    [nN]*) say "Later, run:  gh auth login" ;;
    *) gh auth login <&3 ;;
  esac
}

usage() {
  cat <<'EOF'
Usage: bash setup-mac.sh [options]

  --yes         skip the checklist and install the defaults
  --only LIST   install only these, e.g. --only git,zed,node
  --skip LIST   uncheck these, e.g. --skip docker,openlogi
  --list        show every item and its id
  --dry-run     show what would happen without changing anything
  --plain       ordinary scrolling output instead of the progress screen
  --no-emoji    text only
  --demo        try the screens with pretend installs
  --help        this message
EOF
}

parse_args() {
  while (($#)); do
    case "$1" in
      --yes | -y) ASSUME_YES=1 ;;
      --only)
        [[ -n "${2:-}" ]] || die "--only needs a list, e.g. --only git,zed"
        ONLY="$2"; shift
        ;;
      --skip)
        [[ -n "${2:-}" ]] || die "--skip needs a list, e.g. --skip docker"
        SKIP="$2"; shift
        ;;
      --list) LIST=1 ;;
      --dry-run) DRY_RUN=1 ;;
      --plain) PLAIN=1 ;;
      --no-emoji) NO_EMOJI=1 ;;
      --demo) DEMO=1 ;;
      --help | -h)
        usage; exit 0
        ;;
      *)
        usage >&2
        die "Unknown option: $1"
        ;;
    esac
    shift
  done
}

apply_lists() {
  local id i
  if [[ -n "$ONLY" ]]; then
    set_all 0
    for id in ${ONLY//,/ }; do
      i="$(index_of "$id")" || die "Unknown item '$id'. See --list."
      [[ -z "${UNAVAIL[i]}" ]] || die "'$id' isn't available here: ${UNAVAIL[i]}"
      CHOSEN[i]=1
    done
  fi
  for id in ${SKIP//,/ }; do
    i="$(index_of "$id")" || die "Unknown item '$id'. See --list."
    CHOSEN[i]=0
  done
}

# Runs from the EXIT trap below.
# shellcheck disable=SC2329
cleanup() {
  stop_child
  leave_screen
  [[ -n "$TMP_DIR" ]] && rm -rf "$TMP_DIR"
}

main() {
  local i
  LIST=0
  setup_looks
  parse_args "$@"
  setup_looks
  [[ "$(uname -s)" == Darwin ]] || die "This script is for macOS. On Windows use setup-windows.ps1."
  ((EUID != 0)) || die "Run this as yourself, not with sudo. It asks for a password when it needs one."

  if { exec 3<>/dev/tty; } 2>/dev/null && [[ -t 1 ]]; then INTERACTIVE=1; fi
  TMP_DIR="$(mktemp -d)" || die "Couldn't create a temporary folder."
  trap cleanup EXIT
  trap 'INTERRUPTED=1' INT
  trap 'exit 143' TERM HUP

  load_brew
  if ((DEMO)); then define_demo_items; else define_items; fi

  if ((LIST)); then
    for ((i = 0; i < ${#IDS[@]}; i++)); do
      printf '%-12s %-4s %-20s %s\n' "${IDS[i]}" "$( ((DEFAULTS[i])) && echo '[x]' || echo '[ ]')" "${LABELS[i]}" "${UNAVAIL[i]:-${DESCS[i]}}"
    done
    exit 0
  fi

  detect_installed
  apply_lists

  if ((! ASSUME_YES)) && [[ -z "$ONLY" ]]; then
    ((INTERACTIVE)) || die "There's no terminal to show the checklist in. Use --yes for the defaults or --only LIST."
    checklist
  fi

  for ((i = 0; i < ${#IDS[@]}; i++)); do
    [[ "${CHOSEN[i]}" == 1 ]] && QUEUE[${#QUEUE[@]}]=$i
  done
  if ((! ${#QUEUE[@]})); then
    say "${I_WAVE}Nothing selected, so nothing to do. Bye!"; exit 0
  fi

  if ((DEMO)) || is_chosen dockapps; then
    load_dock_options
    if ((INTERACTIVE && ! ASSUME_YES)); then dock_picker; fi
  fi

  say "${BOLD}${I_WAVE}Let's set up this Mac!${RESET}"

  if ((DEMO)); then
    LOG_DIR="$TMP_DIR"
  else
    if zshrc_needs_omz; then ADDED_OMZ_LINES=1; fi
    report_copies
    ask_git_identity
    if ((DRY_RUN)); then
      LOG_DIR="$TMP_DIR"
    else
      LOG_DIR="$HOME/Library/Logs/machine-setup/$(date +%Y%m%d-%H%M%S)"
      mkdir -p "$LOG_DIR" || die "Couldn't create $LOG_DIR."
      caffeinate -i -w $$ 3>&- &
    fi
    ensure_brew
    ((INTERRUPTED)) && exit 130
    setup_askpass
    section ""
    for ((i = 0; i < ${#QUEUE[@]}; i++)); do
      if [[ -n "${SPECS[QUEUE[i]]}" ]]; then
        add brewupdate 1 🍺 "Homebrew" "" ""
        QUEUE=($((${#IDS[@]} - 1)) "${QUEUE[@]}")
        break
      fi
    done
    add shellconfig 1 🔧 "Shell config" "" ""
    QUEUE[${#QUEUE[@]}]=$((${#IDS[@]} - 1))
  fi

  SECONDS=0
  run_queue
  collect_notes
  summary
  i=$?
  ((DEMO)) || offer_gh_login
  exit "$i"
}

# Tests set this to load the functions without running anything.
[[ -n "${MACHINE_SETUP_TEST:-}" ]] || main "$@"
