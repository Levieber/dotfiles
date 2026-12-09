-- Switch between oxfmt/prettier and oxlint/eslint, per project or by hand. See lua/jstools.lua,
-- and README.md for the tutorial.
-- The :Js* commands are set up in lua/config/options.lua, before any file opens, and the keys in
-- lua/config/keymaps.lua.
return {
  -- Formatters: oxfmt or prettier, whichever the project uses.
  {
    "stevearc/conform.nvim",
    opts = function(_, opts)
      require("jstools").conform_opts(_, opts)
    end,
  },

  -- Linters: oxlint and eslint run as language servers, each only where the mode allows it.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        oxlint = {
          root_dir = function(bufnr, on_dir)
            require("jstools").oxlint_root(bufnr, on_dir)
          end,
          settings = {
            -- Safe fixes only, the same ones `oxlint --fix` applies, since they run on save.
            fixKind = "safe_fix",
          },
        },
        eslint = {
          root_dir = function(bufnr, on_dir)
            require("jstools").eslint_root(bufnr, on_dir)
          end,
        },
      },
      setup = {
        -- Replaces the eslint extra's fix-on-save, so :JsFixOnSave controls it.
        eslint = function()
          require("jstools").register_eslint_fix()
        end,
        oxlint = function()
          require("jstools").register_oxlint_fix()
        end,
      },
    },
  },

  -- The formatter and linters of the current buffer, in the statusline.
  {
    "nvim-lualine/lualine.nvim",
    optional = true,
    opts = function(_, opts)
      table.insert(opts.sections.lualine_x, 1, {
        function()
          return require("jstools").statusline()
        end,
        cond = function()
          return package.loaded["jstools"] ~= nil and require("jstools").statusline() ~= ""
        end,
      })
    end,
  },

  -- Both formatters, for projects without a local copy in node_modules.
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "oxfmt", "prettier" } },
  },
}
