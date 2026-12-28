# orca — Orca Desktop (https://github.com/stablyai/orca), macOS only.
# On Windows it is installed on the host with: os\windows\install.ps1 -WithOrca
# Always use the full cask name: plain "orca" is an unrelated Plotly cask.

if OS.mac?
  tap "stablyai/orca", trusted: true
  # Skipped when Orca was installed outside Homebrew, so the profile stays idempotent
  cask "stablyai/orca/orca" unless File.exist?("/Applications/Orca.app")
end
