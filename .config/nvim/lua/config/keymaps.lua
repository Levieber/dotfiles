-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- JS formatter and linters (lua/jstools.lua)
vim.keymap.set("n", "<leader>cj", "<cmd>JsTools<cr>", { desc = "JS Tools Status" })
vim.keymap.set("n", "<leader>cJ", "<cmd>JsTools menu<cr>", { desc = "JS Tools Switch" })
