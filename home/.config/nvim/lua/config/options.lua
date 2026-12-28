-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- WSL clipboard. Neovim uses win32yank.exe by itself when it is on PATH (fast, UTF-8 safe).
-- Without it, fall back to clip.exe + PowerShell. clip.exe reads the Windows code page and
-- PowerShell writes it, so both sides are converted to keep accents (á, ñ) intact.
-- Pasting this way takes ~0.4 s because it starts PowerShell.
if vim.fn.has("wsl") == 1 and vim.fn.executable("win32yank.exe") == 0 then
  local copy = { "sh", "-c", "iconv -f utf-8 -t utf-16le | clip.exe" }
  local paste = {
    "powershell.exe",
    "-NoLogo",
    "-NoProfile",
    "-Command",
    '[Console]::OutputEncoding = [Text.Encoding]::UTF8; [Console]::Out.Write((Get-Clipboard -Raw) -replace "`r", "")',
  }
  vim.g.clipboard = {
    name = "WslClipboard",
    copy = { ["+"] = copy, ["*"] = copy },
    paste = { ["+"] = paste, ["*"] = paste },
    cache_enabled = 0,
  }
end
