# shellcheck shell=bash
# Deploy files from home/ into $HOME as symlinks. Requires DOTFILES_HOME (absolute path to home/).
#
#   link_path  <rel>  symlink one file or a whole directory
#   link_files <rel>  symlink every file under a directory, keeping real directories in $HOME
#                     (for tools that write their own files next to ours, e.g. fish_variables),
#                     and remove links to files that were deleted from the repo
#
# Anything already in the way is moved to the backup folder first. An entry that is already
# the right symlink is left alone, so a second run makes no changes.

_link_one() {
  local src="$1" dest="$2"
  # shellcheck disable=SC2088  # "~" is display text
  local label="~/${dest#"$HOME"/}"

  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then return 0; fi

  local exists=false
  if [[ -e "$dest" || -L "$dest" ]]; then exists=true; fi

  note_change
  if $DRY_RUN; then
    if $exists; then
      log_info "[dry-run] Would back up and link $label"
    else
      log_info "[dry-run] Would link $label"
    fi
    return 0
  fi

  if $exists; then backup_move "$dest"; fi
  mkdir -p "$(dirname "$dest")"
  ln -s "$src" "$dest"
  log_ok "$label"
}

_require_src() {
  [[ -e "$DOTFILES_HOME/$1" ]] || die "Missing in repo: home/$1"
}

link_path() {
  _require_src "$1"
  _link_one "$DOTFILES_HOME/$1" "$HOME/$1"
}

link_files() {
  local rel="$1" src
  _require_src "$rel"
  # If the target directory is itself a symlink (an older setup linking the whole folder),
  # move it away first so new links are not created inside someone else's tree.
  if [[ -L "$HOME/$rel" ]]; then
    note_change
    if $DRY_RUN; then
      log_info "[dry-run] Would back up symlinked folder ~/$rel"
    else
      backup_move "$HOME/$rel"
    fi
  fi
  while IFS= read -r src; do
    _link_one "$src" "$HOME/${src#"$DOTFILES_HOME"/}"
  done < <(find "$DOTFILES_HOME/$rel" -type f | LC_ALL=C sort)
  _prune_links "$rel"
}

# Remove symlinks under ~/<rel> that point into home/ at a file the repo no longer has
_prune_links() {
  local rel="$1" link
  [[ -d "$HOME/$rel" && ! -L "$HOME/$rel" ]] || return 0
  while IFS= read -r link; do
    case "$(readlink "$link")" in
      "$DOTFILES_HOME"/*) ;;
      *) continue ;;
    esac
    [[ -e "$link" ]] && continue
    note_change
    if $DRY_RUN; then
      log_info "[dry-run] Would remove stale link ~/${link#"$HOME"/}"
    else
      rm "$link"
      log_info "Removed stale link ~/${link#"$HOME"/}"
    fi
  done < <(find "$HOME/$rel" -type l | LC_ALL=C sort)
}

# retire_file <path> <reason>  → moves a file that would shadow our config into the backup
retire_file() {
  local path="$1" reason="$2"
  [[ -e "$path" || -L "$path" ]] || return 0
  note_change
  if $DRY_RUN; then
    log_info "[dry-run] Would back up ~/${path#"$HOME"/} ($reason)"
  else
    backup_move "$path"
    log_info "$reason"
  fi
}
