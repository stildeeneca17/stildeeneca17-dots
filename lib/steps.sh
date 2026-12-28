# shellcheck shell=bash
# Install steps shared by os/macos and os/linux. They only deploy configs and call
# cross-platform installers; anything system-specific stays in os/<system>/install.sh.
# Requires lib/log.sh, args.sh, backup.sh, link.sh and DOTFILES_HOME.

# ── plan ───────────────────────────────────────────────────

# print_plan <system label> <detail line>, then ask to proceed unless --yes / --dry-run
print_plan() {
  echo ""
  echo -e "  ${BOLD_CYAN}──────────────────────────────────────────────────────${RESET}"
  echo -e "  ${BOLD_WHITE}  stildeeneca17-dots — $1${RESET}"
  echo -e "  ${BOLD_CYAN}──────────────────────────────────────────────────────${RESET}"
  echo -e "  ${GREEN}✓${RESET}  $2"
  if $DRY_RUN; then echo -e "  ${BOLD_YELLOW}DRY RUN — no changes will be made${RESET}"; fi
  echo ""
  echo -e "  ${BOLD_WHITE}Profiles:${RESET} ${BOLD_MAGENTA}$PROFILES${RESET}"
  echo -e "  ${DIM}Configs from home/ are symlinked into \$HOME. Anything they replace is moved to${RESET}"
  echo -e "  ${DIM}$BACKUP_DIR${RESET}"
  echo ""
  if ! $ASSUME_YES && ! $DRY_RUN; then
    local confirm
    ask_yn "Proceed with installation?" confirm "y"
    if [[ "$confirm" != "yes" ]]; then
      echo -e "  ${DIM}Installation cancelled.${RESET}"
      exit 0
    fi
  fi
}

# bundle_selected_profiles [extra always-on Brewfile...]
bundle_selected_profiles() {
  local profile extra
  log_step "📦  Packages"
  bundle_profile core "fish nvim tmux git"
  for extra in "$@"; do bundle_profile "$extra"; done
  for profile in ai devops languages zsh orca; do
    has_profile "$profile" || continue
    if [[ "$profile" == orca && "$(uname -s)" != Darwin ]]; then
      log_skip "orca — Orca Desktop runs on the Windows host (os\\windows\\install.ps1 -WithOrca) or on macOS, not here"
      continue
    fi
    bundle_profile "$profile"
  done
}

# print_next_steps [extra line...]  → summary plus the manual steps left
print_next_steps() {
  local n=1 line
  print_summary
  echo ""
  echo -e "  ${BOLD_WHITE}Next steps:${RESET}"
  echo -e "  ${CYAN}$n.${RESET}  Reload shell        ${DIM}exec fish${RESET}"
  n=$((n + 1))
  echo -e "  ${CYAN}$n.${RESET}  Neovim plugins      ${DIM}nvim  (auto-installs on first open)${RESET}"
  n=$((n + 1))
  for line in "$@"; do
    echo -e "  ${CYAN}$n.${RESET}  $line"
    n=$((n + 1))
  done
  if has_profile ai; then
    echo -e "  ${CYAN}$n.${RESET}  Engram              ${DIM}engram setup opencode && engram setup claude-code${RESET}"
    n=$((n + 1))
  fi
  if has_profile orca && [[ "$(uname -s)" == Darwin ]]; then
    echo -e "  ${CYAN}$n.${RESET}  Orca                ${DIM}open Orca from Applications and add your first repo${RESET}"
  fi
  echo ""
}

# ── helpers ────────────────────────────────────────────────

# git_clone <url> <dest> <label>
git_clone() {
  local url="$1" dest="$2" label="$3"
  if [[ -d "$dest" ]]; then
    log_skip "$label already present"
    return
  fi
  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would clone $label into ~/${dest#"$HOME"/}"
    return
  fi
  if git clone --depth=1 "$url" "$dest"; then
    log_ok "$label cloned"
  else
    add_warning "$label clone failed — run: git clone --depth=1 $url $dest"
  fi
}

# install_remote <command> <label> <url> <shell> <manual-url>
# Downloads an official install script to a temp file, then runs it.
install_remote() {
  local cmd="$1" label="$2" url="$3" shell="$4" manual="$5"
  if command -v "$cmd" >/dev/null 2>&1; then
    log_skip "$label already installed"
    return
  fi
  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would install $label from $url"
    return
  fi
  log_info "Installing $label..."
  local script
  script="$(mktemp)"
  if curl -fsSL "$url" -o "$script" && "$shell" "$script"; then
    log_ok "$label installed"
  else
    add_warning "$label install failed — install manually: $manual"
  fi
  rm -f "$script"
}

# ── core ───────────────────────────────────────────────────

step_fish() {
  log_step "🐚  Fish + Starship"
  link_files .config/fish
  link_path .config/starship.toml
}

step_tmux() {
  log_step "🪟  Tmux"
  git_clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm" "TPM"
  # tmux reads ~/.tmux.conf before ~/.config/tmux/tmux.conf, so an old copy would hide ours
  retire_file "$HOME/.tmux.conf" "Old ~/.tmux.conf moved to backup (config now lives in ~/.config/tmux)"
  link_path .config/tmux/tmux.conf
  if ! $DRY_RUN && [[ -x "$HOME/.tmux/plugins/tpm/bin/install_plugins" ]]; then
    if "$HOME/.tmux/plugins/tpm/bin/install_plugins" >/dev/null 2>&1; then
      log_ok "Tmux plugins installed"
    else
      add_warning "TPM plugin install had issues — press Ctrl+b I inside tmux to retry"
    fi
  fi
}

step_nvim() {
  log_step "📝  Neovim"
  link_path .config/nvim
}

step_git() {
  log_step "🔧  Git"
  link_files .config/git
  local name email overridden
  name="$(git config --global --get user.name 2>/dev/null || true)"
  email="$(git config --global --get user.email 2>/dev/null || true)"
  if [[ -z "$name" || -z "$email" ]]; then
    add_warning "Git identity missing — git config --global user.name \"Your Name\" && git config --global user.email you@example.com"
  fi
  if [[ -z "$(git config --get-all credential.helper 2>/dev/null || true)" ]]; then
    add_warning "No Git credential helper — gh auth login && gh auth setup-git"
  fi
  # ~/.gitconfig is never modified, but it wins over ~/.config/git/config: point out overlapping keys
  [[ -f "$HOME/.gitconfig" ]] || return 0
  overridden="$(comm -12 \
    <(git config -f "$HOME/.gitconfig" --name-only --list 2>/dev/null | grep -v '^user\.' | LC_ALL=C sort -u) \
    <(git config -f "$DOTFILES_HOME/.config/git/config" --name-only --list | LC_ALL=C sort -u) | tr '\n' ' ')"
  if [[ -n "$overridden" ]]; then
    # shellcheck disable=SC2088  # "~" is display text
    add_warning "~/.gitconfig overrides repo settings: ${overridden}— remove them with git config --global --unset <key> (likely left by the old installer)"
  fi
  if git config -f "$HOME/.gitconfig" --get core.excludesfile >/dev/null 2>&1; then
    # shellcheck disable=SC2088  # "~" is display text
    add_warning "~/.gitconfig sets core.excludesfile, so ~/.config/git/ignore is not used — git config --global --unset core.excludesfile"
  fi
}

# ── optional profiles ──────────────────────────────────────

step_zsh() {
  log_step "🐚  Zsh"
  if [[ -d "$HOME/.oh-my-zsh" ]]; then
    log_skip "Oh My Zsh already installed"
  else
    note_change
    if $DRY_RUN; then
      log_info "[dry-run] Would install Oh My Zsh"
    else
      local script
      script="$(mktemp)"
      if curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh -o "$script" &&
        RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh "$script"; then
        log_ok "Oh My Zsh installed"
      else
        add_warning "Oh My Zsh install failed — see https://ohmyz.sh"
      fi
      rm -f "$script"
    fi
  fi
  # Powerlevel10k must live in Oh My Zsh's custom themes (the brew formula alone is not enough)
  git_clone https://github.com/romkatv/powerlevel10k.git \
    "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k" "Powerlevel10k"
  link_path .zshrc
  link_path .p10k.zsh
}

step_ai() {
  log_step "🤖  AI tools"
  # The official installers put claude and codex in ~/.local/bin and opencode in ~/.opencode/bin.
  # Without these on PATH, a shell that does not add them would see the tools as missing and reinstall.
  case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH" ;; esac
  case ":$PATH:" in *":$HOME/.opencode/bin:"*) ;; *) PATH="$HOME/.opencode/bin:$PATH" ;; esac
  step_opencode
  install_remote claude "Claude Code" https://claude.ai/install.sh bash https://claude.ai/code
  install_remote codex "Codex CLI" https://chatgpt.com/codex/install.sh sh https://developers.openai.com/codex/cli
  # The Homebrew gemini-cli formula is disabled; npm is the maintained channel
  if command -v gemini >/dev/null 2>&1; then
    log_skip "Gemini CLI already installed"
  else
    note_change
    if $DRY_RUN; then
      log_info "[dry-run] Would install Gemini CLI (npm install -g @google/gemini-cli)"
    elif command -v npm >/dev/null 2>&1 && npm install -g @google/gemini-cli >/dev/null; then
      log_ok "Gemini CLI installed"
    else
      add_warning "Gemini CLI install failed — run: npm install -g @google/gemini-cli"
    fi
  fi
}

# ── OpenCode 2 ─────────────────────────────────────────────
# Installed with the official script (https://opencode.ai/docs) into ~/.opencode/bin, with no config.

OPENCODE_BIN_DIR="$HOME/.opencode/bin"
OPENCODE_INSTALL_URL="https://opencode.ai/v2/install"

# opencode_version <binary>  → "2.4.1" (empty if it does not run)
opencode_version() {
  "$1" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || true
}

step_opencode() {
  local current version script
  current="$(command -v opencode 2>/dev/null || true)"
  [[ -n "$current" ]] || current="$(test -x "$OPENCODE_BIN_DIR/opencode" && echo "$OPENCODE_BIN_DIR/opencode" || true)"
  version="$([[ -n "$current" ]] && opencode_version "$current" || true)"

  if [[ "${version%%.*}" == "2" ]]; then
    log_skip "OpenCode $version already installed"
  elif [[ -n "$current" && "$current" != "$OPENCODE_BIN_DIR/opencode" ]]; then
    # The V2 script only replaces a V1 installed by the curl script (~/.opencode/bin). The official
    # migration guide asks to remove package-managed V1 installs first, to avoid two binaries on PATH.
    add_warning "OpenCode ${version:-?} at $current came from a package manager. Remove it (brew uninstall opencode, or npm rm -g opencode-ai), then rerun to install OpenCode 2"
  else
    note_change
    if $DRY_RUN; then
      log_info "[dry-run] Would install OpenCode 2 from $OPENCODE_INSTALL_URL${version:+ (replacing $version)}"
    else
      log_info "Installing OpenCode 2..."
      script="$(mktemp)"
      local flags=()
      # fish and zsh configs are symlinks into this repo and already add ~/.opencode/bin to PATH,
      # so the script must not append to them. Other shells (bash) let it update their rc file.
      case "$(basename "${SHELL:-}")" in fish | zsh) flags=(--no-modify-path) ;; esac
      if curl -fsSL "$OPENCODE_INSTALL_URL" -o "$script" && bash "$script" "${flags[@]+"${flags[@]}"}"; then
        version="$(opencode_version "$OPENCODE_BIN_DIR/opencode")"
        if [[ "${version%%.*}" == "2" ]]; then
          log_ok "OpenCode $version installed"
        else
          add_warning "OpenCode installed but reports version '${version:-unknown}', expected 2.x — check: $OPENCODE_BIN_DIR/opencode --version"
        fi
      else
        add_warning "OpenCode 2 install failed — install manually: curl -fsSL $OPENCODE_INSTALL_URL | bash"
      fi
      rm -f "$script"
    fi
  fi

  # Plugins written for OpenCode 1 (copied by the old installer) cannot load in OpenCode 2.
  # A current engram.ts (from `engram setup opencode`) supports both and has a `setup:` V2 entry.
  local plugins="$HOME/.config/opencode/plugins"
  if [[ -f "$plugins/background-agents.ts" ]]; then
    # shellcheck disable=SC2088  # "~" is display text
    add_warning "~/.config/opencode/plugins/background-agents.ts is an OpenCode 1 plugin and does not run in OpenCode 2 — move it out of that folder"
  fi
  if [[ -f "$plugins/engram.ts" ]] && ! grep -qE '^export default .*setup' "$plugins/engram.ts"; then
    # shellcheck disable=SC2088  # "~" is display text
    add_warning "~/.config/opencode/plugins/engram.ts only supports OpenCode 1 — update it with: engram setup opencode"
  fi
}

# ── default shell ──────────────────────────────────────────

# step_default_shell <current login shell>
step_default_shell() {
  local current="$1" fish_path want="no"
  log_step "🐚  Default shell"
  fish_path="$(command -v fish 2>/dev/null || true)"
  if [[ -z "$fish_path" ]]; then
    if $DRY_RUN; then
      log_info "[dry-run] fish is not installed yet; would offer to make it the default shell"
    else
      add_warning "fish not found on PATH — default shell unchanged"
    fi
    return
  fi
  if [[ "$current" == "$fish_path" ]]; then
    log_skip "Fish is already the default shell"
    return
  fi
  if $SET_SHELL; then
    want="yes"
  elif ! $ASSUME_YES && ! $DRY_RUN; then
    ask_yn "Set Fish as your default shell?" want "y"
  fi
  if $DRY_RUN; then
    log_info "[dry-run] Default shell is ${current:-unknown}; would ask to switch to $fish_path (or use --set-shell)"
  elif [[ "$want" == "yes" ]]; then
    note_change
    if ! grep -qxF "$fish_path" /etc/shells; then
      echo "$fish_path" | sudo tee -a /etc/shells >/dev/null
    fi
    if chsh -s "$fish_path" || sudo chsh -s "$fish_path" "$(id -un)"; then
      log_ok "Default shell set to Fish ($fish_path)"
    else
      add_warning "chsh failed — run: chsh -s $fish_path"
    fi
  else
    log_skip "Default shell unchanged (${current:-unknown})"
  fi
}

# run_common_steps  → every shared step, in order, for the selected profiles
run_common_steps() {
  step_fish
  step_tmux
  step_nvim
  step_git
  if has_profile zsh; then step_zsh; fi
  if has_profile ai; then step_ai; fi
}
