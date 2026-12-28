# Plan de implementación — dotfiles multiplataforma (macOS + Windows/WSL2) con OpenCode 2

**Estado:** fases 0 a 7 implementadas. Pendiente de validar en equipos reales (Mac y PC con Windows) y en la CI de
GitHub.
**Origen:** una RFC de migración a Windows/WSL2 con OpenCode 2 entregada como insumo (no está en el repo). Este
plan la concretó y la corrigió donde la revisión encontró problemas (sección 2). Su README propuesto se integró en
el `README.md` raíz.

---

## 1. Decisiones

### Tomadas

| # | Decisión | Motivo |
|---|---|---|
| D1 | **OpenCode 2 en macOS y en WSL2**, sin fase intermedia V1 | V1 y V2 comparten `~/.config/opencode`, y los plugins V1 no se ejecutan en V2. Mantener V1 en un sistema obliga a sostener dos APIs de plugins. |
| D2 | **Docker en Windows mediante Docker Desktop** con motor WSL 2 e integración WSL activada para la distro. No se instala Docker Engine dentro de Ubuntu. | Docker Desktop expone `docker` y su socket dentro de la distro. Docker desaconseja tener los dos instalados a la vez. |
| D3 | Destinos de instalación por sistema operativo: `macos`, `linux` (Ubuntu nativo y WSL) y `windows` (solo host) | Casi todo lo que la RFC ponía en `win/` es Linux. Así Linux nativo sale gratis. |
| D4 | Fuente única en `home/` enlazada con **symlinks**, con backup previo | Con copias, `~/.config` se desvía del repo en cuanto editas algo. |
| D5 | Diferencias entre sistemas resueltas **en tiempo de ejecución** dentro de cada config, no con overlays que copie el instalador | Cada herramienta ya trae el mecanismo (fish `conf.d`, `tmux-yank`, XDG de git, `wezterm.target_triple`). |
| D6 | **Homebrew como gestor principal también en Linux/WSL**. APT solo para los prerrequisitos de Homebrew. | Un solo manifiesto por perfil (`brew bundle`, que ya es idempotente) y versiones actuales: `opencode.nvim` exige Neovim ≥ 0.12 y el `nvim` de APT en Ubuntu 24.04 es 0.9.x. |
| D7 | ~~Los artefactos SDD se versionan en el repo~~ **Sustituida:** la config SDD de OpenCode 1 se eliminó del repo y OpenCode 2 se instala sin config (fase 5) | Decisión del usuario: con OpenCode 2 limpio basta. No sincronizar con `gentle-ai`, que upstream migró a ODD/RDD. |
| D8 | `engram.ts` **no se versiona**. Lo genera `engram setup opencode`. | El plugin upstream actual soporta V1 y V2 en un solo archivo. El que está en el repo es una copia antigua solo V1. |
| D9 | `background-agents.ts` **se elimina** | En V2 los subagentes se ejecutan siempre en segundo plano y el padre recibe el informe. |

### Por defecto (se pueden cambiar antes de la fase indicada)

| # | Decisión por defecto | Alternativa | Decidir antes de |
|---|---|---|---|
| P1 | Zsh pasa a perfil opcional `zsh`, con su config corregida (cargar plugins) | Eliminarlo, conservándolo en el historial de Git | Fase 1 |
| P2 | WezTerm también en macOS, con una sola `wezterm.lua`. iTerm2 queda opcional en `macos.Brewfile`. | Mantener iTerm2 como terminal principal en macOS | Fase 4 |
| P3 | Linux nativo (Ubuntu/Debian) soportado con el mismo instalador que WSL | Solo WSL | Fase 3 |
| P4 | `gentle-ai` deja de instalarse por defecto. `gga` se mantiene en el perfil `ai`. | Instalar ambos y documentar que no se ejecute `gentle-ai sync` | Fase 5 |

---

## 2. Correcciones a la RFC

| Punto de la RFC | Corrección | Fuente |
|---|---|---|
| macOS se queda en V1 durante la primera migración | Sustituido por D1 | Petición del usuario. [migrate-v1](https://opencode.ai/docs/migrate-v1): *"V1 and V2 use the same configuration locations"*. |
| `win/overrides/opencode/opencode.jsonc` | Innecesario: V2 lee la config V1 y la config será la misma en los dos sistemas | [migrate-v1](https://opencode.ai/docs/migrate-v1) |
| La ruptura de plugins aparece solo como riesgo genérico | Es el camino crítico: el orquestador depende de `delegate`, `delegation_list` y `delegation_read`, que proporciona `background-agents.ts` | [plugins/migrate-v1](https://opencode.ai/docs/build/plugins/migrate-v1): *"V1 plugin implementations do not run in V2"* |
| "No perder prompts SDD" | Los 10 archivos `prompts/sdd/*.md` están vacíos (0 bytes). Hay que escribirlos, no preservarlos. | Inventario del repo |
| Overlays `platform.conf` / `platform.fish` / `config.platform` | Sustituidos por D5 | — |
| `pbcopy` → overlay `clip.exe` | `tmux-yank`, que ya está instalado, detecta `pbcopy` y `clip.exe`. Se borran los bindings manuales. | tmux-yank |
| `include.path` en `~/.gitconfig` | Git lee `~/.config/git/config` y `~/.config/git/ignore` sin configurar nada. `~/.gitconfig` queda local (identidad y credenciales). | `git help config` (FILES) |
| Credenciales con Git Credential Manager en WSL | `gh auth login` + `gh auth setup-git`, igual en los dos sistemas | `gh auth setup-git --help` |
| Generar `default_domain = 'WSL:<Distro>'` con plantilla | `wezterm.default_wsl_domains()` resuelve la distro en tiempo de ejecución, así que `install.ps1` solo copia el archivo | API de WezTerm |
| Conservar los atajos de `opencode.nvim` | El plugin exige Neovim 0.12+ y OpenCode v2+, y su API cambió (`operator`, `mention`). Hay que reescribir `opencode.lua`. | [opencode.nvim](https://github.com/nickjvandyke/opencode.nvim) |
| Sin mención a Docker en Windows | Capítulo de prerrequisitos de Windows con Docker Desktop (D2) | [Docker Desktop WSL 2](https://docs.docker.com/desktop/features/wsl/) |
| SOLID formal, `versions.env`, pruebas PowerShell, manifiesto de rollback | Se reduce a: librería bash pequeña, shellcheck/shfmt/PSScriptAnalyzer y un `--dry-run` en CI. El rollback es restaurar la carpeta de backup. | Proporcionalidad para un repo personal |

---

## 3. Estructura objetivo

```text
stildeeneca17-dots/
├── install.sh                       # Dispatcher: detecta macOS / Linux / WSL y llama a os/<sistema>/install.sh
├── home/                            # Espejo de $HOME. Todo lo que hay aquí se enlaza.
│   ├── .config/
│   │   ├── fish/
│   │   │   ├── config.fish          # Solo bloque interactivo mínimo
│   │   │   ├── conf.d/
│   │   │   │   ├── 00-brew.fish     # brew shellenv: /opt/homebrew, /usr/local o /home/linuxbrew
│   │   │   │   ├── 10-env.fish      # EDITOR, VISUAL, PYENV_ROOT, DENO_INSTALL
│   │   │   │   ├── 20-tools.fish    # starship, zoxide, fzf, pyenv, direnv (cada uno si existe)
│   │   │   │   └── 30-aliases.fish  # Alias solo si la herramienta existe
│   │   │   │                        # (50-macos / 50-wsl se crearán cuando tengan contenido)
│   │   │   └── functions/
│   │   ├── nvim/                    # LazyVim (sin opencode.luan ni example.lua)
│   │   ├── tmux/tmux.conf           # Ruta XDG, tmux ≥ 3.1
│   │   ├── git/
│   │   │   ├── config               # Delta, diff3, init, pull. Sin [user] ni [credential].
│   │   │   └── ignore               # Antes .gitignore_global
│   │   ├── starship.toml
│   │   └── wezterm/wezterm.lua      # Común a macOS y Windows
│   ├── .zshrc                       # Perfil zsh (P1)
│   └── .p10k.zsh
├── os/
│   ├── macos/install.sh
│   ├── linux/install.sh             # Ubuntu nativo y WSL (detecta WSL para comprobaciones extra)
│   └── windows/install.ps1          # Host: WSL, WezTerm, fuente, Docker Desktop y copia de wezterm.lua
├── packages/
│   ├── core.Brewfile                # fish, starship, tmux, neovim, git, delta, gh, rg, fd, fzf, bat, eza, zoxide, node...
│   ├── ai.Brewfile                  # engram, gentle-ai, gga (OpenCode 2 va por su instalador oficial)
│   ├── devops.Brewfile              # kubectl, helm, k9s, stern, argocd, flux, terraform, skopeo, az, lazydocker
│   ├── languages.Brewfile           # python, pyenv, pyenv-virtualenv, deno, uv, poetry, pnpm
│   ├── zsh.Brewfile
│   ├── macos.Brewfile               # Cask de la fuente Nerd (Docker Desktop y ngrok van en devops)
│   └── apt.txt                      # Prerrequisitos de Homebrew en Linux: build-essential procps curl file git
├── lib/                             # Bash compartido, sin lógica de plataforma
│   ├── log.sh                       # log_step/ok/skip/warn/err
│   ├── args.sh                      # --dry-run, --yes, --profile, --help
│   ├── link.sh                      # link_path / link_files home/ → $HOME con backup, idempotente
│   ├── backup.sh                    # Carpeta fechada + MANIFEST
│   ├── brew.sh                      # ensure_brew, bundle_profile
│   └── steps.sh                     # Pasos comunes a macOS y Linux (configs, zsh, ai, OpenCode 2, shell)
├── tests/                           # macos-sim.sh, linux-container.sh, nvim-health.lua
├── .github/workflows/ci.yml
└── docs/
    ├── PLAN.md                      # Este documento
    └── architecture.md
```

### Correspondencia con el árbol actual

| Actual | Nuevo |
|---|---|
| `install.sh` | `os/macos/install.sh` + `install.sh` (dispatcher) |
| `Brewfile` | `packages/*.Brewfile` (dividido por perfil) |
| `starship.toml` | `home/.config/starship.toml` |
| `stildeeneca17-fish/fish/` | `home/.config/fish/` |
| `stildeeneca17-nvim/nvim/` | `home/.config/nvim/` |
| `stildeeneca17-tmux/tmux.conf` | `home/.config/tmux/tmux.conf` |
| `stildeeneca17-git/.gitconfig` | `home/.config/git/config` (sin identidad ni credenciales) |
| `stildeeneca17-git/.gitignore_global` | `home/.config/git/ignore` |
| `stildeeneca17-zsh/` | `home/.zshrc`, `home/.p10k.zsh` |
| `stildeeneca17-opencode/opencode/` | Eliminado: OpenCode 2 se instala sin config (fase 5) |

### Reglas de enlazado (`lib/link.sh`)

- Se enlazan **archivos y directorios hoja**, nunca `~/.config` entero. En `opencode/` se enlazan `opencode.json`,
  `AGENTS.md`, `agents/`, `commands/` y `skills/` por separado. Así `engram setup opencode` puede escribir
  `~/.config/opencode/plugins/` sin ensuciar el repo.
- Si el destino ya es el symlink correcto, no se hace nada (idempotencia).
- Si el destino existe y no es ese symlink, se mueve a `~/.stildeeneca_backup_<fecha>/<ruta relativa>` y se anota en
  `MANIFEST`. Sin backup no se reemplaza nada.
- `--dry-run` imprime cada acción (`link`, `backup`, `skip`) sin crear directorios.
- `~/.gitconfig` nunca se toca.

---

## 4. Interfaz común de los instaladores

```text
./install.sh [--dry-run] [--yes] [--profile <lista>] [--help]

--profile   core (por defecto), ai, devops, languages, zsh. Separados por coma.
            "all" = todos. core siempre se incluye.
--dry-run   No ejecuta brew, apt, git clone ni chsh, y no crea ni mueve archivos.
--yes       Sin preguntas (CI). No implica cambiar el shell: eso requiere --set-shell.
--set-shell Cambia el shell por defecto a fish (pide sudo para /etc/shells si hace falta).
```

Invariantes en todas las plataformas:

1. Una segunda ejecución termina con `0 cambios` en el resumen final.
2. Los fallos de `core` detienen la instalación. Los fallos de un perfil opcional son advertencias listadas al final.
3. Se comprueba la versión mayor donde importa (`opencode` = 2, `nvim` ≥ 0.12, `tmux` ≥ 3.1), no solo `command -v`.
4. El resumen final lista las acciones manuales pendientes (autenticación, identidad de Git y reinicio si aplica).

`os/windows/install.ps1` sigue el mismo espíritu: `-DryRun`, `-WithDocker`, `-Help`.

---

## 5. Fases

Cada fase es una rama o un PR con commits pequeños. **macOS tiene que funcionar al final de cada fase.**

### Fase 0 — Limpieza sin cambio de comportamiento

| Tarea | Archivo |
|---|---|
| Borrar `opencode.luan` | `stildeeneca17-nvim/nvim/lua/plugins/` |
| Quitar `[user]` y corregir el comentario `email = # ...` | `stildeeneca17-git/.gitconfig` |
| Quitar los taps `homebrew/cask-fonts` y `homebrew/bundle`, que ya no existen | `Brewfile`, `install.sh` |
| Cargar `zsh-autosuggestions` y `zsh-syntax-highlighting` desde Homebrew | `.zshrc` |
| Corregir el autocmd `BufLeave` de Oil (auto-write sin confirmar y registro duplicado): eliminarlo | `oil.lua` |
| Quitar el keymap `-` duplicado | `keymaps.lua` |
| Alinear el README actual con el comportamiento real (prefijo Ctrl+b, sin las 5 preguntas, macOS 15/26) | `README.md` |
| Borrar el zip duplicado | `docs/` |

**Criterio de salida:** `./install.sh --dry-run` en macOS muestra los mismos pasos que hoy. shellcheck sin errores.

### Fase 1 — Reestructurar y enlazar

1. `git mv` de todo según la tabla de la sección 3, para conservar el historial.
2. Crear `lib/` extrayendo las funciones actuales de `install.sh` (log, ask, backup) y añadir `link.sh`.
3. `os/macos/install.sh` = el instalador actual, que ahora llama a `brew bundle --file=packages/<perfil>.Brewfile` y
   a `link_tree`. El bucle `install_brew_pkg` desaparece.
4. `install.sh` en la raíz pasa a ser un dispatcher de unas 20 líneas.
5. Migración de instalaciones previas: las configs que el instalador viejo copió se mueven al backup y se reemplazan
   por symlinks. `~/.gitconfig` no se toca. El resumen avisa de que puede contener claves duplicadas de la config XDG
   e indica cómo limpiarlo.

**Criterio de salida:** instalación real en macOS, y `fish`, `tmux`, `nvim` y `git diff` se comportan igual que antes.
Segunda ejecución con `0 cambios`.

### Fase 2 — Configs portables

| Componente | Cambio |
|---|---|
| Fish | Dividir en `conf.d/` (sección 3). `00-brew.fish` sustituye a `fish_add_path /opt/homebrew/bin` y funciona en Intel, Apple Silicon y Linuxbrew. Alias `aitext`/`aicode` (modelos `*-free` antiguos) → `ai` = `opencode`, `air` = `opencode run`. |
| Tmux | Borrar los 3 bindings con `pbcopy` (se conserva `v` para seleccionar). Añadir `set -g set-clipboard on` (OSC 52). `tmux-yank` resuelve `pbcopy`/`clip.exe`; en WSL se le pasa `@override_copy_command` con `iconv` a UTF-16LE para no romper acentos. `default-terminal` = `tmux-256color` si existe su terminfo (si no, `screen-256color`) y `terminal-features ',xterm-256color:RGB'`. |
| Git | `home/.config/git/config` sin `[user]` ni `[credential]`. Quitar `core.excludesfile` (XDG `ignore` es el valor por defecto). El instalador muestra cómo ejecutar `gh auth setup-git`. |
| Neovim | Portapapeles en WSL: `win32yank.exe` si está en PATH (Neovim lo detecta solo). Si no, `clip.exe` + PowerShell con conversión UTF-16/UTF-8, porque `clip.exe` sin convertir rompe los acentos (probado en WSL). Va en `lua/config/options.lua` con `vim.fn.has("wsl")`. |
| Engram MCP | `"command": ["engram", "mcp", "--tools=agent"]` (por nombre, sin ruta). |
| WezTerm | Nueva `wezterm.lua`: fuente, colores y, en Windows, `default_domain` = primer dominio de `wezterm.default_wsl_domains()` cuyo nombre empiece por `WSL:Ubuntu`. |

**Criterio de salida:** en macOS todo funciona sin overlays. `grep -rn '/opt/homebrew\|/Users/' home/` no devuelve nada.

### Fase 3 — Instalador Linux / WSL

`os/linux/install.sh`:

1. Detecta la distro (`/etc/os-release`, solo Ubuntu y Debian) y si es WSL (`$WSL_DISTRO_NAME` o
   `/proc/sys/fs/binfmt_misc/WSLInterop`).
2. `sudo apt-get install` de `packages/apt.txt`. Es la única llamada con sudo, aparte de `/etc/shells`.
3. Instala Homebrew en `/home/linuxbrew/.linuxbrew` si falta y ejecuta `brew bundle` de los perfiles. Los casks
   no aplican en Linux: `macos.Brewfile` no se carga.
4. Ejecuta `link_tree`, clona TPM y ejecuta `install_plugins`.
5. En WSL avisa si el repo está bajo `/mnt/c` (rendimiento), comprueba `docker version` y, si falla, remite al
   capítulo de Docker Desktop del README. **No instala Docker.**
6. ~~Comprueba que los taps `gentleman-programming/tap/*` tengan fórmula para Linux.~~ Comprobado: `engram`,
   `gentle-ai` y `gga` tienen fórmula para Linux (amd64 y arm64), así que no hace falta el fallback.

Los pasos comunes a macOS y Linux (configs, zsh, ai, shell por defecto) viven en `lib/steps.sh`. Cada
`os/<sistema>/install.sh` solo añade lo propio de su sistema.

**Criterio de salida:** contenedor `ubuntu:24.04` limpio (`core`) y una distro WSL real (`core,ai,devops`) instalan
sin errores. La segunda ejecución da `0 cambios`. `:checkhealth lazy` sin errores.

**Estado:** contenedor `ubuntu:24.04` cumplido (15 cambios, después 0; `:checkhealth lazy` y `lazyvim` sin errores
ni avisos tras desactivar LuaRocks en `lazy.lua`). La distro WSL real solo se validó con `--dry-run`, porque
instalar de verdad reemplaza las configs del usuario. Durante la prueba aparecieron tres paquetes rotos en Homebrew,
ya corregidos: `tldr` (eliminado, sustituido por `tlrc`), `azure-cli` (ahora es cask) y el cask `docker` (ahora
`docker-desktop`).

### Fase 4 — Host Windows

`os/windows/install.ps1` (Windows PowerShell 5.1, sin necesidad de PowerShell 7):

1. Comprueba la versión de Windows (build ≥ 19041) y el estado de WSL (`wsl --status`, `wsl -l -v`).
2. Si no hay WSL o distro: muestra `wsl --install -d Ubuntu` (requiere administrador y reinicio) y termina. El usuario
   vuelve a ejecutar el script después de reiniciar y crear su usuario Linux. **No se intenta automatizar ese paso.**
3. Si la distro está en WSL 1, lo informa y enlaza la guía oficial. No convierte ni borra nada.
4. `wsl --update` si la versión de WSL es menor que 2.1.5, que es el mínimo de Docker Desktop.
5. `winget install --id wez.wezterm -e` si falta.
6. Instala la Nerd Font MesloLGS para el usuario actual desde la release oficial de Nerd Fonts, con checksum.
   Instala `win32yank` (`winget install --id equalsraf.win32yank -e`) para que Neovim en WSL copie y pegue sin
   esperar a PowerShell.
7. Copia `home/.config/wezterm/wezterm.lua` a `%USERPROFILE%\.config\wezterm\wezterm.lua`, con backup si existe.
8. Con `-WithDocker`: `winget install --id Docker.DockerDesktop -e` y muestra los pasos para activar la integración
   WSL. No modifica los ajustes de Docker Desktop por script.
9. Termina mostrando el comando para continuar dentro de Ubuntu (`git clone ... && ./install.sh`).

**Criterio de salida:** en un Windows con Ubuntu en WSL 2, WezTerm abre Ubuntu directamente con iconos correctos.
`docker run --rm hello-world` funciona dentro de Ubuntu. PSScriptAnalyzer sin errores.

**Estado:** PSScriptAnalyzer 0 hallazgos (PowerShell 7.5 en contenedor); Windows PowerShell 5.1 lo analiza sin
errores; `-DryRun` en un Windows 10 22H2 real detecta Ubuntu en WSL 2, WSL 3.0.5, WezTerm y Docker Desktop
(Docker responde dentro de Ubuntu), y no modifica nada. La descarga de la fuente con verificación SHA-256 se probó
en PowerShell 5.1. Falta la instalación real y abrir WezTerm, que quedan para la prueba del usuario.

Decisiones de implementación:
- La lista de distros se lee del registro (`HKCU:\...\Lxss`), no de `wsl -l -v`, cuya salida está traducida y en
  UTF-16. `wsl --version` se lee con `WSL_UTF8=1`.
- La fuente se descarga archivo a archivo desde el tag `v3.5.1` con hashes fijados: `Meslo.zip` pesa 116 MB y el
  `tar.exe` de Windows no abre `.tar.xz`. Los hashes salen del `Meslo.tar.xz` de la release, verificado con su
  SHA-256 oficial.
- Un `~\.wezterm.lua` previo se mueve al backup, porque WezTerm prefiere `~\.config\wezterm\wezterm.lua` y lo
  ignoraría. El script es solo ASCII porque PowerShell 5.1 lee los `.ps1` sin BOM como Windows-1252.

### Fase 5 — OpenCode 2 (macOS y WSL)

**Alcance acordado (hecho):** instalar OpenCode 2 desde la página oficial, sin configuración, y quitar del repo todo
lo que era de OpenCode 1.

- `step_opencode` en `lib/steps.sh` descarga `https://opencode.ai/v2/install` a un archivo temporal y lo ejecuta.
  Instala en `~/.opencode/bin` y sustituye un V1 instalado con el mismo script.
- Si `opencode --version` ya es 2.x, no hace nada. Si hay un V1 de Homebrew o npm antes en el PATH, avisa y no
  instala, como pide la guía oficial de migración, para no dejar dos binarios.
- Con fish o zsh pasa `--no-modify-path`: sus configs son symlinks al repo y ya añaden `~/.opencode/bin` al PATH
  (`10-env.fish`, `.zshrc`). Con otros shells deja que el script oficial edite su rc.
- Avisa si `~/.config/opencode/plugins/` conserva `background-agents.ts` o un `engram.ts` solo V1, que dejaba el
  instalador anterior en las máquinas ya configuradas.
- **Config SDD de OpenCode 1 eliminada** (orquestador, 10 subagentes, skills, commands y plugins
  `engram.ts`/`background-agents.ts`). Sigue en el historial de Git, en `stildeeneca17-opencode/opencode/` del
  commit `a1216b0`, por si algún día se quiere migrar a V2. Los pasos de esa migración eran: pasar `opencode.json` al
  formato V2 (`agents`, `system`, `permissions`, `mcp.servers`), cambiar la delegación del orquestador de
  `delegate`/`delegation_*` a la herramienta nativa `subagent`, escribir los 10 prompts de `prompts/sdd/` (estaban
  vacíos) y dejar que `engram setup opencode` instale su plugin.
- **`opencode.nvim` migrado a la versión para OpenCode 2** (`nickjvandyke/opencode.nvim`, fijado en
  `lazy-lock.json`): `<leader>aa` abre el TUI en una terminal de snacks.nvim, `go{movimiento}`/`goo`/`<leader>ab`
  mencionan código en el prompt, y los cambios de cada turno van al quickfix. Desaparecen los atajos de la API V1
  (`select`, `ask`, `prompt`).

### Fase 6 — CI y documentación

- `.github/workflows/ci.yml`:
  - `lint` (ubuntu): shellcheck, `shfmt -d`, `fish --no-execute` sobre `home/.config/fish`, `stylua --check`,
    `jq empty` sobre los JSON.
  - `windows-lint` (windows): PSScriptAnalyzer sobre `install.ps1`.
  - `dry-run` (macos-latest y ubuntu-latest): `./install.sh --dry-run --yes --profile all`.
  - `idempotency` (ubuntu, contenedor `ubuntu:24.04`): instalar `core` dos veces y exigir `0 cambios` en la segunda.
- README propuesto de la RFC → `README.md`.
- `docs/architecture.md`, `docs/opencode-v2.md` y `docs/troubleshooting.md`.

**Criterio de salida:** CI en verde, y cada comando del README existe y responde a `--help`.

**Estado:**
- `.github/workflows/ci.yml` tiene los trabajos `lint`, `windows-lint`, `dry-run`, `macos-sim` (también en
  `macos-latest` con el bash 3.2 de Apple, que no se pudo probar en local) y `linux-container` (Ubuntu 24.04 y
  Debian 12). actionlint no da avisos. Las pruebas viven en `tests/` y se pueden ejecutar en local.
- El contenido del README propuesto de la RFC pasó al `README.md` raíz, junto con la lista de pasos posteriores del README
  anterior.
- Se escribió `docs/architecture.md`. No se crearon `docs/opencode-v2.md` ni `docs/troubleshooting.md`: la migración
  de OpenCode se descartó (su estado está en la fase 5) y los problemas frecuentes
  están en el README.
- La CI pasó entera en GitHub y la rama se fusionó en `main`.

### Fase 7 — Orca Desktop y taps de terceros (tras la primera prueba en Windows)

- **Taps no confiables.** La primera instalación real con `--profile all` en WSL falló en `engram`, `gentle-ai`,
  `gga`, `flux` y `terraform`: las versiones recientes de Homebrew no cargan fórmulas de taps de terceros sin
  confianza explícita. Los Brewfiles declaran ahora `tap "…", trusted: true` (comprobado en el contenedor oficial
  `homebrew/brew`: sin la opción falla igual; con ella instala). `bundle_profile` detecta el mensaje y avisa.
  La CI instala ahora `core,ai,devops,languages` en Ubuntu 24.04 y comprueba cada Brewfile, para que no vuelva a
  pasar desapercibido.
- **Orca Desktop**, opcional y solo en Windows y macOS:
  - Windows: `install.ps1 -WithOrca` (`winget install --id StablyAI.Orca -e`). Añadir la distro como host WSL es un
    paso de la interfaz de Orca sin CLI, así que el script lo muestra al final y el README lo detalla (paso 4).
  - macOS: perfil `orca` (`packages/orca.Brewfile`, cask `stablyai/orca/orca`, incluido en `--profile all`).
  - Linux nativo: el perfil `orca` no hace nada.
- El README dejó de mencionar la rama temporal de la primera migración: todos los comandos usan `main`.
- **Idempotencia con el perfil `ai`.** Al ampliar la prueba en contenedor apareció que la segunda ejecución
  reinstalaba Claude Code y Codex: sus instaladores oficiales los dejan en `~/.local/bin`, que no siempre está en el
  PATH del shell que ejecuta `./install.sh`. `step_ai` añade ahora `~/.local/bin` y `~/.opencode/bin` al PATH antes de
  comprobarlos. La simulación de macOS cubre el caso.

---

## 6. Orden y dependencias

```text
F0 ─► F1 ─► F2 ─┬─► F3 ─► F4
                └─► F5 (necesita F2; se valida en macOS y, tras F3, en WSL)
F3 + F4 + F5 ─► F6
```

El perfil `core` en WSL (F3) no espera a OpenCode (F5).

---

## 7. Riesgos

| Riesgo | Mitigación |
|---|---|
| `engram setup opencode` reescribe `opencode.json` a través del symlink | Comprobar `git status` tras el setup (fase 5.6). En el peor caso, mantener el bloque MCP de engram exactamente como lo escribe el setup. |
| Los taps `gentleman-programming` no tienen fórmula para Linux | Descartado en la fase 3: las tres fórmulas soportan Linux |
| Docker Desktop requiere licencia de pago en empresas de más de 250 empleados o más de 10 M USD de ingresos | Documentado en el README. Alternativa: Docker Engine dentro de WSL con systemd, sin Docker Desktop (fuera del alcance del instalador). |
| Docker Desktop configurado con Docker VMM en lugar del motor WSL 2 | Sin socket en la distro: `lazydocker` y Testcontainers fallan. El README indica activar *Use WSL 2 based engine*. |
| Política corporativa que bloquea WSL o la virtualización | `install.ps1` se detiene con un diagnóstico y no intenta saltarse la política |
| Algún plugin de LazyVim no es compatible con Neovim 0.12 | Comprobar `:checkhealth` en la fase 5.8. Si falla, fijar commits en `lazy-lock.json`. |
| El orquestador reescrito cambia el comportamiento SDD | Ciclo SDD de prueba como criterio de salida de la fase 5. El diff del prompt se revisa en el PR. |
| Homebrew en Linux es lento en la primera instalación | Aceptado. Las ejecuciones posteriores son no-op. |
