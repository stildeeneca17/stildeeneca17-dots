# stildeeneca17-dots

Dotfiles para un entorno de desarrollo en terminal en **macOS** y en **Windows con WSL2 + Ubuntu**. También sirven
para Ubuntu/Debian nativo.

## Qué se instala y dónde

| | macOS | Windows (host) | Ubuntu/Debian (WSL2 o nativo) |
|---|---|---|---|
| Terminal | iTerm2 (tuya) | WezTerm | — (la del host) |
| Nerd Font | MesloLGS | MesloLGS | — (la pinta la terminal del host) |
| Docker | Docker Desktop (perfil `devops`) | Docker Desktop (motor WSL 2) | CLI y socket expuestos por Docker Desktop |
| Fish, Starship, Tmux, Neovim, Git | ✔ | — | ✔ |
| OpenCode 2, Claude Code, Codex, Gemini CLI, Engram | ✔ | — | ✔ |
| [Orca Desktop](https://github.com/stablyai/orca) (opcional) | Perfil `orca` | `install.ps1 -WithOrca`; usa Ubuntu como host WSL | — (lo sirve Orca desde Windows) |
| Gestor de paquetes | Homebrew | winget | Homebrew (APT solo para sus prerrequisitos) |

En Windows **todo el entorno de trabajo vive dentro de Ubuntu**. En Windows solo se instalan la terminal, la fuente,
`win32yank` y, si los pides, Docker Desktop y Orca Desktop.

La configuración es una sola para todos los sistemas (`home/`). Las diferencias (rutas de Homebrew, portapapeles,
dominio WSL de WezTerm) se resuelven en tiempo de ejecución dentro de cada archivo.

---

## 1. Prerrequisitos

### 1.1 macOS

- Una versión de macOS soportada por Homebrew, Apple Silicon o Intel.
- Command Line Tools de Xcode (`xcode-select --install`), que incluyen Git.
- Conexión a internet y un usuario con permisos de administrador (Homebrew y `chsh` piden contraseña).

El instalador instala Homebrew si falta.

### 1.2 Windows

Estas aplicaciones se instalan **en Windows, antes de los dotfiles de Linux**. `os/windows/install.ps1` comprueba
cada una e instala las marcadas con ✱.

| Aplicación | Para qué | Cómo |
|---|---|---|
| Windows 11, o Windows 10 versión 2004 (build 19041) o superior | Requisito de WSL 2 | `winver` |
| Virtualización activada en la BIOS/UEFI | WSL 2 y Docker Desktop corren en una VM ligera | Administrador de tareas → Rendimiento → CPU → *Virtualización: habilitada* |
| **WSL 2** (versión 2.1.5 o superior) | Ejecuta Ubuntu, donde vive todo el entorno | `wsl --install -d Ubuntu` (PowerShell como administrador, reinicio). `install.ps1` ejecuta `wsl --update` si hace falta |
| **Ubuntu** en modo WSL 2 | Distro donde se instalan los dotfiles | Incluida en el paso anterior. Comprobar con `wsl -l -v` (columna VERSION = 2) |
| **WezTerm** ✱ | Terminal que abre Ubuntu directamente | `winget install --id wez.wezterm -e` |
| **MesloLGS Nerd Font** ✱ | Iconos de Starship, eza y Neovim | `install.ps1` la instala para el usuario actual (Nerd Fonts v3.5.1, SHA-256 verificado). Manual: [Nerd Fonts releases](https://github.com/ryanoasis/nerd-fonts/releases) |
| **win32yank** ✱ | Portapapeles rápido de Neovim en WSL (sin él, Neovim usa PowerShell y tarda ~0,4 s al pegar) | `winget install --id equalsraf.win32yank -e` |
| **Docker Desktop** ✱ (opcional) | Docker dentro de Ubuntu sin instalar Docker Engine en la distro | `install.ps1 -WithDocker`, o `winget install --id Docker.DockerDesktop -e` |
| **Orca Desktop** ✱ (opcional) | Trabajar con varios agentes en paralelo; con Ubuntu como host WSL, git, terminales y agentes corren dentro de Linux | `install.ps1 -WithOrca`, o `winget install --id StablyAI.Orca -e` |

#### Docker Desktop y WSL

WSL no necesita Docker. Funciona al revés: Docker Desktop usa WSL 2 como motor y, con la integración activada, pone
`docker` y `docker compose` (con su socket) a disposición de Ubuntu. Por eso los dotfiles **no instalan Docker dentro
de Ubuntu**: lo provee Docker Desktop desde Windows.

1. Instala Docker Desktop y ábrelo desde el menú Inicio.
2. **Settings → General**: activa *Use WSL 2 based engine* (suele venir activado).
3. **Settings → Resources → WSL Integration**: activa la integración para tu distro Ubuntu → *Apply & restart*.
4. Dentro de Ubuntu: `docker run --rm hello-world`.

`install.ps1` y el instalador de Linux (perfil `devops`) comprueban desde la distro que Docker responde y avisan si no.

Ten en cuenta:

- Si antes instalaste Docker Engine o `docker-ce` **dentro** de Ubuntu, desinstálalo: Docker indica que tener los dos
  produce conflictos.
- Con el motor **Docker VMM** en lugar de WSL 2 no hay socket en la distro, y `lazydocker`, Testcontainers o Dev
  Containers no pueden conectarse. Usa el motor WSL 2.
- Docker Desktop requiere licencia de pago en empresas de más de 250 empleados o más de 10 millones de USD de
  ingresos anuales. Si no puedes usarlo, la alternativa es Docker Engine dentro de WSL con systemd, que estos
  dotfiles no instalan.
- Si `docker` no aparece dentro de Ubuntu después de instalar Docker Desktop, ejecuta `wsl --shutdown` en PowerShell y
  vuelve a abrir la terminal.

#### Otras notas de Windows

- **No hace falta** instalar Git for Windows, Neovim, Node ni OpenCode en Windows. Todo eso va dentro de Ubuntu.
- Guarda los proyectos en el sistema de archivos de Linux (`~/code`), no en `/mnt/c/...`: el acceso a archivos de
  Windows desde WSL es mucho más lento. El instalador avisa si el repo está en `/mnt/c`.
- Si la política de tu empresa bloquea WSL o la virtualización, `install.ps1` se detiene con un diagnóstico. Necesitas
  que TI lo habilite.

### 1.3 Ubuntu / Debian (nativo o WSL)

- Ubuntu 22.04 o superior, o Debian 12 o superior.
- Un usuario normal con `sudo` (no root: Homebrew no se ejecuta como root). `sudo` se usa solo para los paquetes de
  `packages/apt.txt` y para registrar fish en `/etc/shells`.

---

## 2. Instalación

### macOS

En Terminal o iTerm2:

```bash
xcode-select --install                 # solo si aún no tienes las Command Line Tools (incluyen git)
git clone https://github.com/stildeeneca17/stildeeneca17-dots.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run --profile all   # vista previa, no cambia nada
./install.sh --profile all             # todo, incluido Orca Desktop (perfil orca)
exec fish
```

Para elegir perfiles, por ejemplo sin Orca ni Docker Desktop: `./install.sh --profile core,ai,languages`.

### Windows + WSL2

Se hace en cuatro pasos: los dos primeros en **PowerShell de Windows**, el tercero **dentro de Ubuntu** y el
cuarto, si instalas Orca, **en Orca**.

**Paso 1 — WSL 2 y Ubuntu (solo si no los tienes).** Comprueba con `wsl -l -v`: si aparece `Ubuntu` con VERSION `2`,
salta al paso 2. Si no, abre PowerShell **como administrador** y ejecuta:

```powershell
wsl --install -d Ubuntu
```

Reinicia Windows, abre **Ubuntu** desde el menú Inicio y crea tu usuario y contraseña de Linux (esto es interactivo y
no se automatiza).

**Paso 2 — Host Windows: WezTerm, fuente, win32yank y, opcionalmente, Docker Desktop y Orca.** En PowerShell **normal** (sin
administrador). No necesitas Git en Windows: descarga el repo como ZIP.

```powershell
Invoke-WebRequest https://github.com/stildeeneca17/stildeeneca17-dots/archive/refs/heads/main.zip -OutFile $env:TEMP\dots.zip
Expand-Archive $env:TEMP\dots.zip -DestinationPath $env:TEMP\dots -Force
cd $env:TEMP\dots\stildeeneca17-dots-main
powershell -ExecutionPolicy Bypass -File os\windows\install.ps1 -DryRun       # vista previa
powershell -ExecutionPolicy Bypass -File os\windows\install.ps1 -WithDocker -WithOrca
```

`-WithDocker` instala Docker Desktop y `-WithOrca` instala Orca Desktop; quita el que no quieras.

Si ya clonaste el repo dentro de Ubuntu, puedes ejecutar el script desde ahí sin descargar nada:

```powershell
powershell -ExecutionPolicy Bypass -File \\wsl.localhost\Ubuntu\home\<tu-usuario-linux>\dotfiles\os\windows\install.ps1 -DryRun
```

Las instalaciones con winget pueden pedir permiso de administrador (UAC). Al terminar, el script lista los pasos
manuales que quedan, como activar la integración WSL de Docker Desktop (ver 1.2). Un `~\.wezterm.lua` previo se mueve
a la carpeta de backup, porque WezTerm cargaría el del repo (`~\.config\wezterm\wezterm.lua`) y lo ignoraría sin
avisar.

**Paso 3 — Dentro de Ubuntu: fish, tmux, Neovim, OpenCode 2…** Abre **WezTerm**, que ya arranca en Ubuntu:

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/stildeeneca17/stildeeneca17-dots.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run --profile core,ai   # vista previa
./install.sh --profile core,ai             # añade devops, languages o zsh si los quieres, o usa all
exec fish
```

**Paso 4 — Orca: añadir Ubuntu como host WSL (solo con `-WithOrca`).** Así Orca ejecuta git, las terminales y los
agentes que instalaste en el paso 3 dentro de Linux, no en Windows. Es un paso de la interfaz de Orca y no se
automatiza (`install.ps1` lo recuerda al final):

1. Abre **Orca** → **Settings** → **Remote hosts**.
2. En **WSL hosts**, comprueba que **WSL distros as hosts** está activado (viene activado).
3. Pulsa **Add WSL distro**, elige tu **Ubuntu** y pulsa **Add host** (o **Start and add** si la distro está parada).
   La primera vez instala el servidor de Orca en la distro y tarda alrededor de un minuto.
4. Deja activado **Connect on launch**. Debe aparecer **Ubuntu (WSL)** como **Connected**.
5. Añade tus proyectos desde ese host (rutas de Linux, por ejemplo `~/code/...`).

Detalles: [WSL hosts en la documentación de Orca](https://github.com/stablyai/orca/blob/main/docs/site/content/docs/wsl-hosts.mdx).

### Ubuntu / Debian nativo

Igual que el paso 3 de Windows, con tu usuario normal (no root). La Nerd Font la instalas y seleccionas tú en tu
terminal.

### Opciones del instalador

| Opción | Efecto |
|---|---|
| `--profile <lista>` | Perfiles separados por coma: `core` (siempre incluido), `ai`, `devops`, `languages`, `zsh`, `orca` o `all`. Sin esta opción, solo `core` |
| `--dry-run` | Muestra cada acción sin instalar, crear ni mover nada |
| `--yes` | Sin preguntas (no cambia el shell por defecto) |
| `--set-shell` | Cambia el shell por defecto a fish sin preguntar |
| `--help` | Ayuda |

`os\windows\install.ps1` acepta `-DryRun`, `-WithDocker`, `-WithOrca` y `-Help`.

| Perfil | Contenido |
|---|---|
| `core` | fish, starship, carapace, zoxide, atuin, direnv, tmux + TPM, neovim (LazyVim) + node, gcc, tree-sitter, ripgrep, fd, fzf, lazygit, git, delta, gh, bat, eza, jq, yq y utilidades (btop, htop, fastfetch, tldr, xh, mkcert, shellcheck). En macOS, también MesloLGS Nerd Font |
| `ai` | OpenCode 2 (sin configuración), Claude Code, Codex CLI, Gemini CLI, Engram, Gentle-AI, GGA |
| `devops` | kubectl, helm, k9s, stern, argocd, flux, terraform, skopeo, azure-cli, lazydocker. En macOS, también Docker Desktop y ngrok |
| `languages` | python, pyenv, pyenv-virtualenv, deno, uv, poetry, pnpm |
| `zsh` | zsh, Oh My Zsh, Powerlevel10k, zsh-autosuggestions, zsh-syntax-highlighting |
| `orca` | Solo macOS: [Orca Desktop](https://github.com/stablyai/orca) (`brew install --cask stablyai/orca/orca`, macOS 13.4 o superior). En Linux no hace nada; en Windows usa `install.ps1 -WithOrca` |

---

## 3. Cómo se aplican los dotfiles

- Los archivos de `home/` se **enlazan con symlinks** en `$HOME`. Editar `~/.config/fish/config.fish` es editar el repo.
- Antes de reemplazar un archivo existente, se **mueve** a `~/.stildeeneca_backup_<fecha>/` y se anota en su `MANIFEST`.
- `~/.gitconfig` no se toca. La config común está en `~/.config/git/config` y `~/.config/git/ignore`, y tu identidad
  y credenciales siguen en `~/.gitconfig`.
- Los paquetes se instalan con `brew bundle --no-upgrade`: lo que ya está instalado no se actualiza.
- Los taps de terceros (`gentleman-programming/tap`, `fluxcd/tap`, `hashicorp/tap`, `stablyai/orca`) se declaran
  con `trusted: true` en su Brewfile: las versiones recientes de Homebrew no cargan fórmulas de taps no confiables.
- OpenCode 2 se instala con [el script oficial](https://opencode.ai/docs) en `~/.opencode/bin`, **sin
  configuración**: los agentes, MCP y modelos se configuran desde OpenCode (`/connect`) o con `engram setup opencode`.
- En Windows, `wezterm.lua` se **copia** (no se enlaza) a `%USERPROFILE%\.config\wezterm\`. Vuelve a ejecutar
  `install.ps1` después de cambiarlo.

Una segunda ejecución sin cambios termina con `0 change(s)`.

### Si vienes de la versión anterior (instalador que copiaba)

- `~/.config/nvim`, los archivos de fish y `~/.tmux.conf` pasan al backup y se sustituyen por symlinks (tmux lee
  ahora `~/.config/tmux/tmux.conf`).
- `~/.gitconfig` probablemente conserva los ajustes del repo anterior. Funcionan, pero taparían cambios futuros de
  `~/.config/git/config`. El instalador los lista; quítalos con `git config --global --unset <clave>`.
- Los alias `aitext` y `aicode` (fijados a modelos gratuitos antiguos) ya no existen. Usa `ai` (TUI de OpenCode) y
  `air "<prompt>"` (`opencode run`); elige modelo con `-m`, que lista `opencode models`.
- La config de Git compartida ya no fija `credential.helper`. En macOS, el git de Homebrew y el de Apple ya usan el
  llavero. Si el instalador avisa de que no hay helper: `gh auth login && gh auth setup-git`.
- Si `~/.config/opencode/plugins/` tiene los plugins de OpenCode 1 que copiaba la versión anterior, el instalador
  avisa: no cargan en OpenCode 2. Para Engram, `engram setup opencode` instala uno compatible.
- Si OpenCode 1 vino de Homebrew o npm, desinstálalo primero; el instalador no deja dos `opencode` en el PATH.
- `opencode.nvim` usa ahora la versión para OpenCode 2 (`nickjvandyke/opencode.nvim`). Los atajos `<leader>as`,
  `<leader>ai`, `<leader>aI`, `<leader>ap` y `<leader>ap*` (API de OpenCode 1) ya no existen: menciona código con
  `go{movimiento}` / `goo` / `<leader>ab` y escribe la petición en el TUI. `<leader>aa` sigue abriendo OpenCode.

---

## 4. Después de instalar

En macOS, o dentro de Ubuntu en Windows:

```bash
exec fish
git config --global user.name "Tu Nombre"
git config --global user.email "tu@email.com"
gh auth login && gh auth setup-git      # credenciales de Git, igual en macOS y WSL
```

- **Neovim:** abre `nvim` (la primera vez instala los plugins, ~2 min), luego `:checkhealth lazy` y `:Mason` para los
  LSP de tu stack (por ejemplo `pyright`, `ts_ls`, `lua_ls`, `bashls`, `dockerls`, `yamlls`, `terraformls`).
- **Tmux:** los plugins se instalan solos. Si falta alguno, `Ctrl+b` y luego `I`.
- **Fuente en iTerm2 (macOS):** `Cmd+,` → Profiles → Text → Font → `MesloLGS Nerd Font Mono`. Colores:
  Profiles → Colors → Color Preset → `Solarized Dark`. Si `eza --icons` muestra cuadrados, la fuente no está
  seleccionada.
- **OpenCode 2:**

  ```bash
  opencode --version          # debe ser 2.x
  opencode                    # /connect para autenticar proveedores
  engram setup opencode       # opcional: memoria persistente (MCP + plugin compatible con V2)
  ```

  Desde Neovim: `<leader>aa` abre o cierra el TUI de OpenCode en una terminal lateral; `go{movimiento}`, `goo` (línea)
  y `go` en modo visual mencionan esas líneas en el prompt; `<leader>ab` menciona el archivo actual. Los cambios de
  cada turno de OpenCode quedan en el quickfix (`]q` / `[q`, `:copen`). Diagnóstico: `:checkhealth opencode`.

- **Otros agentes:** `claude`, `codex` y `gemini` piden iniciar sesión la primera vez. `engram setup claude-code`,
  `engram setup codex` y `engram setup gemini-cli` los conectan con Engram.
- **DevOps:** `kubectl config get-contexts`, `az login`, `argocd login <servidor>`. `k9s`, `lazydocker` y `stern`
  usan el contexto de kubectl y el Docker activos.
- **Python:** `pyenv versions`; entornos con `pyenv virtualenv <versión> <nombre>`. `direnv allow` en carpetas con
  `.envrc`.
- **Orca Desktop:** en macOS, ábrelo desde Aplicaciones y añade tu primer repo. En Windows, añade Ubuntu como host
  WSL (paso 4 de la instalación).
- **Varios (macOS):** `mkcert -install` (CA local), `ngrok config add-authtoken <token>`.

Las credenciales nunca se guardan en el repo.

---

## 5. Actualizar

```bash
cd ~/dotfiles
git pull --ff-only
./install.sh --dry-run --profile <tus perfiles>
./install.sh --profile <tus perfiles>
```

Los cambios de configuración ya están activos por los symlinks. Solo hace falta volver a ejecutar el instalador si hay
paquetes o archivos nuevos; también borra los symlinks a archivos que se quitaron del repo.

## 6. Restaurar

Cada ejecución que reemplaza archivos deja una carpeta `~/.stildeeneca_backup_<fecha>/` con un `MANIFEST` (ruta
original → ruta en el backup). Para volver atrás, borra el symlink y mueve el archivo de la carpeta de backup a su
ruta original.

---

## 7. Estructura

```text
install.sh          Punto de entrada: detecta macOS / Linux / WSL y ejecuta os/<sistema>/install.sh
home/               Configuración (espejo de $HOME), se enlaza
os/macos/           Instalador macOS
os/linux/           Instalador Ubuntu/Debian y WSL
os/windows/         Instalador del host Windows (WSL, WezTerm, fuente, win32yank, Docker Desktop, Orca)
packages/           Un Brewfile por perfil y apt.txt
lib/                Funciones bash compartidas por los instaladores
tests/              Simulación de macOS e instalación real en contenedor
docs/               Arquitectura y plan
```

Detalles en [`docs/architecture.md`](docs/architecture.md).

## 8. Pruebas

```bash
tests/macos-sim.sh                          # instalación macOS simulada con stubs (segundos, sin red)
tests/linux-container.sh ubuntu:24.04 core  # instalación real en un contenedor limpio (Docker, ~6 min)
```

La CI (`.github/workflows/ci.yml`) ejecuta shellcheck, shfmt, stylua, la sintaxis de fish, PSScriptAnalyzer, un
`--dry-run` en macOS y Ubuntu, la simulación de macOS (también con el bash 3.2 de Apple) y la instalación real en
Ubuntu 24.04 y Debian 12.

---

## 9. Problemas frecuentes

| Síntoma | Revisar |
|---|---|
| WezTerm no abre Ubuntu | `wsl -l -v` debe listar una distro `Ubuntu*` en versión 2 |
| La distro aparece en WSL versión 1 | `wsl --set-version <distro> 2` ([guía oficial](https://learn.microsoft.com/windows/wsl/install)). No borres la distro |
| `docker: command not found` en Ubuntu | Docker Desktop abierto, *WSL Integration* activada para la distro, `wsl --shutdown` |
| `Cannot connect to the Docker daemon` en Ubuntu | Docker Desktop usa Docker VMM en lugar del motor WSL 2, o está cerrado |
| Iconos como cuadrados | Nerd Font instalada **en Windows** (o en macOS) y seleccionada en la terminal |
| Copiar en tmux o Neovim no llega a Windows | `tmux-yank` cargado (`Ctrl+b I`). En Neovim, `:checkhealth provider` debe mostrar `win32yank` o `WslClipboard` |
| Pegar en Neovim tarda casi medio segundo | Falta `win32yank.exe` y se está usando PowerShell: `winget install --id equalsraf.win32yank -e` |
| Acentos rotos al copiar desde tmux en WSL | Recarga tmux (`tmux source ~/.config/tmux/tmux.conf`): la config convierte a UTF-16 para `clip.exe` |
| `opencode --version` muestra 1.x | Hay un V1 de Homebrew o npm antes en el PATH: `type -a opencode`. Desinstálalo y vuelve a ejecutar `./install.sh` |
| OpenCode avisa de plugins que no cargan | `~/.config/opencode/plugins/` tiene plugins de OpenCode 1 (el instalador los lista). Sácalos de esa carpeta; para Engram, `engram setup opencode` |
| El instalador avisa de que un Brewfile falló en parte | Lista las entradas pendientes; vuelve a ejecutar `brew bundle --file=packages/<perfil>.Brewfile` para ver el error |
| `Refusing to load formula … from untrusted tap` | Tu copia del repo es anterior a la declaración `trusted: true`: `git pull` y vuelve a ejecutar `./install.sh`. Si persiste, `brew update`, o confía en el tap una vez: `brew trust <tap>` |
| Orca no muestra la distro o no conecta | Debe ser WSL 2 (`wsl -l -v`) y estar activado *WSL distros as hosts* en Settings → Remote hosts. Con la distro parada, pulsa **Start** o **Connect** |
| Todo va lento en WSL | El proyecto está en `/mnt/c`. Muévelo a `~/code` |

## Documentación

- [Arquitectura](docs/architecture.md) · [Plan de implementación](docs/PLAN.md)
- [WSL (Microsoft)](https://learn.microsoft.com/windows/wsl/install)
- [Docker Desktop con WSL 2](https://docs.docker.com/desktop/features/wsl/)
- [WezTerm: dominios WSL](https://wezterm.org/config/lua/config/default_domain.html)
- [OpenCode 2](https://opencode.ai/docs) · [Migración desde V1](https://opencode.ai/docs/migrate-v1)
- [Engram: plugin de OpenCode](https://github.com/Gentleman-Programming/engram/blob/main/docs/PLUGINS.md)
