# Neovim

[LazyVim](https://www.lazyvim.org) with TypeScript, the oxc tools (oxfmt and oxlint), Prettier, ESLint, Tailwind, Markdown, Docker, YAML, TOML and Claude Code, in Catppuccin Mocha.

This page is also a tutorial: [Formatters and linters](#formatters-and-linters) explains how the editor picks between oxfmt, Prettier, oxlint and ESLint, and how to switch.

## What's in it

| File | What it does |
| --- | --- |
| `lazyvim.json` | The LazyVim extras that are on (list below). Toggle them with `:LazyExtras` too. |
| `lua/config/options.lua` | Editor options, and the defaults for the JS tools (commented out). |
| `lua/config/keymaps.lua` | Extra keys: `<leader>cj` and `<leader>cJ`. |
| `lua/jstools.lua` | Picks the formatter and linters for each file, and switches them. |
| `lua/plugins/jstools.lua` | Plugs `jstools` into conform.nvim, the language servers and the statusline. |
| `lua/plugins/colorscheme.lua` | Catppuccin Mocha, like the terminal, bat and delta. |
| `lua/plugins/wakatime.lua` | WakaTime time tracking. |

Extras: `lang.typescript`, `lang.typescript.oxc`, `formatting.prettier`, `linting.eslint`, `lang.tailwind`, `lang.json`, `lang.markdown`, `lang.docker`, `lang.yaml`, `lang.toml`, `ai.claudecode`, `coding.yanky`, `editor.dial`, `editor.inc-rename`, `util.dot`, `util.mini-hipatterns`. Copilot is gone.

## First start

Open `nvim`. lazy.nvim installs the plugins and Mason installs the tools (oxfmt, oxlint, prettier, the eslint and Tailwind servers and the rest); `:Mason` shows how far it got. After a change to `lazyvim.json`, `:Lazy sync` installs new plugins and removes the old ones.

Projects that install oxfmt, oxlint, prettier or eslint in `node_modules` use that copy, so the editor runs the same version as the project's scripts and CI. Mason's copy is only for files outside such a project.

## Formatters and linters

Two questions for every JS, TS or web file (CSS, HTML, JSON, Markdown, YAML, Vue, Svelte, Astro, GraphQL):

- **Which formatter?** oxfmt or Prettier. They're never both on: two formatters fight over the same lines.
- **Which linters?** oxlint, ESLint, or both. They run as language servers, so problems show up as you type, and their fixes can run on save.

### Auto: the project decides

By default both are `auto`, and the project's config files decide. You don't have to do anything: open a file and the right tools start.

**Formatter.** Starting at the file's folder and going up, the first folder that has one of these decides:

| Found | Formatter |
| --- | --- |
| `.oxfmtrc.json`, `.oxfmtrc.jsonc`, `oxfmt.config.ts` (or `.js`, `.mjs`...) | oxfmt |
| `.prettierrc*`, `prettier.config.*` | Prettier |
| a `package.json` with a `prettier` key, or `oxfmt` or `prettier` in its dependencies | that one |

If no folder has one: with an ESLint config, no formatter (ESLint's fixes do the formatting, as in projects that use ESLint Stylistic); with nothing at all, oxfmt (the fallback, for scratch files and READMEs).

**Linters.** Each one starts only where it's configured:

- oxlint, where there's a `.oxlintrc.json`, `.oxlintrc.jsonc` or `oxlint.config.ts`. In a monorepo it uses the top-most one in the git repo.
- ESLint, where there's an `eslint.config.*` or `.eslintrc*`.

A project with both configs gets both linters.

**Your projects today.** levieber.com, my-scratchpad and spacenews-ia all have oxfmt and oxlint configs, so they get oxfmt and oxlint, with no setup.

### See what's running

The statusline shows the current file's formatter and linters, on the right:

```text
oxfmt · oxlint
```

It adds `no fix` when fix on save is off. For the details, press `<leader>cj` (or run `:JsTools`): the settings, the formatter and the reason it was picked (`oxfmt.config.ts in ~/software-development/my-scratchpad`), and the linters on this buffer.

### Switch by hand

Press `<leader>cJ` for the menu:

```text
Formatter: auto
Linter: auto
Fix on save: on (turn off)
Fix this file now
Show status
```

Or use the commands; each one opens a picker when you leave out the argument, and Tab completes it:

| Command | What it does |
| --- | --- |
| `:JsFormatter auto` | Follow the project (the default). |
| `:JsFormatter oxfmt` / `:JsFormatter prettier` | Use that formatter for every file, whatever the project says. |
| `:JsFormatter none` | No formatter (the linters' fixes still run on save). |
| `:JsLinter auto` | Each linter where it's configured (the default). |
| `:JsLinter oxlint` | Only oxlint. It also starts where there's no oxlint config, with its default rules: a quick way to see what oxlint thinks of a project. |
| `:JsLinter eslint` | Only ESLint (it still needs an ESLint config). |
| `:JsLinter none` | No linter. |
| `:JsFixOnSave` | Turn the linters' fixes on save on or off (`on`, `off`, `toggle`). |
| `:JsFix` | Run the linters' fixes on this file now. |
| `:JsTools` | Show the status (`:JsTools menu` opens the menu). |

A switch lasts until you quit Neovim. To change the default for every session, uncomment a line in `lua/config/options.lua`:

```lua
vim.g.jstools_formatter = "prettier" -- "auto" | "oxfmt" | "prettier" | "none"
vim.g.jstools_linter = "auto" -- "auto" | "oxlint" | "eslint" | "none"
vim.g.jstools_fix_on_save = true
vim.g.jstools_fallback = "oxfmt" -- the formatter for files outside any project
```

### What happens on save

Saving a file (or pressing `<leader>cf`) runs, in order:

1. The linters' fixes, if fix on save is on: ESLint's fix-all, and oxlint's safe fixes (the ones `oxlint --fix` applies, such as `let` to `const`; never suggestions, such as deleting a `debugger`).
2. The formatter.

`<leader>uf` turns all of it off for every buffer, and `<leader>uF` for the current buffer only, for when you need to save a file without touching it. Without saving, `<leader>ca` lists each problem's fixes and suggestions, and `]d` / `[d` move between problems.

### Try it

1. Open a file in my-scratchpad. The statusline says `oxfmt · oxlint`.
2. `<leader>cJ`, then **Formatter**, then **prettier**. The statusline says `prettier · oxlint`; saving now formats with Prettier's defaults.
3. `:JsFormatter auto` to go back. `u` undoes the formatting if you saved.
4. `:JsLinter eslint`: oxlint stops and its diagnostics go away (no ESLint config here, so no linter at all). `:JsLinter auto` brings oxlint back.

### Recipes

- **A project with Prettier and ESLint.** Nothing to do: `auto` finds `.prettierrc` and `eslint.config.js`. Install the project's packages first (`pnpm install`): the ESLint server needs the project's own `eslint` and says `Unable to find ESLint library` without it.
- **Moving a project from Prettier to oxfmt.** Run `pnpm dlx oxfmt --migrate=prettier` in it, which writes `.oxfmtrc.json` from the Prettier config, then delete the Prettier config. The editor switches as soon as you save the new file.
- **Moving from ESLint to oxlint.** Run `pnpm dlx @oxlint/migrate`, which writes `.oxlintrc.json` from `eslint.config.*`. While you compare them, both linters run; `:JsLinter oxlint` or `:JsLinter eslint` shows one at a time.
- **A file outside any project.** It gets oxfmt and no linter. `:JsLinter oxlint` lints it with oxlint's default rules.

### Troubleshooting

| Problem | Look at |
| --- | --- |
| Wrong formatter | `<leader>cj` says which file made the choice. `:ConformInfo` shows conform's view and its log. |
| Nothing formats | `:LazyFormatInfo`: is auto format on, and which formatters are active? |
| A linter doesn't start | `:checkhealth vim.lsp` lists the servers on the buffer. Is there a config file, and is the mode `auto` or that linter? |
| A tool is missing | `:Mason`, then `i` on the tool to install it. |

## Claude Code

The `ai.claudecode` extra connects Neovim to Claude Code. Claude sees the file and selection you're on, and opens its edits as diffs in Neovim.

| Key | What it does |
| --- | --- |
| `<leader>ac` | Open or close Claude Code in a split |
| `<leader>af` | Focus it |
| `<leader>ar` / `<leader>aC` | Resume a session / continue the last one |
| `<leader>ab` | Add the current file to the conversation |
| `<leader>as` | Send the selection (visual mode), or add the file under the cursor (in the file tree) |
| `<leader>aa` / `<leader>ad` | Accept / reject the diff Claude proposes |

To use a Claude Code session running in another terminal instead, press any of these keys once (the plugin starts with the first one), then run `/ide` in Claude Code and pick Neovim. To remove the extra, delete its line from `lazyvim.json` and run `:Lazy sync`.

## Everyday keys

`<leader>` is Space. Press it and wait: which-key lists everything.

| Key | What it does |
| --- | --- |
| `<leader><space>` / `<leader>/` | Find files / grep the project |
| `<leader>e` | File tree |
| `gd` / `gr` / `K` | Go to definition / references / hover docs |
| `<leader>ca` / `<leader>cr` | Code actions / rename |
| `<leader>co` / `<leader>cM` / `<leader>cu` | Organize imports / add missing imports / remove unused imports (TypeScript) |
| `<leader>xx` | All diagnostics in a list |
| `<leader>gg` | lazygit (Catppuccin, diffs through delta; `q` closes it) |
| `<leader>gb` / `<leader>gB` | Blame the line / open the file on GitHub |
| `<leader>p` | Yank history |
| `<C-a>` / `<C-x>` | Increment / decrement, also `true`/`false` and dates |
