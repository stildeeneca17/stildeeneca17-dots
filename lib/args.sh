# shellcheck shell=bash disable=SC2034  # variables are read by the installers that source this file
# Command-line options shared by the installers.

DRY_RUN=false
ASSUME_YES=false
SET_SHELL=false
PROFILES="core"
VALID_PROFILES="core ai devops languages zsh orca"

usage() {
  cat <<EOF

  stildeeneca17-dots installer

  Usage: ./install.sh [--profile <list>] [--dry-run] [--yes] [--set-shell] [--help]

  --profile <list>  Comma-separated profiles to install. core is always included.
                    core       fish, starship, tmux, neovim, git and CLI tools
                    ai         OpenCode, Claude Code, Codex, Gemini CLI, Engram, Gentle-AI, GGA
                    devops     kubectl, helm, k9s, argocd, flux, terraform, azure-cli, Docker Desktop
                    languages  python, pyenv, deno, uv, poetry, pnpm
                    zsh        zsh, Oh My Zsh, Powerlevel10k
                    orca       Orca Desktop (macOS; on Windows use install.ps1 -WithOrca)
                    all        every profile above
  --dry-run         Show every action without installing, creating or moving anything
  --yes             Do not ask questions (does not change the default shell)
  --set-shell       Set fish as the default shell without asking
  --help            Show this help

EOF
}

_set_profiles() {
  local list="${1//,/ }" p
  [[ -n "${list// /}" ]] || die "--profile needs a value (e.g. --profile core,ai)"
  PROFILES="core"
  for p in $list; do
    if [[ "$p" == "all" ]]; then
      PROFILES="$VALID_PROFILES"
      return
    fi
    case " $VALID_PROFILES " in
      *" $p "*) has_profile "$p" || PROFILES="$PROFILES $p" ;;
      *) die "Unknown profile: $p (valid: $VALID_PROFILES, all)" ;;
    esac
  done
}

has_profile() {
  case " $PROFILES " in
    *" $1 "*) return 0 ;;
  esac
  return 1
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --dry-run) DRY_RUN=true ;;
      --yes | -y) ASSUME_YES=true ;;
      --set-shell) SET_SHELL=true ;;
      --profile)
        [[ $# -ge 2 ]] || die "--profile needs a value (e.g. --profile core,ai)"
        _set_profiles "$2"
        shift
        ;;
      --profile=*) _set_profiles "${1#*=}" ;;
      --help | -h)
        usage
        exit 0
        ;;
      *)
        usage
        die "Unknown option: $1"
        ;;
    esac
    shift
  done
}
