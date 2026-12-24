-- Usage: HEALTH_MOD=lazy nvim --headless "+luafile tests/nvim-health.lua" "+qa!"
-- Runs :checkhealth <mod>, waits for the async report and writes it to $HEALTH_OUT (default /tmp/health.txt).
vim.cmd("checkhealth " .. os.getenv("HEALTH_MOD"))
local function health_buf()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[b].filetype == "checkhealth" and #vim.api.nvim_buf_get_lines(b, 0, -1, false) > 1 then
      return b
    end
  end
end
vim.wait(30000, function()
  return health_buf() ~= nil
end, 200)
vim.wait(1500) -- let the remaining checks finish writing
local b = health_buf()
local lines = b and vim.api.nvim_buf_get_lines(b, 0, -1, false) or { "ERROR no checkhealth report" }
vim.fn.writefile(lines, os.getenv("HEALTH_OUT") or "/tmp/health.txt")
