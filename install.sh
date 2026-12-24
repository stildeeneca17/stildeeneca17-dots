#!/usr/bin/env bash
# Entry point: detects the operating system and runs os/<system>/install.sh with the same options.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$(uname -s)" in
  Darwin) target="macos" ;;
  Linux) target="linux" ;;
  *)
    echo "Unsupported system: $(uname -s). On Windows, run os/windows/install.ps1 and then this script inside WSL." >&2
    exit 1
    ;;
esac

installer="$REPO_DIR/os/$target/install.sh"
if [[ ! -f "$installer" ]]; then
  echo "No installer for $target yet ($installer). See docs/PLAN.md." >&2
  exit 1
fi

exec bash "$installer" "$@"
