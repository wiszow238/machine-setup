# 🚀 machine-setup

Set up a new Mac or Windows PC from a checklist. Pick what you want, watch it install, get a coffee.

## Mac

```bash
curl -fsSL -o setup-mac.sh https://raw.githubusercontent.com/wiszow238/machine-setup/main/setup-mac.sh
bash setup-mac.sh
```

You need an admin account. It asks for your Mac password, then installs Homebrew first.

## Windows

In a normal PowerShell window, **not** "Run as administrator":

```powershell
irm https://raw.githubusercontent.com/wiszow238/machine-setup/main/setup-windows.ps1 -OutFile setup-windows.ps1
powershell -ExecutionPolicy RemoteSigned -File .\setup-windows.ps1
```

It works out whether you have admin and what the PC allows, then greys out what won't work and says why. If it gets admin wrong, add `-Admin` or `-NoAdmin`.

Scoop adds each tool to your PATH, so open a new window when it finishes. If another copy installed for the whole PC would run instead, the script warns you. `node` works in PowerShell but not in Command Prompt, because `fnm` loads from your PowerShell profile.

If Windows says running scripts is disabled, that is a company policy. Ask IT to allow RemoteSigned scripts for your account.

## What's on the list

**Bold** is checked by default.

| | Mac | Windows |
|---|---|---|
| 👻 Terminal | **Ghostty** | **Windows Terminal** |
| 🐚 Shell | **Oh My Zsh** | **PowerShell 7 + Oh My Posh** |
| ⚡ Editor | **Zed**, JetBrains shortcuts | **Zed**, JetBrains shortcuts |
| 🌳 Git | **git, GitHub CLI, aliases** | **git, GitHub CLI, aliases** |
| 📋 Clipboard history | **Maccy** | **Ditto** |
| 🐭 Logitech mouse | **OpenLogi** | **OpenLogi** |
| 🪟 Window snapping | **Rectangle** | **PowerToys** |
| 🧰 CLI basics | **jq, wget, watch, just** | **jq, wget, just** |
| 👯 Pair programming | Tuple | |
| 🚢 Small Dock that hides itself | **on** | |
| 🧲 Dock apps | **pick from a list** | |
| 📑 Finder list view | **on** | |
| 🎹 F1, F2... as function keys | **on** | (set in the PC's BIOS) |
| 🔄 Daily Homebrew upgrades | **on** | |
| 📁 Per-folder env | direnv | |
| 🐳 Containers | **Docker Desktop**, Colima | **Docker Desktop** (needs admin) |
| 🐧 Linux | | WSL2 + Ubuntu (needs admin) |
| 🟢 Node | **fnm** | **fnm** |
| 🐍 Python | pyenv, uv | pyenv-win, uv |
| ☕ Java | Temurin (newest LTS) + jenv | Temurin (newest LTS) |
| 🐹 Go | Go | Go |
| 💎 Ruby | rbenv | |
| 🦀 Rust | rustup | rustup |
| 🧱 Terraform | tfenv | tenv |
| ☁️ Cloud CLIs | AWS, Google Cloud, Azure | AWS, Google Cloud, Azure |
| 🤖 AI tools | Claude, Claude Code, ChatGPT, Codex CLI, Gemini, Antigravity CLI, Cursor | The same, except Gemini |

## Options

| Mac | Windows | |
|---|---|---|
| `--yes` | `-Yes` | Skip the checklist and install the defaults |
| `--only git,zed` | `-Only git,zed` | Install only these |
| `--skip docker` | `-Skip docker` | Leave these out |
| `--list` | `-List` | Show every item and its id |
| `--dry-run` | `-DryRun` | Show what would happen, change nothing |
| `--plain` | `-Plain` | Scrolling output, no progress screen |
| `--no-emoji` | `-NoEmoji` | Text only |
| `--demo` | `-Demo` | Try the screens with pretend installs |

Running it again is safe. Anything already up to date is skipped. Your `.zshrc` or PowerShell profile keeps every line it had, and your git name and email are never overwritten.

## Versions and updates

- **New installs** always get the latest version. Node and Java use the newest long-term (LTS) release.
- **Running it again** upgrades the items you pick if Homebrew or Scoop installed them. On a Mac, open apps may close and reopen, including Docker Desktop.
- **Copies installed another way** (by IT or npm, for example) are found and left unchecked, and the script tells you where they are. It never adds a second copy. If you tick one anyway, only its extra setup runs. Git is the exception: it stays checked so you still get the aliases. A bundle such as CLI basics also stays checked if Homebrew or Scoop installed any part of it, so those parts keep getting upgrades.
- **Left alone:** pinned Homebrew packages, a Zed keymap you already chose, and Node, Python, Ruby, Rust or Terraform versions you already have, since projects may depend on them.
- **Dock apps** opens a second list. On a new Mac it offers everything macOS puts in the Dock, with Apps, Safari, Calendar, Notes, System Settings and Ghostty on. If you've already changed your Dock, it shows what's there now, plus Ghostty, and nothing changes unless you change it. With `--yes` there's no list: a new Dock gets those six apps and one you've changed is left alone.
- **Brew auto-update** upgrades everything Homebrew installed once a day, including things this script didn't install. It uses a community add-on, [domt4/autoupdate](https://github.com/DomT4/homebrew-autoupdate). Apps that update themselves are skipped, so it won't close them while you work. That setting lives in `~/.homebrew/brew.env` and also applies when you run `brew upgrade` yourself.
  - Turn it off: `brew autoupdate delete`
  - Keep one package at its current version: `brew pin NAME`

## Git aliases

The aliases come from [pivotal/workstation-setup](https://github.com/pivotal/workstation-setup), with one fix: `git gst` runs `git status`, which is broken in the original.

| Alias | Runs |
|---|---|
| `git gst` | `git status` |
| `git st` | `git status` |
| `git di` | `git diff` |
| `git co` | `git checkout` |
| `git ci` | `git commit` |
| `git cp` | `git cherry-pick` |
| `git br` | `git branch` |
| `git sta` | `git stash` |
| `git llog` | `git log --date=local` |
| `git flog` | `git log --pretty=fuller --decorate` |
| `git lg` | `git log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --date=relative` |
| `git lol` | `git log --graph --decorate --oneline` |
| `git lola` | `git log --graph --decorate --oneline --all` |
| `git blog` | `git log origin/master... --left-right` |
| `git ds` | `git diff --staged` |
| `git fixup` | `git commit --fixup` |
| `git squash` | `git commit --squash` |
| `git amendit` | `git commit --amend --no-edit` |
| `git unstage` | `git reset HEAD` |
| `git rum` | `git rebase master@{u}` |

`git blog` compares against `origin/master`, so it only works in repos that have a `master` branch.

## Working on the scripts

```bash
brew install shellcheck shfmt actionlint powershell   # once
bash dev/check.sh          # check everything
bash dev/check.sh --fix    # fix formatting, then check
```

On Windows, `.\dev\check.ps1` checks just the PowerShell files. GitHub Actions runs the same checks.

## Adding something

Each script has one list near the top, with one line per item. Add a line, then follow [AGENTS.md](AGENTS.md).
