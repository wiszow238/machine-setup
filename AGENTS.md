# Rules for changing these scripts

## Structure
- `setup-mac.sh` and `setup-windows.ps1` must each work as a single downloaded file. No helper files or extra dependencies.
- Keep the two checklists in step. If an item exists on only one OS, say so in the README table.
- `dev/`, `tests/` and `.github/` are for development only. The scripts must never need them.

## Compatibility
- Mac: must run on `/bin/bash` 3.2. No associative arrays, `mapfile`, `${x,,}` or `&>>`.
- Windows: must run on Windows PowerShell 5.1. No `&&`, `||`, ternary, `??` or `?.`.
- `setup-windows.ps1` must contain only ASCII characters.

## Adding an item
- Confirm the package exists and isn't deprecated or renamed, in Homebrew and in Scoop or winget. Don't rely on memory.
- For languages, prefer a version manager.
- New items start unchecked unless the user says otherwise.
- Cloud CLIs are AWS, Google Cloud and Azure only, unless the user asks for another.
- Add one line to the item list, a `post_ID` function or `Invoke-PostInstall` case only if needed, and update the README table.

## Every install step
- Installs the latest version, upgrades what Homebrew or Scoop installed earlier, and is safe to run again.
- Never adds a second copy of something installed another way. Such items start unchecked and say where the copy is. The exceptions that stay checked are `git`, for its aliases, and bundles where Homebrew or Scoop installed at least one part.
- Leaves alone pinned packages, existing language versions and an existing Zed keymap.
- Works when only its extra setup runs, because the tool came from somewhere else.
- Don't pin versions. The exception is `JAVA_LTS` in the Mac script, because Homebrew has no "latest LTS" Java.
- Makes changes only through the helpers (`run`, `write_block`, `Invoke-Tool`, `Set-Block`), so dry run and the "already set up" status stay correct.
- Works in plain mode.
- Reports its own failure without stopping the other items.

## Display
- The log panel shows at most 20 lines and the screen must never scroll.
- Nothing may prompt while the progress screen is showing. Ask before it starts or after it ends.
- On the Mac, ask questions through `ask`, so Ctrl-C works in bash 3.2.
- Always restore the terminal, including after Ctrl-C or an error.
- Be fun and use emoji for progress. Keep errors, permission messages and the IT list plain.
- Every emoji needs a text fallback. In the Windows script, build emoji from character codes.

## Windows permissions
- Never assume admin. Mark items that need it with `-NeedsAdmin` and give an alternative.
- Never bypass company policy, antivirus or checksum checks. Explain what was blocked and what to ask IT for.
- Keep `Set-Plan` free of system calls so it can be tested with made-up facts.

## User config
- Never replace or move an existing shell file. Keep every line the user had.
- Edit shell files only inside the marked `machine-setup` block.
- Every line in that block must check that its tool exists.
- Never overwrite an existing git name, email or editor.
- Keep `gst` set to `status`.
- If the git aliases change, change them in both scripts and in the README table.

## Security
- This repo is public. No secrets, personal details or client names.
- Never store or log passwords.
- Download over HTTPS, from official sources only.

## Before finishing
Run these, and say plainly what you could not test:

```
bash dev/check.sh --fix      # formatting, lint, tests and dry runs for both scripts
bash setup-mac.sh --demo     # look at the Mac screens
pwsh setup-windows.ps1 -Demo # look at the Windows screens
```

If `dev/check.sh` reports a missing tool, say so. Don't treat that check as passed, and don't silence a lint rule without a comment saying why.

Don't run real installs on the user's machine. GitHub Actions does that on clean machines.
