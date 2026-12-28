# Arquitectura

Cómo está organizado el repositorio y por qué. El uso está en el [README](../README.md); el historial de decisiones,
en [PLAN.md](PLAN.md).

## Flujo de instalación

```text
./install.sh  ──(uname)──►  os/macos/install.sh   ┐
                            os/linux/install.sh   ┴─►  lib/steps.sh  ──►  lib/link.sh, lib/brew.sh, lib/backup.sh
os/windows/install.ps1      (host Windows; independiente, PowerShell)
```

- `install.sh` solo detecta el sistema y hace `exec bash os/<sistema>/install.sh "$@"`.
- Cada `os/<sistema>/install.sh` hace lo propio de su sistema: comprobaciones, `apt` en Linux, Homebrew y los
  Brewfiles adicionales (`macos.Brewfile` en macOS), comprobaciones de WSL y cómo leer el shell de login (`dscl` o
  `getent`). Lo demás lo delega en `lib/steps.sh`.
- `lib/steps.sh` contiene los pasos comunes: enlazar las configs, TPM, zsh, herramientas de IA, OpenCode 2 y el shell
  por defecto.

| Archivo | Responsabilidad |
|---|---|
| `lib/log.sh` | Salida, preguntas `ask_yn`, contador de cambios (`note_change`) y avisos para el resumen final |
| `lib/args.sh` | `--profile`, `--dry-run`, `--yes`, `--set-shell`, `--help`; `has_profile` |
| `lib/backup.sh` | `backup_move`: mueve a `~/.stildeeneca_backup_<fecha>/` y anota en `MANIFEST` |
| `lib/link.sh` | `link_path`, `link_files`, `retire_file` y limpieza de symlinks obsoletos |
| `lib/brew.sh` | Instalar Homebrew y `bundle_profile` (`brew bundle check` / `install --no-upgrade`) |
| `lib/steps.sh` | Pasos comunes a macOS y Linux |

Todo el bash es compatible con bash 3.2 (el `/bin/bash` de macOS): sin arrays asociativos, `mapfile` ni `${x,,}`.
`install.ps1` es solo ASCII porque Windows PowerShell 5.1 lee los `.ps1` sin BOM como Windows-1252.

## Invariantes

1. **`--dry-run` no cambia nada:** no ejecuta brew, apt, git clone, curl ni chsh, y no crea, mueve ni enlaza archivos.
   `tests/macos-sim.sh` compara una instantánea de `$HOME` antes y después.
2. **Idempotencia:** cada acción comprueba el estado antes de actuar y llama a `note_change` solo si va a cambiar algo.
   Una segunda ejecución termina con `0 change(s)`; lo comprueban `tests/macos-sim.sh` y `tests/linux-container.sh`.
3. **Nada se sobrescribe sin backup:** lo que ocupa un destino se mueve al backup antes de enlazar.
4. **Fallos:** si `brew bundle` falla, el instalador solo se detiene cuando falta una herramienta esencial de `core`
   (fish, nvim, tmux, git); si no, sigue y lista las entradas pendientes en los avisos.

## Enlazado

`home/` es un espejo de `$HOME`. Hay dos modos, elegidos según cómo escribe cada herramienta en su carpeta:

| Modo | Se usa para | Por qué |
|---|---|---|
| `link_path` (un symlink para todo el directorio o archivo) | `~/.config/nvim`, `starship.toml`, `tmux.conf`, `.zshrc` | La herramienta no escribe archivos propios ahí, salvo `lazy-lock.json`, que sí se versiona |
| `link_files` (un symlink por archivo, directorios reales) | `~/.config/fish`, `~/.config/git` | fish escribe `fish_variables` y los gestores de plugins añaden archivos; no deben acabar en el repo |

`link_files` también borra los symlinks que apuntan a archivos que ya no existen en `home/`.

## Diferencias entre sistemas

Se resuelven dentro de cada config, en tiempo de ejecución, en lugar de copiar variantes por sistema:

| Diferencia | Dónde |
|---|---|
| Prefijo de Homebrew (`/opt/homebrew`, `/usr/local`, `/home/linuxbrew/.linuxbrew`) | `home/.config/fish/conf.d/00-brew.fish`, `home/.zshrc` |
| Portapapeles de tmux | `tmux-yank` (`pbcopy` / `clip.exe`) y, en WSL, `@override_copy_command` con `iconv` a UTF-16LE |
| Portapapeles de Neovim en WSL | `lua/config/options.lua`: `win32yank.exe` si existe; si no, `clip.exe` + PowerShell con conversión de codificación |
| `default-terminal` de tmux | `tmux-256color` si existe su terminfo; si no, `screen-256color` |
| Credenciales de Git | Fuera del repo: el keychain del git de macOS, o `gh auth setup-git` en `~/.gitconfig` |
| Dominio WSL y tamaño de fuente de WezTerm | `wezterm.target_triple` y `wezterm.default_wsl_domains()` |
| Rutas de Docker y paquetes solo de macOS | `if OS.mac?` en los Brewfiles |

## Paquetes

Un Brewfile por perfil en `packages/`. Homebrew también se usa en Linux para tener las mismas versiones que en macOS
(el `nvim` de APT en Ubuntu 24.04 es 0.9.x y LazyVim necesita uno reciente). APT solo instala los prerrequisitos de
Homebrew (`packages/apt.txt`).

Los taps de terceros (`gentleman-programming/tap`, `fluxcd/tap`, `hashicorp/tap`, `stablyai/orca`) llevan
`trusted: true` en su Brewfile. Las versiones recientes de Homebrew se niegan a cargar fórmulas de taps no confiables
(*Refusing to load formula … from untrusted tap*); declararlo en el Brewfile deja la confianza versionada junto al
paquete. Si un Homebrew antiguo aún lo rechaza, `bundle_profile` lo detecta en la salida y avisa con el comando.

Orca Desktop (perfil `orca`) solo se instala en macOS, como cask del tap oficial `stablyai/orca`. En Linux el perfil
no hace nada: en WSL, Orca corre en Windows y usa la distro como host.

Lo que no está en Homebrew se instala con su script oficial, descargado a un archivo temporal antes de ejecutarlo:
OpenCode 2, Claude Code, Codex, Oh My Zsh. Gemini CLI va por npm (la fórmula de Homebrew está deshabilitada).

## OpenCode

OpenCode 2 se instala sin configuración. En macOS y Linux, el script oficial va con `--no-modify-path` cuando el shell
es fish o zsh, porque sus configs son symlinks al repo y ya añaden `~/.opencode/bin` al PATH.

En Neovim, `lua/plugins/opencode.lua` usa `nickjvandyke/opencode.nvim` (requiere OpenCode 2 y Neovim 0.12+). Se carga
al arrancar porque tiene que estar activo para conectarse al TUI, recargar los buffers que edita OpenCode y llenar el
quickfix con sus cambios. El TUI se abre en una terminal de snacks.nvim (`<leader>aa`).

## Windows

`os/windows/install.ps1` es independiente del resto: comprueba la versión de Windows, la virtualización y WSL (lee
las distros del registro `HKCU:\...\Lxss`, porque la salida de `wsl -l -v` está traducida y en UTF-16), e instala con
winget WezTerm, win32yank y, con `-WithDocker` / `-WithOrca`, Docker Desktop y Orca Desktop (`StablyAI.Orca`). Añadir
la distro como host WSL de Orca es un paso de su interfaz (Settings → Remote hosts → Add WSL distro) sin CLI, así que
el script lo muestra en los pasos siguientes. La fuente se descarga archivo a archivo desde el tag
`v3.5.1` de Nerd Fonts con hashes fijados. No necesita ejecutarse como administrador.
