#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Dev Environment Setup (main installer)
# This script is run from the local repo clone — never from a cached URL.
#
# By default, runs in MINIMAL mode: copies configs and installs core tools
# (gh, nvm, node, claude) without sudo. Use --full for brew/pyenv/tailscale.
#
# Options:
#   --full            Full setup: install packages + configs (needs sudo/brew)
#   --skip-ssh        Skip SSH setup (passed to private repo)
#   --skip-claude     Skip Claude Code setup
#   --skip-tmux       Skip tmux setup
#   --skip-tailscale  Skip Tailscale setup
#   --skip-brew       Skip Homebrew package installation
#   --skip-shell      Skip shell (zsh) config setup
#   --skip-git        Skip git config setup
#   --skip-private    Skip private repo setup entirely
#   --orbital         Also install Orbital work tooling (off by default; private repo)
#   --personal        Set up the personal workstation profile (off by default; private repo)
#   --orca            Install the daily build of my own Orca (macOS, off by default; private repo)
#   --orca-features=a,b
#                     Implies --orca; build exactly these Orca features (default: the private repo's)
#   --orca-awake      Keep the Mac awake while Orca runs, via Amphetamine (macOS, off by default)
#   --only <module>   Run only the specified module
#   --dry-run         Show what would be done without making changes
#   -h, --help        Show this help message
# =============================================================================

PRIVATE_REPO_URL="https://github.com/shr1ram/dev-setup-private.git"
CLONE_DIR="$HOME/dev-setup"
PRIVATE_CLONE_DIR="$HOME/dev-setup-private"

# Defaults — minimal mode (configs only)
FULL=false
SKIP_SSH=false
SKIP_SSH_KEY=false   # public key generation; separate so --only private doesn't create keys
SKIP_CLAUDE=false
SKIP_TMUX=false
SKIP_TAILSCALE=false
SKIP_BREW=false
SKIP_SHELL=false
SKIP_GIT=false
SKIP_PRIVATE=false
SKIP_PRIVATE_FLAG=false   # --skip-private given explicitly; --only must not undo it
ORBITAL=false
PERSONAL=false
ORCA=false
ORCA_FEATURES=""   # --orca-features=a,b; empty means the private repo's default
ORCA_AWAKE=false
DRY_RUN=false
ONLY_MODULE=""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${BLUE}[INFO]${NC}  $*"; }
ok()    { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; }
prompt_header() { echo -e "\n${CYAN}━━━ $* ━━━${NC}\n"; }

usage() {
    sed -n '/^# =====/,/^# =====/p' "$0" | grep -v '=====' | sed 's/^# //'
    exit 0
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --full)           FULL=true ;;
        --skip-ssh)       SKIP_SSH=true ;;
        --skip-claude)    SKIP_CLAUDE=true ;;
        --skip-tmux)      SKIP_TMUX=true ;;
        --skip-tailscale) SKIP_TAILSCALE=true ;;
        --skip-brew)      SKIP_BREW=true ;;
        --skip-shell)     SKIP_SHELL=true ;;
        --skip-git)       SKIP_GIT=true ;;
        --skip-private)   SKIP_PRIVATE=true; SKIP_PRIVATE_FLAG=true ;;
        --orbital)        ORBITAL=true ;;
        --personal)       PERSONAL=true ;;
        --orca)           ORCA=true ;;
        --orca-features=*)
            ORCA=true; ORCA_FEATURES="${1#--orca-features=}"
            if [[ -z "$ORCA_FEATURES" ]]; then error "--orca-features needs a list, e.g. --orca-features=a,b"; exit 1; fi
            ;;
        --orca-awake)     ORCA_AWAKE=true ;;
        --only)
            ONLY_MODULE="$2"
            shift
            ;;
        --dry-run) DRY_RUN=true ;;
        -h|--help) usage ;;
        *) error "Unknown option: $1"; usage ;;
    esac
    shift
done

# If --only is set, skip everything except that module (implies --full)
if [[ -n "$ONLY_MODULE" ]]; then
    FULL=true
    SKIP_SSH=true; SKIP_SSH_KEY=true; SKIP_CLAUDE=true; SKIP_TMUX=true
    SKIP_TAILSCALE=true; SKIP_BREW=true; SKIP_SHELL=true; SKIP_GIT=true
    SKIP_PRIVATE=true
    ORCA_AWAKE=false   # --only <other module> means only that module
    case "$ONLY_MODULE" in
        ssh)       SKIP_SSH=false; SKIP_SSH_KEY=false; SKIP_PRIVATE=false; ORBITAL=false; PERSONAL=false; ORCA=false ;;
        claude)    SKIP_CLAUDE=false; SKIP_SHELL=false ;;  # claude needs nvm/node from shell setup
        tmux)      SKIP_TMUX=false ;;
        tailscale) SKIP_TAILSCALE=false ;;
        brew)      SKIP_BREW=false ;;
        shell)     SKIP_SHELL=false ;;
        git)       SKIP_GIT=false ;;
        private)   SKIP_PRIVATE=false; SKIP_SSH=false ;;  # + Orbital/personal/Orca only if their flags are given
        orbital)   ORBITAL=true; SKIP_PRIVATE=false ;;  # lives in the private repo
        personal)  PERSONAL=true; SKIP_PRIVATE=false ;;  # workstation profile, via the private repo
        orca)      # Orca daily build, via the private repo; macOS only, so nothing else to run elsewhere
            [[ "$(uname)" == Darwin ]] || { error "--only orca is macOS only"; exit 1; }
            ORCA=true; SKIP_PRIVATE=false ;;
        orca-awake) ORCA_AWAKE=true ;;
        *) error "Unknown module: $ONLY_MODULE"; exit 1 ;;
    esac
    if [[ "$SKIP_PRIVATE_FLAG" == true && "$SKIP_PRIVATE" == false ]]; then
        warn "--skip-private overrides --only $ONLY_MODULE, which needs the private repo"
        SKIP_PRIVATE=true
    fi
fi

backup_file() {
    local file="$1"
    if [[ ! -f "$file" ]]; then return; fi

    local backup="${file}.backup.$(date +%Y%m%d_%H%M%S)"
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would backup $file -> $backup"
    else
        cp "$file" "$backup"
        warn "Backed up $file -> $backup"

        # Keep only last 3 backups, remove older ones
        local base="${file}.backup."
        local count=0
        for old in $(ls -1t "${base}"* 2>/dev/null); do
            count=$((count + 1))
            if [[ $count -gt 3 ]]; then
                rm -f "$old"
            fi
        done
    fi
}

install_config() {
    local src="$1"
    local dest="$2"

    # Skip if content is identical
    if [[ -f "$dest" ]] && diff -q "$src" "$dest" &>/dev/null; then
        ok "$dest already up to date"
        return
    fi

    backup_file "$dest"
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would copy $src -> $dest"
        return
    fi
    mkdir -p "$(dirname "$dest")"
    cp "$src" "$dest"
    ok "Installed $dest"
}

# ─── Homebrew ────────────────────────────────────────────────────────────────
setup_brew() {
    if [[ "$FULL" != true ]] || [[ "$SKIP_BREW" == true ]]; then return; fi
    info "Setting up Homebrew..."

    if ! command -v brew &>/dev/null; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would install Homebrew"
        else
            /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
            if [[ -f /opt/homebrew/bin/brew ]]; then
                eval "$(/opt/homebrew/bin/brew shellenv)"
            fi
        fi
    else
        ok "Homebrew already installed"
    fi

    info "Installing packages from Brewfile..."
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would run: brew bundle --file=$CLONE_DIR/configs/Brewfile"
    else
        brew bundle --file="$CLONE_DIR/configs/Brewfile"
    fi
}

# ─── Git ─────────────────────────────────────────────────────────────────────
setup_git() {
    if [[ "$SKIP_GIT" == true ]]; then return; fi
    info "Setting up Git config..."
    install_config "$CLONE_DIR/configs/gitconfig" "$HOME/.gitconfig"
}

# ─── GitHub CLI ──────────────────────────────────────────────────────────────
setup_gh() {
    if command -v gh &>/dev/null; then
        ok "gh already installed ($(gh --version | head -1))"
        return
    fi

    info "Installing GitHub CLI..."

    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would install gh to ~/.local/bin"
        return
    fi

    local gh_version="2.88.1"
    local arch
    arch="$(uname -m)"
    local os
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"

    # Map architecture names
    case "$arch" in
        x86_64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        *) warn "Unsupported architecture: $arch. Skipping gh install."; return ;;
    esac

    # macOS uses brew in full mode; this standalone install is for linux/minimal
    local tarball="gh_${gh_version}_${os}_${arch}.tar.gz"
    local url="https://github.com/cli/cli/releases/download/v${gh_version}/${tarball}"
    local tmp_dir
    tmp_dir="$(mktemp -d)"

    if curl -sL "$url" | tar xz -C "$tmp_dir" 2>/dev/null; then
        mkdir -p "$HOME/.local/bin"
        cp "$tmp_dir"/gh_*/bin/gh "$HOME/.local/bin/gh"
        chmod +x "$HOME/.local/bin/gh"
        export PATH="$HOME/.local/bin:$PATH"
        ok "Installed gh to ~/.local/bin/gh"
    else
        warn "Failed to download gh. Skipping."
    fi

    rm -rf "$tmp_dir"
}

# ─── GitHub Auth ─────────────────────────────────────────────────────────────
setup_gh_auth() {
    if ! command -v gh &>/dev/null; then
        warn "gh not available. Skipping GitHub auth."
        return 1
    fi

    info "Checking GitHub authentication..."

    if gh auth status &>/dev/null; then
        ok "Already authenticated with GitHub"
        return
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would run: gh auth login"
        return
    fi

    # Skip interactive login if stdin is not a terminal (e.g. curl | bash)
    if [[ ! -t 0 ]]; then
        warn "Non-interactive mode — skipping gh auth. Run 'gh auth login' manually."
        return 1
    fi

    info "GitHub authentication required for private repo access."
    gh auth login
}

# ─── Shell ───────────────────────────────────────────────────────────────────
setup_shell() {
    if [[ "$SKIP_SHELL" == true ]]; then return; fi
    info "Setting up shell config..."
    install_config "$CLONE_DIR/configs/zshrc" "$HOME/.zshrc"
    install_config "$CLONE_DIR/configs/bashrc" "$HOME/.bashrc"
    install_config "$CLONE_DIR/configs/cshrc" "$HOME/.cshrc"

    # pyenv requires brew — full mode only
    if [[ "$FULL" == true ]]; then
        if ! command -v pyenv &>/dev/null; then
            if [[ "$DRY_RUN" == true ]]; then
                info "[DRY RUN] Would install pyenv"
            else
                brew install pyenv 2>/dev/null || true
            fi
        fi
    fi

    # nvm is a curl install — no sudo needed, runs in minimal mode
    if [[ ! -d "$HOME/.nvm" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would install nvm"
        else
            info "Installing nvm..."
            curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
            export NVM_DIR="$HOME/.nvm"
            [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        fi
    else
        export NVM_DIR="$HOME/.nvm"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
    fi

    # Ensure node/npm are available (needed for Claude Code)
    if command -v nvm &>/dev/null && ! command -v node &>/dev/null; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would install Node.js LTS via nvm"
        else
            info "Installing Node.js LTS..."
            nvm install --lts
        fi
    fi
}

# ─── SSH key generation ─────────────────────────────────────────────────────
setup_ssh_key() {
    if [[ "$SKIP_SSH" == true || "$SKIP_SSH_KEY" == true ]]; then return; fi
    info "Checking SSH key..."

    if [[ -f "$HOME/.ssh/id_ed25519" ]]; then
        ok "SSH key already exists"
        return
    fi

    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"

    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would generate SSH key"
        return
    fi

    # Skip interactive prompt if stdin is not a terminal (e.g. curl | bash)
    if [[ ! -t 0 ]]; then
        info "Non-interactive mode — skipping SSH key generation. Run setup.sh again interactively to generate."
        return
    fi

    read -rp "Generate SSH key? Enter email (or press Enter to skip): " ssh_email
    if [[ -n "$ssh_email" ]]; then
        ssh-keygen -t ed25519 -C "$ssh_email" -f "$HOME/.ssh/id_ed25519"
        ok "SSH key generated."
        echo ""
        cat "$HOME/.ssh/id_ed25519.pub"
        echo ""
        info "Add to GitHub: gh ssh-key add ~/.ssh/id_ed25519.pub --title \"$(hostname)\""
    fi
}

# ─── Tmux ────────────────────────────────────────────────────────────────────
setup_tmux() {
    if [[ "$SKIP_TMUX" == true ]]; then return; fi
    info "Setting up tmux..."

    if ! command -v tmux &>/dev/null; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would install tmux"
        elif command -v brew &>/dev/null; then
            brew install tmux
        elif command -v apt-get &>/dev/null; then
            info "Installing tmux via apt..."
            sudo apt-get install -y tmux 2>/dev/null || warn "Could not install tmux (may need sudo). Install manually: sudo apt-get install tmux"
        elif command -v yum &>/dev/null; then
            info "Installing tmux via yum..."
            sudo yum install -y tmux 2>/dev/null || warn "Could not install tmux (may need sudo). Install manually: sudo yum install tmux"
        else
            warn "No package manager found to install tmux. Install it manually."
        fi
    else
        ok "tmux already installed"
    fi

    if command -v tmux &>/dev/null || [[ "$DRY_RUN" == true ]]; then
        install_config "$CLONE_DIR/configs/tmux.conf" "$HOME/.tmux.conf"

        # Install TPM
        if [[ ! -d "$HOME/.tmux/plugins/tpm" ]]; then
            if [[ "$DRY_RUN" == true ]]; then
                info "[DRY RUN] Would install TPM"
            else
                git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
                ok "TPM installed. Press prefix + I inside tmux to install plugins."
            fi
        else
            ok "TPM already installed"
        fi
    else
        warn "tmux not found. Skipping config (run with --full to install)."
    fi
}

# ─── Tailscale ───────────────────────────────────────────────────────────────
setup_tailscale() {
    if [[ "$FULL" != true ]] || [[ "$SKIP_TAILSCALE" == true ]]; then return; fi
    info "Setting up Tailscale..."

    if [[ "$(uname)" == "Darwin" ]]; then
        if [[ -d "/Applications/Tailscale.app" ]]; then
            ok "Tailscale already installed"
        else
            if [[ "$DRY_RUN" == true ]]; then
                info "[DRY RUN] Would install Tailscale via brew cask"
            else
                brew install --cask tailscale
            fi
        fi
        info "Open Tailscale from Applications and sign in to connect."
    else
        if command -v tailscale &>/dev/null; then
            ok "Tailscale already installed"
        else
            if [[ "$DRY_RUN" == true ]]; then
                info "[DRY RUN] Would install Tailscale via curl"
            else
                curl -fsSL https://tailscale.com/install.sh | sh
            fi
        fi
        info "Run 'sudo tailscale up' to connect."
    fi
}

# ─── orca-awake (opt-in, macOS) ──────────────────────────────────────────────
# Compiles tools/orca-awake.swift and runs it as a launchd agent: it keeps the Mac awake through
# Amphetamine while Orca runs (indefinitely on AC, 2 hours on battery) and waits on app-launch and
# power-source events rather than polling. Off unless --orca-awake.
setup_orca_awake() {
    if [[ "$ORCA_AWAKE" != true ]]; then return; fi
    prompt_header "orca-awake"
    if [[ "$(uname)" != "Darwin" ]]; then
        warn "--orca-awake is macOS only; skipping"
        return
    fi
    # /usr/bin/swiftc is a shim that exists even without the command line tools
    if ! xcode-select -p &>/dev/null || ! command -v swiftc &>/dev/null; then
        warn "swiftc not found; install the Xcode command line tools (xcode-select --install) and re-run"
        return
    fi
    [[ -d /Applications/Amphetamine.app ]] || warn "Amphetamine is not installed (Mac App Store); orca-awake does nothing without it"

    local src="$CLONE_DIR/tools/orca-awake.swift"
    local bin="$HOME/.local/bin/orca-awake"
    local stamp="$HOME/.local/share/orca-awake/orca-awake.swift"   # source the binary was built from
    local label="dev-setup.orca-awake"
    local plist="$HOME/Library/LaunchAgents/$label.plist"
    local domain="gui/$(id -u)"

    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would compile $src -> $bin and load launchd agent $plist"
        return
    fi

    if [[ -x "$bin" && -f "$stamp" ]] && diff -q "$src" "$stamp" &>/dev/null; then
        ok "$bin already up to date"
    else
        mkdir -p "$(dirname "$bin")" "$(dirname "$stamp")"
        swiftc -O "$src" -o "$bin.new" && mv "$bin.new" "$bin" && cp "$src" "$stamp" || {
            error "Could not compile $src"; return; }
        ok "Built $bin"
    fi

    mkdir -p "$(dirname "$plist")" "$HOME/Library/Logs"
    cat > "$plist.new" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key><array><string>$bin</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/orca-awake.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/orca-awake.log</string>
</dict></plist>
EOF
    mv "$plist.new" "$plist"
    # Reload so a rebuilt binary or changed plist takes effect
    launchctl bootout "$domain/$label" 2>/dev/null || true
    if launchctl bootstrap "$domain" "$plist"; then
        ok "orca-awake running (log: ~/Library/Logs/orca-awake.log)"
    else
        error "Could not load $plist"
        return
    fi
    if [[ ! -f /etc/sudoers.d/amphetamine_PowerProtect ]]; then
        info "One-time step: let Amphetamine install Power Protect when it offers (needs Touch ID), so"
        info "the Mac stays awake with the lid closed and when you plug in or unplug."
    fi
    info "To turn it off: launchctl bootout $domain/$label && rm $plist, then end any session in Amphetamine"
}

# ─── Claude Code ─────────────────────────────────────────────────────────────
# Merge configs/claude_settings.json into ~/.claude/settings.json instead of copying over it: other tools
# (Orca's agent hooks) and hand edits live there too. The repo wins on the keys and list entries it sets;
# everything else is kept. ~/.claude/.dev-setup-settings-base.json records what was last installed, so
# entries later dropped from the repo are removed. See scripts/merge_settings.py.
install_claude_settings() {
    local src="$CLONE_DIR/configs/claude_settings.json"
    local dest="$HOME/.claude/settings.json"
    local base="$HOME/.claude/.dev-setup-settings-base.json"
    local merge="$CLONE_DIR/scripts/merge_settings.py"

    if [[ ! -f "$dest" ]]; then
        if command -v python3 &>/dev/null; then
            local check=0
            python3 -I "$merge" "$src" /dev/null /dev/null --dry-run >/dev/null || check=$?
            if [[ "$check" -eq 2 ]]; then
                error "Could not read $src; not installing it as $dest"
                return
            fi
        fi
        install_config "$src" "$dest"
        [[ "$DRY_RUN" == true ]] || cp "$src" "$base"
        return
    fi
    if ! command -v python3 &>/dev/null; then
        warn "python3 not found: leaving $dest unchanged (merging the repo's settings needs python3)"
        return
    fi

    # Every version of the settings file the repo has shipped, so entries an older install left behind are
    # recognised as the repo's (and removed when it dropped them), even on a machine with no base yet.
    local past_dir args=("$src" "$dest" "$base")
    past_dir="$(mktemp -d)"
    if git -C "$CLONE_DIR" rev-parse --git-dir &>/dev/null; then
        local sha n=0
        while read -r sha; do
            if git -C "$CLONE_DIR" show "${sha}:configs/claude_settings.json" > "$past_dir/$n.json" 2>/dev/null; then
                args+=(--past "$past_dir/$n.json")
            fi
            n=$((n + 1))
        done < <(git -C "$CLONE_DIR" log --format=%H -- configs/claude_settings.json)
    fi

    local rc=0
    python3 -I "$merge" "${args[@]}" --dry-run || rc=$?
    case "$rc" in
        0)  ok "$dest already has the repo's settings"
            # Record the base even when nothing changed, so later removals from the repo are tracked.
            if [[ "$DRY_RUN" != true ]] && ! python3 -I "$merge" "${args[@]}" >/dev/null; then
                warn "Could not record $base; settings removed from the repo later may be left in $dest"
            fi
            ;;
        10) if [[ "$DRY_RUN" == true ]]; then
                info "[DRY RUN] Would merge the changes above into $dest"
            else
                backup_file "$dest"
                local wrc=0
                python3 -I "$merge" "${args[@]}" >/dev/null || wrc=$?
                case "$wrc" in
                    0) ok "Merged the repo's settings into $dest" ;;
                    3) warn "Merged the repo's settings into $dest, but could not record $base" ;;
                    *) error "Could not merge settings into $dest; it is unchanged" ;;
                esac
            fi
            ;;
        *)  error "Could not merge the settings (see above); $dest is unchanged" ;;
    esac
    rm -rf "$past_dir"
}

# Every Claude session imports configs/claude_instructions.md (when to use the repo's skills).
# Appends one import line to ~/.claude/CLAUDE.md if it's missing; never rewrites the rest of that file,
# which may hold private notes.
link_claude_instructions() {
    local claude_md="$HOME/.claude/CLAUDE.md"
    # Home-relative, so a home directory containing spaces doesn't break the import (the clone is always
    # at ~/dev-setup; see CLONE_DIR).
    local line="@~/dev-setup/configs/claude_instructions.md"
    if [[ -f "$claude_md" ]] && grep -qxF "$line" "$claude_md"; then
        ok "$claude_md already imports the dev-setup instructions"
        return
    fi
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would append '$line' to $claude_md"
        return
    fi
    if ! printf '\n# Skill instructions (added by dev-setup)\n%s\n' "$line" >> "$claude_md"; then
        warn "Could not write to $claude_md; add this line by hand: $line"
        return
    fi
    ok "Added the dev-setup instructions to $claude_md"
}

setup_claude() {
    if [[ "$SKIP_CLAUDE" == true ]]; then return; fi
    info "Setting up Claude Code..."

    # The native installer (not npm or Homebrew): it updates itself in the background, and /restart
    # (relaunch into the same session after an update) needs it. Installs to ~/.local/bin, on PATH via
    # configs/*rc. Changed 2026-12-23 from npm, which Anthropic no longer recommends.
    if ! command -v claude &>/dev/null; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would install Claude Code with the native installer"
        else
            info "Installing Claude Code (native installer)..."
            if ! curl -fsSL https://claude.ai/install.sh | bash; then
                warn "Claude Code install failed. Retry: curl -fsSL https://claude.ai/install.sh | bash"
            fi
        fi
    else
        local claude_path
        claude_path="$(readlink -f "$(command -v claude)" 2>/dev/null || command -v claude)"
        if [[ "$claude_path" == "$HOME/.local/share/claude/"* ]]; then
            ok "Claude Code already installed (native)"
        else
            ok "Claude Code already installed ($claude_path)"
            warn "Not the native install, so no auto-updates or /restart. To switch: remove this copy (brew uninstall --cask claude-code, or npm uninstall -g @anthropic-ai/claude-code), then curl -fsSL https://claude.ai/install.sh | bash"
        fi
    fi

    mkdir -p "$HOME/.claude"
    install_claude_settings
    link_claude_instructions

    # Skills: symlink each skills/<name> into ~/.claude/skills (the repo copy is the source of truth)
    local skills_dir="$HOME/.claude/skills" backups="$HOME/.claude/skill-backups"
    [[ "$DRY_RUN" == true ]] || mkdir -p "$skills_dir"
    for skill in "$CLONE_DIR"/skills/*/; do
        [[ -f "$skill/SKILL.md" ]] || continue
        local name dest
        name="$(basename "$skill")"; dest="$skills_dir/$name"
        if [[ -L "$dest" && "$(readlink "$dest")" == "${skill%/}" ]]; then
            ok "Skill $name already linked"
        elif [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would link $dest -> ${skill%/}"
        else
            if [[ -e "$dest" && ! -L "$dest" ]]; then
                # Outside skills/: Claude Code loads every folder there with a SKILL.md as a skill.
                local backup="$backups/$name.backup.$(date +%Y%m%d_%H%M%S)"
                if ! { mkdir -p "$backups" && mv "$dest" "$backup"; }; then
                    error "Could not move $dest to $backup; not linking skill $name"
                    continue
                fi
                warn "Moved existing $dest to $backup"
            fi
            ln -sfn "${skill%/}" "$dest"
            ok "Linked skill $name"
        fi
    done
    # Remove links to skills that were deleted or renamed in the repo.
    for link in "$skills_dir"/*; do
        [[ -L "$link" ]] || continue
        local target; target="$(readlink "$link")"
        [[ "$target" == "$CLONE_DIR/skills/"* && ! -d "$target" ]] || continue
        if [[ "$DRY_RUN" == true ]]; then
            info "[DRY RUN] Would remove stale skill link $link"
        else
            rm "$link" && ok "Removed stale skill link $(basename "$link")"
        fi
    done
    # Per-skill dependencies (a skill's own scripts/setup.sh) are run on demand by the skill.
}

# ─── Private repo ───────────────────────────────────────────────────────────
setup_private() {
    if [[ "$SKIP_PRIVATE" == true ]]; then
        local why="--skip-private"
        [[ "$SKIP_PRIVATE_FLAG" == true ]] || why="not part of --only $ONLY_MODULE"
        if [[ "$ORBITAL" == true ]]; then
            warn "--orbital ignored: Orbital tooling lives in the private repo ($why)"
        fi
        if [[ "$PERSONAL" == true ]]; then
            warn "--personal ignored: the workstation is set up by the private repo ($why)"
        fi
        if [[ "$ORCA" == true ]]; then
            warn "--orca ignored: the Orca daily build is set up by the private repo ($why)"
        fi
        return 0
    fi

    prompt_header "Private Config Setup"

    # Ensure GitHub auth is set up first
    if ! setup_gh_auth; then
        warn "Skipping private repo setup."
        return
    fi

    # Flags passed through to the private setup
    local private_args=()
    [[ "$SKIP_SSH" == true ]] && private_args+=("--skip-ssh")
    [[ "$ORBITAL" == true ]] && private_args+=("--orbital")
    [[ "$PERSONAL" == true ]] && private_args+=("--personal")
    if [[ "$ORCA" == true && "$(uname)" != "Darwin" ]]; then
        warn "--orca is macOS only; not passing it to the private setup"
    elif [[ "$ORCA" == true ]]; then
        private_args+=("--orca")
        [[ -n "$ORCA_FEATURES" ]] && private_args+=("--orca-features=$ORCA_FEATURES")
    fi

    info "Cloning private config repo..."
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] Would clone/update $PRIVATE_REPO_URL -> $PRIVATE_CLONE_DIR"
        if [[ -n "$ORCA_FEATURES" && -f "$PRIVATE_CLONE_DIR/setup-private.sh" ]] \
            && ! private_supports_orca_features; then
            warn "[DRY RUN] The current $PRIVATE_CLONE_DIR doesn't support --orca-features; unless the update adds it, setup would stop here"
        fi
        info "[DRY RUN] Would run setup-private.sh ${private_args[*]+"${private_args[*]}"}"
        return
    fi

    if [[ -d "$PRIVATE_CLONE_DIR/.git" ]]; then
        info "Updating existing private repo..."
        git -C "$PRIVATE_CLONE_DIR" pull --ff-only
    else
        if ! git clone "$PRIVATE_REPO_URL" "$PRIVATE_CLONE_DIR" 2>/dev/null; then
            warn "Could not clone private repo. Check GitHub auth and repo access."
            return
        fi
    fi

    # An older private setup ignores unknown flags, so it would quietly build the default features.
    if [[ -n "$ORCA_FEATURES" ]] && ! private_supports_orca_features; then
        error "This version of setup-private.sh doesn't support --orca-features; stopping rather than building the default features."
        error "Update $PRIVATE_CLONE_DIR, or rerun with --orca and no feature list."
        exit 1
    fi

    bash "$PRIVATE_CLONE_DIR/setup-private.sh" "${private_args[@]+"${private_args[@]}"}"
}

# True if the private setup's usage header (what its --help prints) lists --orca-features.
private_supports_orca_features() {
    sed -n '/^# =====/,/^# =====/p' "$PRIVATE_CLONE_DIR/setup-private.sh" 2>/dev/null | grep -q -- '--orca-features'
}

# ─── Main ────────────────────────────────────────────────────────────────────
main() {
    echo ""
    echo "╔══════════════════════════════════════╗"
    echo "║       Dev Environment Setup          ║"
    echo "╚══════════════════════════════════════╝"
    echo ""

    if [[ "$DRY_RUN" == true ]]; then
        warn "DRY RUN mode — no changes will be made"
        echo ""
    fi

    if [[ "$FULL" == true ]]; then
        info "Running FULL setup (configs + package installs)"
    else
        info "Running MINIMAL setup (configs + core tools — use --full for brew/pyenv/tailscale)"
    fi

    ok "Running from local repo at $CLONE_DIR"
    echo ""

    setup_brew
    setup_git
    setup_shell
    setup_ssh_key
    setup_tmux
    setup_tailscale
    setup_gh
    setup_claude
    setup_orca_awake
    setup_private

    echo ""
    echo "╔══════════════════════════════════════╗"
    echo "║           Setup Complete!            ║"
    echo "╚══════════════════════════════════════╝"
    echo ""
    info "Restart your terminal for all changes to take effect."
}

main
