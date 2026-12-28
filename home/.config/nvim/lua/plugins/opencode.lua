-- opencode.nvim: connects Neovim to the OpenCode 2 TUI running in the same project.
-- Sends exact locations to the OpenCode prompt, reloads buffers OpenCode edits and lists its
-- edits per turn in quickfix (]q / [q, :copen). Requires Neovim 0.12+ and OpenCode 2.
-- https://github.com/nickjvandyke/opencode.nvim  (:checkhealth opencode)
--
--   <leader>aa      toggle the OpenCode TUI in a side terminal
--   go{motion}      mention those lines in the OpenCode prompt (visual: go)
--   goo             mention the current line
--   <leader>ab      mention the current file
return {
  "nickjvandyke/opencode.nvim",
  -- Loaded at startup: it has to be running to connect, reload buffers and fill quickfix
  lazy = false,
  config = function()
    ---@type opencode.Opts
    vim.g.opencode_opts = {}
    vim.o.autoread = true -- reload buffers edited by OpenCode (default only since Neovim 0.13)

    local opencode = require("opencode")
    vim.keymap.set("n", "goo", function()
      return opencode.operator() .. "_"
    end, { expr = true, desc = "Mention line to OpenCode" })
    vim.keymap.set({ "n", "x" }, "go", function()
      return opencode.operator()
    end, { expr = true, desc = "Mention motion to OpenCode" })
    vim.keymap.set("n", "<leader>ab", function()
      local path = vim.api.nvim_buf_get_name(0)
      if path ~= "" then
        opencode.mention(path)
      end
    end, { desc = "Mention file to OpenCode" })

    -- The TUI runs in a snacks.nvim terminal (snacks ships with LazyVim), on the left as before
    local terminal_opts = { win = { position = "left", enter = false } }
    vim.keymap.set("n", "<leader>aa", function()
      require("snacks.terminal").toggle("opencode", terminal_opts)
    end, { desc = "Toggle OpenCode" })
    -- Show the terminal when OpenCode starts working
    vim.api.nvim_create_autocmd("User", {
      pattern = "OpencodeEvent:session.execution.started",
      callback = function()
        local win = require("snacks.terminal").get("opencode", { create = false })
        if win then
          win:show()
        end
      end,
    })
  end,
}
