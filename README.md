# dev-setup

Personal dev environment bootstrap. One command to set up a new machine.

Supports **macOS** and **Linux**. Windows is not currently supported.

## Quick Install

**From bash/zsh:**
```bash
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash
```

**From tcsh/csh** (common on lab machines):
```csh
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash
```

**Full mode** (adds Homebrew, pyenv, Tailscale):
```bash
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --full
```

**Work Mac** (adds the Orbital work tooling, off by default; see [below](#with-or-without-orbital-work-tooling)):
```bash
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --orbital
```

**Combine flags** freely, in any order, after `bash -s --`. For example, Orbital tooling but leave SSH alone:
```bash
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --orbital --skip-ssh
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --full --orbital
```

Once installed, re-run (or change flags) from the local copy, which pulls the latest first:
```bash
~/dev-setup/setup.sh --orbital --skip-ssh
```

Preview first with `--dry-run`:
```bash
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --dry-run
```

## How It Works

### Minimal (default)
1. Clones this repo to `~/dev-setup`
2. Copies config files (gitconfig, zshrc, bashrc, cshrc, tmux.conf); merges the Claude Code settings into `~/.claude/settings.json` (see below)
3. Installs core tools: nvm, Node.js LTS, Claude Code, gh, tmux
4. Generates SSH key if needed
5. Authenticates with GitHub and clones the **private** repo for SSH config (`~/.ssh/config`)

No Orbital tooling is installed unless you pass `--orbital` (or `--only orbital`).

### Full (`--full`)
Everything in minimal, plus:
- Installs Homebrew + packages from Brewfile
- Installs pyenv
- Installs Tailscale

### Orbital (`--orbital`, opt-in)
Adds the work tooling from the private repo's `orbital/` folder. On macOS it symlinks `~/.local/bin/gpu-login`, the GPU-session login helper, and it sets up the workstation's orbital profile (below). See the private repo's `orbital/README.md` for usage and one-time setup. Combine it with any other flags, e.g. `--full --orbital` or `--orbital --skip-ssh`.

### Workstation (`--orbital` / `--personal`, opt-in)
Either flag also clones my private workstation repo (project rules, plans and decisions) to `~/workstation` and sets up the profile of the same name. `--personal` does nothing else. Without either flag the workstation is left alone. Both flags are ignored with `--skip-private`, and with `--only` for any module other than `private`, `orbital` or `personal` (`--only ssh` turns them off). Details are in the private repo.

### orca-awake (`--orca-awake`, opt-in, macOS)
Keeps the Mac awake through [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704) while Orca is running: with no time limit on AC power, and for 2 hours on battery (counted from unplugging or opening Orca). When Orca quits, the session ends. Sessions let the display sleep but keep the Mac awake with the lid closed. It is a small Swift program (`tools/orca-awake.swift`) compiled to `~/.local/bin/orca-awake` and kept running by a launchd agent (`~/Library/LaunchAgents/dev-setup.orca-awake.plist`). It waits on app-launch and power-source events instead of polling, and only acts when the state changes, so a session you end by hand stays ended. It never replaces or ends a session you started yourself. Changes are logged to `~/Library/Logs/orca-awake.log`.

Needs Amphetamine (Mac App Store) and the Xcode command line tools (`swiftc`). One manual step: when Amphetamine offers to install **Power Protect**, accept it (Touch ID). Without it, closed-display mode needs a password each time, and plugging in or unplugging can put the Mac to sleep. To turn it off, stop the agent and end any session it left running:
```bash
launchctl bootout gui/$(id -u)/dev-setup.orca-awake && rm ~/Library/LaunchAgents/dev-setup.orca-awake.plist
osascript -e 'tell application "Amphetamine" to end session'
```

Existing files are backed up before overwriting (max 3 kept per file). Claude Code settings are merged rather than copied, because other tools (such as Orca's agent hooks) and hand edits live in the same file: the repo's keys and list entries win, everything else is kept, and entries later dropped from the repo are removed (`scripts/merge_settings.py`; needs `python3`, and leaves the file alone without it). Running again is safe: identical configs are skipped, and Claude settings only change where the repo's own keys and entries differ.

## What It Sets Up

| Module     | What it does                                    | Repo    | Mode    |
|------------|-------------------------------------------------|---------|---------|
| `git`      | Git config (name, email, credential helper)     | public  | minimal |
| `shell`    | Zsh, Bash, and tcsh/csh config + nvm + Node.js  | public  | minimal |
| `tmux`     | tmux install + config + TPM                     | public  | minimal |
| `gh`       | GitHub CLI (standalone binary)                  | public  | minimal |
| `claude`   | Claude Code install + settings, hooks, permissions, skills | public  | minimal |
| `ssh`      | SSH config (hosts, keys)                        | private | minimal |
| `orbital`  | Orbital work tooling (`gpu-login` on PATH, macOS) + the workstation's orbital profile | private | opt-in (`--orbital`) |
| `personal` | The workstation's personal profile (`~/workstation` clone) | private | opt-in (`--personal`) |
| `orca-awake` | Keep the Mac awake via Amphetamine while Orca runs (macOS) | public | opt-in (`--orca-awake`) |
| `brew`     | Installs Homebrew + packages from Brewfile      | public  | full    |
| `shell`    | + pyenv install                                 | public  | full    |
| `tailscale`| Tailscale VPN                                   | public  | full    |

## Options

```bash
./setup.sh --full              # Full setup (install packages + configs)
./setup.sh --skip-ssh          # Skip SSH: no key generation, no private ~/.ssh/config
./setup.sh --skip-claude       # Skip Claude Code setup
./setup.sh --skip-tmux         # Skip tmux
./setup.sh --skip-tailscale    # Skip Tailscale
./setup.sh --skip-brew         # Skip Homebrew packages
./setup.sh --skip-shell        # Skip zsh/bash/csh config
./setup.sh --skip-git          # Skip git config
./setup.sh --skip-private      # Skip private repo entirely (no SSH config)
./setup.sh --orbital           # Also install Orbital work tooling + workstation profile (off by default)
./setup.sh --personal          # Also set up the personal workstation profile (off by default)
./setup.sh --orca-awake        # Also keep the Mac awake while Orca runs (macOS, off by default)
./setup.sh --only tmux         # Only set up tmux
./setup.sh --only orbital      # Only set up the Orbital work tooling
./setup.sh --only personal     # Only set up the personal workstation profile
./setup.sh --only orca-awake   # Only set up orca-awake
./setup.sh --dry-run           # Preview without making changes
```

## With or without Orbital work tooling

Work-specific tooling for Orbital lives in the **private** repo under `orbital/`. It is **off by default**. The private repo itself (SSH config) still runs by default.

```bash
# Any machine (default): public + private (SSH config), no Orbital
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash

# Work Mac: also install the Orbital tooling
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --orbital

# No private repo at all (no GitHub auth, no SSH hosts, no Orbital)
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --skip-private

# Work Mac, Orbital tooling but don't touch ~/.ssh (no key generation, no ~/.ssh/config)
curl -sL https://raw.githubusercontent.com/shr1ram/dev-setup/main/setup.sh | bash -s -- --orbital --skip-ssh

# Add only the Orbital tooling to an already set-up machine
~/dev-setup/setup.sh --only orbital
```

The Orbital step is macOS-only and only symlinks `~/.local/bin/gpu-login` to the private repo's copy; it installs nothing system-wide. Leaving out `--orbital` means it isn't installed, but it doesn't remove a link from an earlier run (`rm ~/.local/bin/gpu-login` does). `--orbital` has no effect with `--skip-private`. Usage docs are in the private repo at `orbital/README.md`.

## Skills

`skills/<name>/` holds Claude Code skills; `setup.sh` symlinks each one into `~/.claude/skills/`.
- `antislop-prose`: keeps anything written for people honest and specific: no invented facts, claims no
  stronger than the evidence, no sales language, no vagueness. Applies to reports, docs, emails, slides and
  interface copy.
- `simple-ui`: for interfaces. Puts what the reader needs first, designs every state, and takes the look from
  the subject rather than a template. Its `scripts/render_check.py` takes desktop and phone screenshots of an
  HTML page (Playwright if installed, otherwise the local Chrome).
- `explainer-video` (archived): see below.

This is the `archive-skills` branch: it keeps every skill, including retired ones. `main` carries only the
skills in current use.

The `explainer-video` skill makes narrated, animated explainer videos entirely locally. Its Python
environment is not in git: the first run of the skill (or `skills/explainer-video/scripts/setup.sh`)
builds it inside the skill folder. The Kokoro voice weights (~330 MB) are not part of setup; `tts.py`
downloads them into the skill folder on its first run. Prerequisites:
- macOS: Homebrew. The skill's `setup.sh` installs `uv`, `ffmpeg`, `ffmpeg-full`, `cairo`, `pango` and
  `espeak-ng` with it if missing; BasicTeX (for equations) is optional and installed by hand.
- Linux: the system packages must already be installed: `uv`, `ffmpeg`, `espeak-ng`, cairo/pango dev
  headers and fontconfig. The skill's `setup.sh` stops with an error if any of these is missing. ffmpeg
  with libass (burned subtitles), TeX Live and the fonts TeX Gyre Heros + Nunito Sans are optional:
  `setup.sh` only reports whether they are present, and the skill falls back without them.

For unattended runs the skill writes `result.json` (see SKILL.md, "Unattended mode").

## Updating Configs

Configs in this repo are the source of truth. Don't edit live files (`~/.zshrc`, `~/.bashrc`, `~/.cshrc`, etc.) directly — edit the source in `configs/`, commit, push, and re-run `setup.sh`. Settings for one machine only (work paths, private variables) go in `~/.zshrc.local`, which `~/.zshrc` loads last and `setup.sh` never touches.

## Structure

```
dev-setup/
├── setup.sh                  # Bootstrapper (clones repo, runs install.sh)
├── scripts/
│   └── install.sh            # Main installer (always runs from local copy)
├── CLAUDE.md                 # Instructions for Claude Code
├── configs/
│   ├── Brewfile              # Homebrew packages
│   ├── gitconfig             # Git config
│   ├── zshrc                 # Zsh config
│   ├── bashrc                # Bash config
│   ├── cshrc                 # tcsh/csh config (lab machines)
│   ├── tmux.conf             # tmux config
│   └── claude_settings.json  # Claude Code settings + permissions (auto mode, Remote Control on for every interactive session)
├── skills/                   # Claude Code skills, symlinked into ~/.claude/skills by setup.sh
│   ├── antislop-prose/       # Honest, specific writing
│   ├── simple-ui/            # Interface principles and checks; scripts/render_check.py
│   └── explainer-video/      # Local explainer-video pipeline (Manim + Kokoro + ffmpeg)
│       ├── SKILL.md          # Workflow Claude follows
│       ├── scripts/          # tts.py, render.py, assemble.py, sheet.py, result.py, setup.sh,
│       │                     #   explainer_lib.py (scene helpers), _bootstrap.py, fonts.py, ffbin.py
│       ├── references/       # Styles, Manim patterns, script format, worked example
│       ├── evals/            # Test prompts + graders for the skill
│       ├── .venv/, models/   # Python env + model weights (gitignored; scripts/setup.sh rebuilds)
│       └── videos/           # Generated video projects (gitignored)
└── README.md
```
