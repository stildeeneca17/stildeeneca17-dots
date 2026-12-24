-- stildeeneca17 — WezTerm config, shared by macOS and Windows.
-- Windows: os/windows/install.ps1 copies this file to %USERPROFILE%\.config\wezterm\wezterm.lua.
local wezterm = require("wezterm")
local config = wezterm.config_builder()

local is_windows = wezterm.target_triple:find("windows") ~= nil
local is_macos = wezterm.target_triple:find("darwin") ~= nil

-- Font: installed by packages/macos.Brewfile on macOS and by install.ps1 on Windows
config.font = wezterm.font_with_fallback({ "MesloLGS Nerd Font Mono", "MesloLGS NF" })
config.font_size = is_macos and 14 or 12
config.color_scheme = "Solarized Dark (Gogh)"

-- Tab bar always visible (as in the previous Windows ~/.wezterm.lua); tmux handles splits
config.hide_tab_bar_if_only_one_tab = false
config.window_padding = { left = 6, right = 6, top = 4, bottom = 4 }
config.scrollback_lines = 10000
config.audible_bell = "Disabled"

if is_macos then
  -- Left Option sends Alt (for tmux/Neovim); right Option still types characters like ñ or @
  config.send_composed_key_when_left_alt_is_pressed = false
  config.send_composed_key_when_right_alt_is_pressed = true
end

if is_windows then
  -- Open the Ubuntu distro directly. The name varies ("Ubuntu", "Ubuntu-24.04"...), so it is
  -- read from `wsl -l` at startup instead of being hard-coded.
  local fallback
  for _, domain in ipairs(wezterm.default_wsl_domains()) do
    -- Docker Desktop registers its own internal distros; never open those
    if not domain.name:find("^WSL:docker%-desktop") then
      fallback = fallback or domain.name
    end
    if domain.name:find("^WSL:Ubuntu") then
      config.default_domain = domain.name
      break
    end
  end
  config.default_domain = config.default_domain or fallback
end

return config
