# shellcheck shell=bash
# Move replaced files into a timestamped backup folder, with a MANIFEST of what went where.

BACKUP_DIR="$HOME/.stildeeneca_backup_$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR_CREATED=""

# backup_move <path>  → moves <path> (file, dir or symlink) into $BACKUP_DIR
backup_move() {
  local src="$1"
  local rel="${src#"$HOME"/}"
  local dest="$BACKUP_DIR/$rel"
  if [[ -z "$BACKUP_DIR_CREATED" ]]; then
    mkdir -p "$BACKUP_DIR"
    BACKUP_DIR_CREATED=1
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$src" "$dest"
  printf '%s\t%s\n' "$src" "$dest" >>"$BACKUP_DIR/MANIFEST"
  log_info "Backed up ~/$rel"
}
