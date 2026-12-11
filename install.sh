#!/usr/bin/env bash
#
# Bootstrap a new macOS or Linux machine with gperdomor/dotfiles.
#
# Steps:
#   1. OS prerequisites (build tools on Linux)
#   2. Homebrew (installs the Xcode Command Line Tools on macOS)
#   3. Mac App Store sign-in (macOS only)
#   4. 1Password app + 1Password CLI (via Homebrew)
#   5. mise (official installer)
#   6. mise bootstrap from the dotfiles repository (dotfiles skipped;
#      apply them afterwards with `mise dot apply`)

set -euo pipefail

readonly DOTFILES_REPO="https://github.com/gperdomor/dotfiles.git"
readonly DOTFILES_DIR="$HOME/.dotfiles"
readonly MISE_CONFIG_DIR="config/mise"

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

OS=""

# ─── Logging ────────────────────────────────────────────────────────────────

log_info()    { echo -e "${BLUE}ℹ️  $1${NC}"; }
log_success() { echo -e "${GREEN}✅  $1${NC}"; }
log_warning() { echo -e "${YELLOW}⚠️  $1${NC}"; }
log_error()   { echo -e "${RED}❌ $1${NC}" >&2; }
log_header()  { echo -e "${BOLD}${CYAN}$1${NC}"; }
log_title()   { echo -e "${BLUE}$1${NC}"; }

show_script_header() {
    echo
    log_header "═══════════════════════════════════════════════════════════════"
    log_header "$1"
    log_header "═══════════════════════════════════════════════════════════════"
    echo
}

# ─── Helpers ────────────────────────────────────────────────────────────────

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Wait for Enter. Reads from /dev/tty so it also works with `curl ... | bash`.
pause() {
    local message="${1:-Press Enter to continue...}"
    if [[ -r /dev/tty ]]; then
        read -r -p "$message" < /dev/tty || true
    else
        log_warning "No terminal available to wait for input, continuing..."
        sleep 3
    fi
}

# Ask a yes/no question. Returns 0 on yes, 1 otherwise (default: no).
confirm() {
    local reply=""
    if [[ -r /dev/tty ]]; then
        read -r -p "$1 (y/N): " reply < /dev/tty || true
    fi
    [[ "$reply" =~ ^[Yy]$ ]]
}

detect_os() {
    case "$(uname -s)" in
        Darwin) OS="macos" ;;
        Linux)  OS="linux" ;;
        *)
            log_error "Unsupported OS: $(uname -s). Only macOS and Linux are supported."
            exit 1
            ;;
    esac
    log_info "Detected OS: $OS ($(uname -m))"
}

# Load Homebrew into the current shell session
load_brew_env() {
    local candidate
    for candidate in \
        /opt/homebrew/bin/brew \
        /usr/local/bin/brew \
        /home/linuxbrew/.linuxbrew/bin/brew \
        "$HOME/.linuxbrew/bin/brew"; do
        if [[ -x "$candidate" ]]; then
            eval "$("$candidate" shellenv)"
            return 0
        fi
    done
    return 1
}

# ─── macOS prerequisites ────────────────────────────────────────────────────

sign_in_app_store() {
    echo
    log_info "Mac App Store sign-in"
    echo
    echo "💡 Please sign in to the Mac App Store with your Apple ID."
    echo "   This is required to install App Store apps during bootstrap."
    echo
    open -a "App Store" || log_warning "Could not open the App Store automatically"
    pause "Press Enter once you are signed in to the App Store..."
    log_success "App Store sign-in step completed"
}

# ─── Linux prerequisites ────────────────────────────────────────────────────

install_linux_prerequisites() {
    log_info "Installing Linux prerequisites (build tools, curl, git)..."

    if command_exists apt-get; then
        sudo apt-get update
        sudo apt-get install -y build-essential procps curl file git
    elif command_exists dnf; then
        sudo dnf group install -y development-tools || sudo dnf groupinstall -y 'Development Tools'
        sudo dnf install -y procps-ng curl file git
    elif command_exists pacman; then
        sudo pacman -Sy --needed --noconfirm base-devel procps-ng curl file git
    else
        log_warning "Unknown package manager. Make sure build tools, curl, file and git are installed."
        return 0
    fi

    log_success "Linux prerequisites installed"
}

# ─── Homebrew ───────────────────────────────────────────────────────────────

install_homebrew() {
    if command_exists brew || load_brew_env; then
        log_success "Homebrew is already installed"
        return 0
    fi

    log_info "Installing Homebrew..."
    if ! /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
        log_error "Failed to install Homebrew"
        exit 1
    fi

    if ! load_brew_env; then
        log_error "Homebrew was installed but 'brew' could not be found"
        exit 1
    fi
    log_success "Homebrew installed successfully"
}

# ─── 1Password ──────────────────────────────────────────────────────────────

onepassword_app_installed() {
    if [[ "$OS" == "macos" ]]; then
        [[ -d "/Applications/1Password.app" ]]
    else
        command_exists 1password
    fi
}

install_1password_app() {
    if onepassword_app_installed; then
        log_success "1Password app is already installed"
        return 0
    fi

    echo
    log_info "Installing 1Password desktop app..."
    if brew install --cask 1password; then
        log_success "1Password app installed successfully"
    elif [[ "$OS" == "linux" ]]; then
        log_warning "Could not install the 1Password app with Homebrew on Linux"
        log_info "Install it from https://1password.com/downloads/linux and continue"
        pause "Press Enter once 1Password is installed..."
    else
        log_error "Failed to install 1Password app"
        exit 1
    fi
}

install_1password_cli() {
    if command_exists op; then
        log_success "1Password CLI is already installed (version: $(op --version 2>/dev/null || echo unknown))"
        return 0
    fi

    echo
    log_info "Installing 1Password CLI..."
    if brew install 1password-cli; then
        log_success "1Password CLI installed successfully"
    elif [[ "$OS" == "linux" ]]; then
        log_warning "Could not install the 1Password CLI with Homebrew on Linux"
        log_info "Install it from https://developer.1password.com/docs/cli/get-started/ and continue"
        pause "Press Enter once the 1Password CLI is installed..."
    else
        log_error "Failed to install 1Password CLI"
        exit 1
    fi
}

setup_1password() {
    echo
    log_info "Setting up 1Password integration..."
    echo
    echo "💡 Please complete the following steps:"
    echo "  1. Open the 1Password desktop app"
    echo "  2. Sign in to all your accounts"
    echo "  3. Go to Settings → Developer"
    echo "  4. Enable 'Integrate with 1Password CLI'"
    echo "  5. Enable 'Use the SSH Agent'"
    if [[ "$OS" == "macos" ]]; then
        echo "  6. In macOS System Settings → Privacy & Security → Files and Folders → Terminal,"
        echo "     enable 'Data shared by 1Password Browser Helper and affiliated apps'"
    fi
    echo

    while true; do
        pause "Press Enter when you've completed the setup above..."
        echo
        log_info "Testing 1Password CLI integration..."

        if command_exists op && op account list >/dev/null 2>&1; then
            log_success "1Password CLI integration is working"
            return 0
        fi

        log_warning "1Password CLI integration test failed"
        echo "Troubleshooting tips:"
        echo "  • Make sure the 1Password desktop app is running and unlocked"
        echo "  • Verify CLI integration is enabled in Settings → Developer"
        echo "  • Check that you're signed in to at least one account"
        if [[ "$OS" == "macos" ]]; then
            echo "  • Allow your terminal app access to 'Data shared by 1Password Browser Helper and affiliated apps'"
            echo "    in System Settings → Privacy & Security → Files and Folders"
        fi
        echo

        if ! confirm "Would you like to try again?"; then
            log_warning "Continuing without a verified 1Password CLI integration"
            log_info "You can test it later with: op account list"
            return 0
        fi
    done
}

# ─── mise ───────────────────────────────────────────────────────────────────

install_mise() {
    # The official installer puts mise in ~/.local/bin
    export PATH="$HOME/.local/bin:$PATH"

    if command_exists mise; then
        log_success "mise is already installed ($(mise --version 2>/dev/null || echo unknown))"
        return 0
    fi

    echo
    log_info "Installing mise..."
    if ! curl -fsSL https://mise.run | sh; then
        log_error "Failed to install mise"
        exit 1
    fi

    if ! command_exists mise; then
        log_error "mise was installed but could not be found in PATH"
        exit 1
    fi
    log_success "mise installed successfully ($(mise --version))"
}

bootstrap_dotfiles() {
    echo
    log_info "Bootstrapping dotfiles with mise..."

    # With `curl ... | bash`, stdin is the script itself, so mise's
    # --prompt-vars would not wait for input. Read prompts from the terminal.
    local tty_in=/dev/stdin
    if [[ -r /dev/tty ]]; then
        tty_in=/dev/tty
    else
        log_warning "No terminal available: mise cannot prompt for variables"
    fi

    if ! mise bootstrap \
        --from "$DOTFILES_REPO" \
        --from-dir "$DOTFILES_DIR" \
        --config-dir "$MISE_CONFIG_DIR" \
        --skip dotfiles \
        --prompt-vars < "$tty_in"; then
        log_error "mise bootstrap failed"
        log_info "Re-run it manually with:"
        log_info "  mise bootstrap --from $DOTFILES_REPO --from-dir $DOTFILES_DIR --config-dir $MISE_CONFIG_DIR --skip dotfiles --prompt-vars"
        exit 1
    fi
    log_success "Dotfiles bootstrapped successfully"
}

# ─── Main ───────────────────────────────────────────────────────────────────

main() {
    show_script_header "🏠 Starting automated setup"

    detect_os

    # System prerequisites
    if [[ "$OS" == "linux" ]]; then
        install_linux_prerequisites
    fi
    install_homebrew
    if [[ "$OS" == "macos" ]]; then
        sign_in_app_store
    fi

    # 1Password
    install_1password_app
    install_1password_cli
    setup_1password

    # mise + dotfiles
    install_mise
    bootstrap_dotfiles

    show_script_header "✅ Installation script completed successfully!"

    log_info "What was installed:"
    if [[ "$OS" == "macos" ]]; then
        echo "  ✅ Xcode Command Line Tools (via Homebrew)"
    else
        echo "  ✅ Linux build prerequisites"
    fi
    echo "  ✅ Homebrew"
    echo "  ✅ 1Password app and CLI"
    echo "  ✅ mise"
    echo "  ✅ Dotfiles repo $DOTFILES_REPO bootstrapped in $DOTFILES_DIR (dotfiles not yet applied)"
    echo
    log_title "🚀 Next Steps:"
    echo "  • Dotfiles were not applied, since existing files could conflict. Preview and apply them with:"
    echo "      mise dot diff          # show what would change"
    echo "      mise dot apply         # apply (add --force to overwrite conflicting files)"
    echo "  • Open a new terminal to load your new shell configuration"
    echo "  • Edit your configuration in $DOTFILES_DIR"
    echo
}

trap 'log_error "Script failed on line $LINENO"' ERR

main "$@"
