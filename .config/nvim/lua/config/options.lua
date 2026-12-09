-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- JS formatter and linters (lua/jstools.lua, tutorial in README.md). "auto" follows each project's
-- config files; uncomment a line to change the default for every project.
-- vim.g.jstools_formatter = "auto" -- "auto" | "oxfmt" | "prettier" | "none"
-- vim.g.jstools_linter = "auto" -- "auto" | "oxlint" | "eslint" | "none"
-- vim.g.jstools_fix_on_save = true -- the linters' safe fixes on save
-- vim.g.jstools_fallback = "oxfmt" -- the formatter for files outside any project
require("jstools").setup()
