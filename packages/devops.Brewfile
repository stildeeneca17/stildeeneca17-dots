# devops — Kubernetes, IaC, cloud and containers.

tap "fluxcd/tap"
tap "hashicorp/tap"

brew "kubernetes-cli"
brew "helm"
brew "k9s"
brew "stern"
brew "argocd"
brew "fluxcd/tap/flux"
brew "hashicorp/tap/terraform"
brew "skopeo"
cask "azure-cli"         # moved from formula to cask; the cask also supports Linux
brew "lazydocker"

# macOS only. Skipped when the app was installed outside Homebrew, so the profile stays idempotent.
# On Windows, Docker Desktop is installed on the host (see README).
cask "docker-desktop" if OS.mac? && !File.exist?("/Applications/Docker.app")
cask "ngrok" if OS.mac?
