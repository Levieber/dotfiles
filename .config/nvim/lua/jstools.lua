-- Picks the formatter (oxfmt or prettier) and the linters (oxlint, eslint) for JS/TS and web files,
-- and switches them while Neovim runs. The tutorial is in README.md, next to init.lua.
--
-- Defaults, which options.lua can set before plugins load:
--   vim.g.jstools_formatter   "auto" | "oxfmt" | "prettier" | "none"   (default "auto")
--   vim.g.jstools_linter      "auto" | "oxlint" | "eslint" | "none"    (default "auto")
--   vim.g.jstools_fix_on_save true | false                             (default true)
--   vim.g.jstools_fallback    "oxfmt" | "prettier" | "none"            (default "oxfmt")
--
-- "auto" follows the project: the nearest config file decides (see M.detect).

local M = {}

M.formatter_modes = { "auto", "oxfmt", "prettier", "none" }
M.linter_modes = { "auto", "oxlint", "eslint", "none" }

-- Filetypes whose formatter this module picks. oxfmt and prettier both format all of them.
M.format_filetypes = {
  "astro",
  "css",
  "graphql",
  "handlebars",
  "html",
  "javascript",
  "javascriptreact",
  "json",
  "jsonc",
  "less",
  "markdown",
  "markdown.mdx",
  "scss",
  "svelte",
  "typescript",
  "typescriptreact",
  "vue",
  "yaml",
}

local markers = {
  oxfmt = {
    ".oxfmtrc.json",
    ".oxfmtrc.jsonc",
    "oxfmt.config.ts",
    "oxfmt.config.mts",
    "oxfmt.config.cts",
    "oxfmt.config.js",
    "oxfmt.config.mjs",
    "oxfmt.config.cjs",
  },
  prettier = {
    ".prettierrc",
    ".prettierrc.json",
    ".prettierrc.json5",
    ".prettierrc.yaml",
    ".prettierrc.yml",
    ".prettierrc.toml",
    ".prettierrc.js",
    ".prettierrc.cjs",
    ".prettierrc.mjs",
    ".prettierrc.ts",
    ".prettierrc.cts",
    ".prettierrc.mts",
    "prettier.config.js",
    "prettier.config.cjs",
    "prettier.config.mjs",
    "prettier.config.ts",
    "prettier.config.cts",
    "prettier.config.mts",
  },
  oxlint = { ".oxlintrc.json", ".oxlintrc.jsonc", "oxlint.config.ts" },
  eslint = {
    "eslint.config.js",
    "eslint.config.mjs",
    "eslint.config.cjs",
    "eslint.config.ts",
    "eslint.config.mts",
    "eslint.config.cts",
    ".eslintrc",
    ".eslintrc.js",
    ".eslintrc.cjs",
    ".eslintrc.json",
    ".eslintrc.yaml",
    ".eslintrc.yml",
  },
}

local function setting(name, default)
  local value = vim.g["jstools_" .. name]
  if value == nil then
    return default
  end
  return value
end

function M.formatter_mode()
  return setting("formatter", "auto")
end

function M.linter_mode()
  return setting("linter", "auto")
end

function M.fix_on_save()
  return setting("fix_on_save", true)
end

---@param name "oxlint"|"eslint"
function M.linter_wanted(name)
  local mode = M.linter_mode()
  return mode == "auto" or mode == name
end

local function exists(dir, names)
  for _, name in ipairs(names) do
    if vim.uv.fs_stat(dir .. "/" .. name) then
      return name
    end
  end
end

local function read_json(path)
  local fd = io.open(path, "r")
  if not fd then
    return nil
  end
  local ok, data = pcall(vim.json.decode, fd:read("*a"), { luanil = { object = true } })
  fd:close()
  return ok and type(data) == "table" and data or nil
end

-- What a package.json says about formatting, if anything.
local function from_package_json(dir)
  local pkg = read_json(dir .. "/package.json")
  if not pkg then
    return nil
  end
  if pkg.prettier then
    return "prettier", "package.json has a prettier key"
  end
  for _, field in ipairs({ "devDependencies", "dependencies" }) do
    local deps = type(pkg[field]) == "table" and pkg[field] or {}
    if deps.oxfmt then
      return "oxfmt", "package.json depends on oxfmt"
    end
    if deps.prettier then
      return "prettier", "package.json depends on prettier"
    end
  end
end

local cache = {} ---@type table<string, {[1]:string, [2]:string}>

--- The formatter a directory's project uses. Walks up from `dir`; the first directory with an
--- oxfmt config, a prettier config, or a package.json that names one of them decides. A project
--- with only an eslint config gets no formatter (eslint's fixes format it); anything else gets
--- the fallback (vim.g.jstools_fallback).
---@return "oxfmt"|"prettier"|"none" tool, string reason
function M.detect(dir)
  if cache[dir] then
    return cache[dir][1], cache[dir][2]
  end
  local tool, reason, eslint
  local dirs = { dir }
  for parent in vim.fs.parents(dir) do
    dirs[#dirs + 1] = parent
  end
  for _, d in ipairs(dirs) do
    local found = exists(d, markers.oxfmt)
    if found then
      tool, reason = "oxfmt", found
    else
      found = exists(d, markers.prettier)
      if found then
        tool, reason = "prettier", found
      else
        tool, reason = from_package_json(d)
      end
    end
    if tool then
      reason = reason .. " in " .. vim.fn.fnamemodify(d, ":~")
      break
    end
    eslint = eslint or exists(d, markers.eslint)
  end
  if not tool then
    if eslint then
      tool, reason = "none", "only an eslint config (" .. eslint .. "): eslint's fixes format"
    else
      tool, reason = setting("fallback", "oxfmt"), "no config found: the fallback"
    end
  end
  cache[dir] = { tool, reason }
  return tool, reason
end

function M.clear_cache()
  cache = {}
end

--- The formatter for a buffer, and why.
---@return "oxfmt"|"prettier"|"none" tool, string reason
function M.formatter_for(buf)
  local mode = M.formatter_mode()
  if mode ~= "auto" then
    return mode, "set with :JsFormatter"
  end
  local name = vim.api.nvim_buf_get_name(buf)
  local dir = name ~= "" and vim.fs.dirname(name) or vim.uv.cwd()
  return M.detect(dir)
end

local function managed(buf)
  return vim.tbl_contains(M.format_filetypes, vim.bo[buf].filetype)
end

---------------------------------------------------------------------------------------------------
-- conform.nvim

--- Replaces prettier/oxfmt in each filetype's formatter list with the one formatter_for picks,
--- and keeps the rest (markdownlint-cli2 and markdown-toc for markdown, say).
function M.conform_opts(_, opts)
  opts.formatters_by_ft = opts.formatters_by_ft or {}
  for _, ft in ipairs(M.format_filetypes) do
    local current = opts.formatters_by_ft[ft]
    local rest = vim.tbl_filter(function(f)
      return f ~= "prettier" and f ~= "oxfmt"
    end, type(current) == "table" and current or {})
    opts.formatters_by_ft[ft] = function(buf)
      local tool = M.formatter_for(buf)
      local list = tool == "none" and {} or { tool }
      return vim.list_extend(list, rest)
    end
  end
end

---------------------------------------------------------------------------------------------------
-- LazyVim formatters

local function gated(formatter)
  local sources = formatter.sources
  formatter.sources = function(buf)
    return M.fix_on_save() and sources(buf) or {}
  end
  return formatter
end

--- eslint's fix-all on save, which :JsFixOnSave turns on and off.
function M.register_eslint_fix()
  LazyVim.format.register(gated(LazyVim.lsp.formatter({
    name = "eslint: fix all",
    primary = false,
    priority = 200,
    filter = "eslint",
  })))
end

--- Applies oxlint's fixes to a buffer and waits for them, so a save writes the fixed text.
function M.oxlint_fix(buf)
  local client = vim.lsp.get_clients({ bufnr = buf, name = "oxlint" })[1]
  if not client then
    return
  end
  local params = {
    textDocument = vim.lsp.util.make_text_document_params(buf),
    range = {
      start = { line = 0, character = 0 },
      ["end"] = { line = vim.api.nvim_buf_line_count(buf), character = 0 },
    },
    context = { only = { "source.fixAll.oxc" }, diagnostics = {} },
  }
  local res = client:request_sync("textDocument/codeAction", params, 3000, buf)
  for _, action in ipairs(res and res.result or {}) do
    if action.edit then
      vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
    end
  end
end

--- oxlint's fix-all on save, which :JsFixOnSave turns on and off.
function M.register_oxlint_fix()
  LazyVim.format.register(gated({
    name = "oxlint: fix all",
    primary = false,
    priority = 200,
    format = M.oxlint_fix,
    sources = function(buf)
      return #vim.lsp.get_clients({ bufnr = buf, name = "oxlint" }) > 0 and { "oxlint" } or {}
    end,
  }))
end

--- With the formatter "none", keeps LazyVim's catch-all LSP formatter (vtsls, jsonls...) off the
--- filetypes above, so nothing formats them but the linters' fixes.
function M.patch_lsp_formatter()
  for _, formatter in ipairs(LazyVim.format.formatters) do
    if formatter.name == "LSP" and not formatter.jstools then
      local sources = formatter.sources
      formatter.jstools = true
      formatter.sources = function(buf)
        if managed(buf) and M.formatter_for(buf) == "none" then
          return {}
        end
        return sources(buf)
      end
    end
  end
end

---------------------------------------------------------------------------------------------------
-- Language servers

--- oxlint's root: the top-most oxlint config in the git repo (monorepos), or the nearest one.
--- Without a config it starts only when the linter is forced to oxlint, at the nearest
--- package.json or git root (or the file's folder), with oxlint's default rules.
function M.oxlint_root(bufnr, on_dir)
  if not M.linter_wanted("oxlint") then
    return
  end
  local git = vim.fs.root(bufnr, ".git")
  local root = git and vim.fs.root(git, markers.oxlint) or vim.fs.root(bufnr, markers.oxlint)
  if not root and M.linter_mode() == "oxlint" then
    root = vim.fs.root(bufnr, { "package.json", ".git" }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr))
  end
  if root then
    on_dir(root)
  end
end

local eslint_root
--- eslint's own root rule from nvim-lspconfig (it needs an eslint config), when eslint is wanted.
function M.eslint_root(bufnr, on_dir)
  if not M.linter_wanted("eslint") then
    return
  end
  if eslint_root == nil then
    local file = vim.api.nvim_get_runtime_file("lsp/eslint.lua", false)[1]
    local ok, config = pcall(dofile, file)
    eslint_root = ok and config.root_dir or false
  end
  if eslint_root then
    eslint_root(bufnr, on_dir)
  else
    local root = vim.fs.root(bufnr, markers.eslint)
    if root then
      on_dir(root)
    end
  end
end

local function clients(name)
  return vim.lsp.get_clients({ name = name, _uninitialized = true })
end

--- Restarts the linters' servers, so the root rules above see the new mode.
function M.restart_linters()
  local names = { "eslint", "oxlint" }
  for _, name in ipairs(names) do
    for _, client in ipairs(clients(name)) do
      client:stop()
    end
  end
  local tries = 0
  local function start()
    tries = tries + 1
    for _, name in ipairs(names) do
      if #clients(name) > 0 and tries < 60 then
        return vim.defer_fn(start, 50)
      end
    end
    for _, name in ipairs(names) do
      if M.linter_wanted(name) and vim.lsp.is_enabled(name) then
        vim.lsp.enable(name) -- already enabled: this starts it in the open buffers again
      else
        -- one that was starting while the others stopped
        for _, client in ipairs(clients(name)) do
          client:stop()
        end
      end
    end
  end
  start()
end

---------------------------------------------------------------------------------------------------
-- Switching

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "JS tools" })
end

function M.set_formatter(mode)
  if not vim.tbl_contains(M.formatter_modes, mode) then
    return notify("Unknown formatter: " .. tostring(mode), vim.log.levels.ERROR)
  end
  vim.g.jstools_formatter = mode
  M.clear_cache()
  local tool = M.formatter_for(vim.api.nvim_get_current_buf())
  notify(("Formatter: **%s**%s"):format(mode, mode == "auto" and (" (here: " .. tool .. ")") or ""))
end

function M.set_linter(mode)
  if not vim.tbl_contains(M.linter_modes, mode) then
    return notify("Unknown linter: " .. tostring(mode), vim.log.levels.ERROR)
  end
  vim.g.jstools_linter = mode
  M.restart_linters()
  notify(("Linter: **%s**"):format(mode))
end

function M.set_fix_on_save(on)
  vim.g.jstools_fix_on_save = on
  notify(("Fix on save: **%s**"):format(on and "on" or "off"))
end

--- Runs the linters' fixes on the current buffer now, whatever fix-on-save says.
function M.fix_now()
  local buf = vim.api.nvim_get_current_buf()
  local done = {}
  if #vim.lsp.get_clients({ bufnr = buf, name = "eslint" }) > 0 then
    vim.cmd("LspEslintFixAll")
    done[#done + 1] = "eslint"
  end
  if #vim.lsp.get_clients({ bufnr = buf, name = "oxlint" }) > 0 then
    M.oxlint_fix(buf)
    done[#done + 1] = "oxlint"
  end
  notify(#done > 0 and ("Fixed with " .. table.concat(done, " and ")) or "No linter on this buffer")
end

local function attached_linters(buf)
  local names = {}
  for _, name in ipairs({ "oxlint", "eslint" }) do
    if #vim.lsp.get_clients({ bufnr = buf, name = name }) > 0 then
      names[#names + 1] = name
    end
  end
  return names
end

function M.status()
  local buf = vim.api.nvim_get_current_buf()
  local tool, reason = M.formatter_for(buf)
  local linters = attached_linters(buf)
  local lines = {
    "# Settings",
    ("- formatter: **%s**"):format(M.formatter_mode()),
    ("- linter: **%s**"):format(M.linter_mode()),
    ("- fix on save: **%s**"):format(M.fix_on_save() and "on" or "off"),
    "",
    "# This buffer",
    managed(buf) and ("- formats with **%s**: %s"):format(tool, reason)
      or ("- formatting: not a JS/web file (`%s`)"):format(vim.bo[buf].filetype),
    ("- linting with: **%s**"):format(#linters > 0 and table.concat(linters, ", ") or "nothing"),
  }
  notify(table.concat(lines, "\n"))
end

--- Short text for the statusline: "oxfmt · oxlint".
function M.statusline()
  local buf = vim.api.nvim_get_current_buf()
  if not managed(buf) then
    return ""
  end
  local parts = { (M.formatter_for(buf)) }
  vim.list_extend(parts, attached_linters(buf))
  if not M.fix_on_save() then
    parts[#parts + 1] = "no fix"
  end
  return table.concat(parts, " · ")
end

local function choose(prompt, modes, current, apply)
  vim.ui.select(modes, {
    prompt = prompt,
    format_item = function(mode)
      return (mode == current and "● " or "  ") .. mode
    end,
  }, function(mode)
    if mode then
      apply(mode)
    end
  end)
end

function M.pick_formatter()
  choose("Formatter", M.formatter_modes, M.formatter_mode(), M.set_formatter)
end

function M.pick_linter()
  choose("Linter", M.linter_modes, M.linter_mode(), M.set_linter)
end

--- One menu for everything above.
function M.menu()
  local items = {
    { "Formatter: " .. M.formatter_mode(), M.pick_formatter },
    { "Linter: " .. M.linter_mode(), M.pick_linter },
    {
      "Fix on save: " .. (M.fix_on_save() and "on (turn off)" or "off (turn on)"),
      function()
        M.set_fix_on_save(not M.fix_on_save())
      end,
    },
    { "Fix this file now", M.fix_now },
    { "Show status", M.status },
  }
  vim.ui.select(items, {
    prompt = "JS tools",
    format_item = function(item)
      return item[1]
    end,
  }, function(item)
    if item then
      item[2]()
    end
  end)
end

---------------------------------------------------------------------------------------------------

function M.setup()
  local function command(name, modes, set, pick, desc)
    vim.api.nvim_create_user_command(name, function(args)
      if args.args == "" then
        pick()
      else
        set(args.args)
      end
    end, {
      nargs = "?",
      desc = desc,
      complete = function()
        return modes
      end,
    })
  end
  command("JsFormatter", M.formatter_modes, M.set_formatter, M.pick_formatter, "Pick the JS formatter")
  command("JsLinter", M.linter_modes, M.set_linter, M.pick_linter, "Pick the JS linters")

  vim.api.nvim_create_user_command("JsFixOnSave", function(args)
    local arg = args.args
    if arg == "" or arg == "toggle" then
      M.set_fix_on_save(not M.fix_on_save())
    else
      M.set_fix_on_save(arg == "on")
    end
  end, {
    nargs = "?",
    desc = "Turn the linters' fixes on save on or off",
    complete = function()
      return { "on", "off", "toggle" }
    end,
  })
  vim.api.nvim_create_user_command("JsFix", M.fix_now, { desc = "Run the linters' fixes now" })
  vim.api.nvim_create_user_command("JsTools", function(args)
    if args.args == "menu" then
      M.menu()
    else
      M.status()
    end
  end, {
    nargs = "?",
    desc = "Show which formatter and linters this buffer uses",
    complete = function()
      return { "menu" }
    end,
  })

  local group = vim.api.nvim_create_augroup("jstools", { clear = true })
  -- A new or edited config file can change which formatter a project uses.
  local config_files = vim.list_extend({ "package.json" }, vim.deepcopy(markers.oxfmt))
  vim.list_extend(config_files, markers.prettier)
  vim.list_extend(config_files, markers.eslint)
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    pattern = config_files,
    callback = M.clear_cache,
  })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = M.patch_lsp_formatter,
  })
end

return M
