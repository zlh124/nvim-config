# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Architecture Overview

This is a Neovim configuration using **lazy.nvim** as the plugin manager. The configuration follows a modular structure:

- `init.lua` - Entry point that loads config modules in order: options → ime → lazy → session → keymaps → wrap
- `lua/config/` - Core configuration (options, keymaps, lazy setup, ime auto-switching, session persistence)
- `lua/plugins/` - Plugin specifications (each file returns a lazy.nvim plugin spec)

### Plugin Loading

Lazy.nvim automatically loads all plugin specs from `lua/plugins/*.lua`. Each plugin file returns a table with plugin configurations. The plugin manager handles installation, lazy-loading, and dependency management.

### Configuration Flow

1. `options.lua` sets up editor behavior (leader key, line numbers, tabs, treesitter folding, diagnostics, jsonc filetype detection, auto-save on focus loss)
2. `lazy.lua` bootstraps lazy.nvim and loads all plugins from `lua/plugins/`
3. `keymaps.lua` defines global keybindings (requires DAP to be loaded first)
4. `wrap.lua` is loaded via autocmd - enables line wrapping only for text-based filetypes
5. `ime.lua` auto-switches Windows IME via `im-select.exe` when entering/leaving insert mode (WSL only, skipped if executable not found)
6. `session.lua` saves/loads `mksession` per working directory (saves on VimLeavePre, restores on VimEnter)

## Key Components

### LSP Setup
- **Mason v2** (`mason.lua`) - Installs non-LSP tools (`clang-format`, `typos-lsp`) via the mason-registry API, but only when the command is missing from PATH (mason v2 removed the `ensure_installed` option from core setup)
- **mason-lspconfig** - `ensure_installed`: pyright, lua_ls, clangd, jsonls, yamlls, taplo
- **mason-nvim-dap** - `ensure_installed`: codelldb
- **LSP Config** (`lsp.lua`) - Configures and enables pyright (auto-detects venv via `before_init`), lua_ls, clangd, jsonls, yamlls, taplo, and typos_lsp with nvim-cmp capabilities
- All LSP servers are installed by Mason automatically (see README.md for the full binary dependency list)
- Uses the new `vim.lsp.config()` and `vim.lsp.enable()` API (Neovim 0.11+)

### Completion
- **nvim-cmp** (`cmp.lua`) - Completion engine with LSP, buffer, and path sources
- Integrates with nvim-autopairs for auto-closing brackets after completion

### Debugging
- **nvim-dap** (`dap.lua`) - Debug Adapter Protocol support
- **nvim-dap-ui** - Automatic UI that opens/closes with debug sessions
- **nvim-dap-python** - Uses the standalone `debugpy-adapter` binary (installed via uv, independent of any Python environment); test runner is pytest, with launch configurations for the current file / selected test / custom args
- **codelldb** - C/C++/Rust debugging (installed by mason-nvim-dap)
- Keybindings defined in `keymaps.lua`: F5 (continue), F10 (step over), F11 (step into), F12 (step out), `<leader>b` (breakpoint), `<leader>dr` (open REPL)

### Formatting
- **conform.nvim** (`format.lua`) - **Manual formatting only** (no format-on-save)
- Keybinding: `<A-S-f>` (Alt+Shift+F) - if it does not fire, the terminal may not transmit this key combination; diagnose with `:ConformInfo`
- Python: ruff → black
- Lua: stylua
- C/C++: clang-format (LLVM style, 4-space indent, column limit 120)
- JSON: jq (indent follows `shiftwidth` = 4)
- JSONC: prettier (comments/trailing commas; `--tab-width 4`; the built-in prettier formatter infers the jsonc parser from the `.jsonc` stdin filename)
- Markdown: prettier via custom `prettier_md` formatter (`--tab-width 4`)
- Shell: shfmt

### File Navigation
- **Oil.nvim** (`oil.lua`) - Buffer-based file explorer, keybinding: `<leader>e`; `<leader>y`/`<leader>Y` copy cursor path (relative/absolute) to the `+` register
- **Telescope** (`telescope.lua`) - Fuzzy finder for files/grep/buffers/help
  - `<leader>ss` - find files (uses fd if available, falls back to ripgrep)
  - `<leader>sg` - live grep (requires ripgrep)
  - `<leader>sb` - buffers
  - `<leader>sh` - help tags
- **aerial.nvim** (`outline.lua`) - Symbol outline, keybinding: `<leader>o`

### Git Integration
- **Neogit** (`git.lua`) - Magit-like Git interface, keybinding: `<leader>g`
- Depends on plenary.nvim and diffview.nvim

### Terminal
- **ToggleTerm** (`terminal.lua`) - Integrated terminal
- `<C-\>` toggles terminal (works in normal and terminal mode; `<esc>` in terminal mode)
- Floating lazygit terminal (function `_LAZYGIT_TOGGLE()` available)

### Syntax & UI
- **Treesitter** (`treesitter.lua`) - Syntax highlighting and code understanding
  - Parsers: lua, python, c, cpp, bash, json, markdown, markdown_inline, java, yaml (jsonc reuses the built-in jsonc→json language mapping, no separate parser needed)
  - `FileType` autocmd enables treesitter highlighting and nvim-treesitter indentexpr for supported filetypes
  - Folding uses `foldmethod=expr` with `v:lua.vim.treesitter.foldexpr()` (set in `options.lua`)
- **Barbecue + nvim-navic** (`header.lua`) - Breadcrumb navigation in winbar using LSP
- **rainbow-delimiters** (`rainbow.lua`) - Rainbow-colored matching delimiters
- **indent-blankline** (`indent.lua`) - Indentation guides with scope highlighting
- **render-markdown** (`markdown.lua`) - Live markdown rendering, toggle with `<leader>md`
- **tokyonight** (`colorscheme.lua`) - Color scheme with custom popup menu colors

## Important Behaviors

### Working Directory Management
On VimEnter, the config automatically sets the working directory:
- If no arguments: sets to home directory
- If directory argument: sets to that directory
- If file argument: sets to parent directory
- Handles oil.nvim URIs by stripping `oil://` prefix

### Session Persistence
`session.lua` stores one `mksession` file per working directory under `stdpath("state")/sessions`. It auto-saves on `VimLeavePre` and auto-restores on startup (VeryLazy) when the saved session for that directory exists; folding settings and signcolumn/conceallevel are re-applied after restore.

### Text Wrapping
Wrap is disabled by default (for code). Auto-enabled for markdown, text, gitcommit, and typst files with linebreak and breakindent.

### Diagnostics
Inline virtual text enabled with `●` prefix, 4-space spacing. Signs, underline, and severity sorting enabled.

### Leader Key
Space (`" "`) is the leader key.

## Common Keybindings

- `<leader>w` - Save file
- `<leader>q` - Quit
- `<leader>e` - Open Oil file explorer
- `gd` - Go to definition (LSP)
- `gD` - Go to declaration (LSP)
- `<A-S-f>` - Format buffer (manual, via conform.nvim)
- `<leader>g` - Open Neogit
- `<leader>md` - Toggle markdown rendering

## Adding New Plugins

Create a new file in `lua/plugins/` that returns a lazy.nvim plugin spec:

```lua
return {
  {
    "author/plugin-name",
    dependencies = { "other/plugin" },
    config = function()
      require("plugin-name").setup({})
    end,
  },
}
```

Lazy.nvim will automatically detect and load it on next restart.

## Language Support

Currently configured for:
- **Python** - LSP (pyright), formatting (ruff/black), debugging (dap-python + debugpy-adapter)
- **Lua** - LSP (lua_ls), formatting (stylua)
- **C/C++** - LSP (clangd), formatting (clang-format), debugging (codelldb)
- **JSON** - LSP (jsonls), formatting (jq)
- **JSONC** - LSP (jsonls), formatting (prettier); `*.jsonc` and `tsconfig.*.json` are detected as the jsonc filetype
- **YAML** - LSP (yamlls)
- **TOML** - LSP (taplo)

To add a new language:
1. Add LSP server to `mason-lspconfig` `ensure_installed` list in `mason.lua`
2. Add server name to `lsp.lua`
3. Add formatter to `format.lua` formatters_by_ft
4. Add treesitter parser to `treesitter.lua`
5. Update the binary dependency list in README.md if the formatter/tool is not Mason-managed
