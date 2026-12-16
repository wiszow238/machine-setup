#!/bin/bash
# Development only. Checks every script: syntax, format, lint, tests, dry runs.
#
#   bash dev/check.sh          check, change nothing
#   bash dev/check.sh --fix    fix formatting first
#
# A missing tool counts as a failure, so a pass always means everything ran.
cd "$(dirname "$0")/.." || exit 1

fix=0
case "${1:-}" in
  --fix) fix=1 ;;
  "") ;;
  *)
    echo "Usage: bash dev/check.sh [--fix]"
    exit 2
    ;;
esac

shell_files=(setup-mac.sh tests/mac-checks.sh dev/check.sh)
failed=0

# check NAME COMMAND...: prints the output only when the command fails.
check() {
  local name="$1" output
  shift
  if output="$("$@" 2>&1)"; then
    echo "ok    $name"
  else
    echo "FAIL  $name"
    printf '%s\n' "$output" | sed 's/^/      /'
    failed=$((failed + 1))
  fi
}

# need TOOL PACKAGE: fails the run when a tool is missing.
need() {
  command -v "$1" >/dev/null 2>&1 && return 0
  echo "FAIL  $1 is missing: brew install $2"
  failed=$((failed + 1))
  return 1
}

if need shfmt shfmt; then
  if ((fix)); then shfmt -w "${shell_files[@]}"; fi
  check "shell format (fix with --fix)" shfmt -d "${shell_files[@]}"
fi
for file in "${shell_files[@]}"; do check "$file syntax" /bin/bash -n "$file"; done
if need shellcheck shellcheck; then check "shell lint" shellcheck -x "${shell_files[@]}"; fi
if need actionlint actionlint; then check "GitHub workflow" actionlint; fi

if [[ "$(uname -s)" == Darwin ]]; then
  check "Mac tests" /bin/bash tests/mac-checks.sh
  check "Mac dry run" /bin/bash setup-mac.sh --yes --dry-run
  check "Mac demo" /bin/bash setup-mac.sh --demo --yes --plain --skip demo_fail
fi

if need pwsh powershell; then
  if ((fix)); then pwsh -NoProfile -File dev/check.ps1 -Fix; else pwsh -NoProfile -File dev/check.ps1; fi || failed=$((failed + 1))
fi

echo
if ((failed)); then
  echo "$failed problem(s) found"
  exit 1
fi
echo "Everything passed"
