# shellcheck shell=bash disable=SC2034  # variables are read by the installers that source this file
# Output, prompts and the change/warning tally shared by the installers.
# Compatible with bash 3.2 (macOS /bin/bash).

RESET="\033[0m"
DIM="\033[2m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
BLUE="\033[0;34m"
CYAN="\033[0;36m"
BOLD_WHITE="\033[1;37m"
BOLD_GREEN="\033[1;32m"
BOLD_YELLOW="\033[1;33m"
BOLD_CYAN="\033[1;36m"
BOLD_MAGENTA="\033[1;35m"
BOLD_RED="\033[1;31m"

CHANGES=0
WARNINGS=""

log_step() {
  echo ""
  echo -e "  ${BOLD_CYAN}$1${RESET}"
}
log_ok() { echo -e "  ${BOLD_GREEN}✅${RESET}  $1"; }
log_skip() { echo -e "  ${DIM}⏭   $1${RESET}"; }
log_info() { echo -e "  ${BLUE}›${RESET}   $1"; }
log_err() { echo -e "  ${BOLD_RED}✗${RESET}   $1" >&2; }
log_warn() { echo -e "  ${BOLD_YELLOW}⚠${RESET}   $1"; }

die() {
  log_err "$1"; exit 1
}

# Count one change (or one change that --dry-run would make).
note_change() { CHANGES=$((CHANGES + 1)); }

# Show a warning now and repeat it in the final summary.
add_warning() {
  log_warn "$1"
  WARNINGS="${WARNINGS}$1"$'\n'
}

# ask_yn <question> <var_name> [y|n]  → sets var_name to "yes" or "no"
ask_yn() {
  local question="$1" var_name="$2" default="${3:-y}" answer hint
  [[ "$default" == "y" ]] && hint="[Y/n]" || hint="[y/N]"
  while true; do
    read -r -p "$(echo -e "  ${BOLD_WHITE}$question${RESET} ${DIM}$hint${RESET} ")" answer
    answer="$(echo "${answer:-$default}" | tr '[:upper:]' '[:lower:]')"
    case "$answer" in
      y | yes)
        printf -v "$var_name" '%s' "yes"; return
        ;;
      n | no)
        printf -v "$var_name" '%s' "no"; return
        ;;
      *) echo -e "  ${YELLOW}Please answer y or n.${RESET}" ;;
    esac
  done
}

print_summary() {
  echo ""
  echo -e "  ${BOLD_GREEN}──────────────────────────────────────────────────────${RESET}"
  if $DRY_RUN; then
    echo -e "  ${BOLD_WHITE}  Dry run complete — $CHANGES change(s) would be made${RESET}"
  else
    echo -e "  ${BOLD_WHITE}  ✅  Done — $CHANGES change(s)${RESET}"
  fi
  echo -e "  ${BOLD_GREEN}──────────────────────────────────────────────────────${RESET}"
  if [[ -n "${BACKUP_DIR_CREATED:-}" ]]; then
    echo ""
    echo -e "  ${DIM}📁 Replaced files were moved to: $BACKUP_DIR (see MANIFEST)${RESET}"
  fi
  if [[ -n "$WARNINGS" ]]; then
    echo ""
    echo -e "  ${BOLD_YELLOW}Warnings:${RESET}"
    printf '%s' "$WARNINGS" | while IFS= read -r line; do
      echo -e "  ${YELLOW}•${RESET} $line"
    done
  fi
}
