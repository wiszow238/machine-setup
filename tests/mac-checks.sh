#!/bin/bash
# Checks setup-mac.sh's config steps against a throwaway home folder.
# Installs nothing and leaves your own settings alone.
set -o pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
export HOME
HOME="$(mktemp -d)"
trap 'rm -rf "$HOME"' EXIT
export GIT_CONFIG_GLOBAL="$HOME/.gitconfig" MACHINE_SETUP_TEST=1
# shellcheck source=SCRIPTDIR/../setup-mac.sh
. "$repo/setup-mac.sh"
setup_looks
bad=0
check() { if [[ "$2" == "$3" ]]; then echo "ok    $1"; else
  echo "FAIL  $1: expected '$3', got '$2'"
  bad=1
fi; }

define_items
check "item ids are unique" "$(printf '%s\n' "${IDS[@]}" | sort | uniq -d)" ""

printf 'export KEEP_ME=1\n' >"$HOME/.zshrc"
# Used by post_git in the sourced script.
# shellcheck disable=SC2034
GIT_NAME="Test Person"
(
  set -e
  post_git
  post_shellconfig
) >/dev/null
check "first run succeeds" "$?" "0"
first="$(cat "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.gitconfig")"
check "second run changes nothing" "$(
  CHANGED=0
  post_git >/dev/null
  post_shellconfig >/dev/null
  echo "$CHANGED"
)" "0"
check "files are identical after two runs" "$(cat "$HOME/.zshrc" "$HOME/.zprofile" "$HOME/.gitconfig")" "$first"
check "existing .zshrc lines are kept" "$(head -1 "$HOME/.zshrc")" "export KEEP_ME=1"
check "git name is set when empty" "$(git config --global user.name)" "Test Person"
# shellcheck disable=SC2034
GIT_NAME="Someone Else"
post_git >/dev/null
check "git name is never overwritten" "$(git config --global user.name)" "Test Person"
for pair in "${GIT_ALIASES[@]}"; do check "alias ${pair%%=*}" "$(git config --global "alias.${pair%%=*}")" "${pair#*=}"; done
check "gst is status" "$(git config --global alias.gst)" "status"
zsh -n "$HOME/.zshrc" && zsh -n "$HOME/.zprofile"
check "zsh accepts the config" "$?" "0"

start="# >>> machine-setup >>>"
end="# <<< machine-setup <<<"
refuses() {
  printf '%s\n' "${@:2}" >"$HOME/broken"
  before="$(cat "$HOME/broken")"
  write_block "$HOME/broken" "x" >/dev/null
  check "damaged block refused: $1" "$? $(cat "$HOME/broken")" "1 $before"
}
refuses "no end" "$start" "mine"
refuses "second start without end" "$start" "x" "$end" "$start" "mine"
refuses "end without start" "mine" "$end"
refuses "start inside a block" "$start" "$start" "x" "$end" "mine"

# Oh My Zsh joins an existing .zshrc instead of replacing it.
mkdir -p "$HOME/.oh-my-zsh"
touch "$HOME/.oh-my-zsh/oh-my-zsh.sh"
printf 'alias mine=1\n' >"$HOME/.zshrc"
unset ZSH
(
  set -e
  post_omz
  post_shellconfig
) >/dev/null
(
  set -e
  post_omz
  post_shellconfig
) >/dev/null
# shellcheck disable=SC2016
check "omz: added once, above existing lines" "$(grep -nE 'oh-my-zsh.sh|alias mine' "$HOME/.zshrc" | cut -d: -f2 | tr '\n' '|')" 'source "$ZSH/oh-my-zsh.sh"|alias mine=1|'

# A custom zsh folder, set the way people usually do.
mkdir -p "$HOME/zdot"
# shellcheck disable=SC2016
printf 'ZDOTDIR="$HOME/zdot"\n' >"$HOME/.zshenv"
check "ZDOTDIR is found" "$(MACHINE_SETUP_TEST=1 /bin/bash -c '. "$1"; echo "$ZSH_DIR"' _ "$repo/setup-mac.sh")" "$HOME/zdot"
rm "$HOME/.zshenv"

mkdir -p "$HOME/.homebrew"
printf 'A=1' >"$HOME/.homebrew/brew.env"
(
  BREW=true
  # Called by post_autoupdate.
  # shellcheck disable=SC2329
  env() { :; }
  autoupdate_on() { return 1; }
  post_autoupdate
) >/dev/null
check "brew.env: existing line is kept" "$(head -1 "$HOME/.homebrew/brew.env")" "A=1"
check "brew.env: setting has its own line" "$(sed -n 2p "$HOME/.homebrew/brew.env")" "HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS=1"

why() {
  printf '%b' "$1" >"$HOME/log"
  explain_failure "$HOME/log"
}
check "failure: passing mention of macOS" "$(why 'Warning: requires macOS 14 for an extra\nError: banana\n')" "Error: banana"
check "failure: macOS too old" "$(why 'Error: This cask requires macOS 15 or newer.\n')" "It needs a newer macOS than this Mac has."
check "failure: network" "$(why 'curl: (6) Could not resolve host: x\nError: failed\n')" "Network problem. Check the connection, VPN or proxy, then re-run."

zed="$HOME/zed/settings.json"
zed_keymap "$zed" >/dev/null
check "zed: new file" "$(tr -d ' \n' <"$zed")" '{"base_keymap":"JetBrains"}'
printf '// A comment {\n{\n  // "base_keymap": "Atom",\n  "theme": "x"\n}\n' >"$zed"
zed_keymap "$zed" >/dev/null
check "zed: added to an existing file" "$(sed -n 3p "$zed")" '  "base_keymap": "JetBrains",'
check "zed: rest of the file is kept" "$(sed -n '1p;5p' "$zed" | tr '\n' '|')" '// A comment {|  "theme": "x"|'
printf '{\n  "base_keymap": "VSCode"\n}\n' >"$zed"
zed_keymap "$zed" >/dev/null
check "zed: an existing choice is kept" "$(grep -c VSCode "$zed")" "1"

# A made-up tool that Homebrew has, and one that came from somewhere else.
mkdir -p "$HOME/.local/bin"
printf '#!/bin/sh\n' >"$HOME/.local/bin/handmade"
chmod +x "$HOME/.local/bin/handmade"
IDS=() BREW_FORMULAE="frombrew" BREW_CASKS=""
add frombrew 1 x "From brew" "" "formula:frombrew"
add handmade 1 x "Handmade" "" "formula:handmade"
add missing 1 x "Missing" "" "formula:no-such-tool"
add mixed 1 x "Mixed" "" "formula:handmade formula:no-such-tool"
detect_installed
check "copies: Homebrew's own stays checked" "${CHOSEN[0]}${COPIES[0]}" "1"
# shellcheck disable=SC2088
check "copies: other copy is found and unchecked" "${CHOSEN[1]} ${COPIES[1]}" "0 ~/.local/bin/handmade"
check "copies: missing tool stays checked" "${CHOSEN[2]}${COPIES[2]}" "1"
check "copies: partly installed item stays checked" "${CHOSEN[3]}" "1"
exit "$bad"
