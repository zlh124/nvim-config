# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Architecture Overview

This is a Neovim configuration using **lazy.nvim** as the plugin manager. The configuration follows a modular structure:

- `init.lua` - Entry point that loads config modules in order: path → options → treesitter → ime → lazy → session → keymaps → wrap
- `lua/config/` - Core configuration (path injection, options, built-in treesitter setup, keymaps, lazy setup, ime auto-switching, session persistence)

- `lua/plugins/` - Plugin specifications (each file returns a lazy.nvim plugin spec)
- `scripts/install-binaries.sh` - Installs all required binaries into a user-local tools directory
- `scripts/install-binaries-offline.sh` - Installs the same tools from the offline submodule (no network); auto-detects Linux x86_64 / arm64
- `scripts/install-parsers.sh` - Copies the prebuilt Tree-sitter parsers, queries, and revision metadata for the detected Linux architecture into `stdpath("data")/site`
- `scripts/install-binaries-offline.ps1` - Windows x86_64 equivalent of the offline installer; installs tools, parsers, licenses, and sources from the `windows-x86_64` submodule branch
- `scripts/export-offline-bundle.py` - On a networked machine, switches `vendor/offline` to the target platform branch, runs headless Neovim (`Lazy! install` / `Lazy! load all`), packages the config directory plus the lazy.nvim plugin directory (normalizing `.sh` / `.py` files to LF), and wraps the inner bundle with `import-offline-bundle.py` into an installer archive
- `scripts/import-offline-bundle.py` - On the target machine, validates the bundle platform and extracts the config and lazy.nvim plugin directories to `stdpath("config")` / `stdpath("data")/lazy`, backing up existing directories
- `vendor/offline/` - git submodule pointing to the `nvim-offline-tools` repository; its default `linux-x86_64` branch contains `linux-x86_64/` payload parts, `parsers/linux-x86_64/`, `licenses/`, `sources/`, `versions.txt`, and `THIRD_PARTY_NOTICES.md`; its `linux-arm64` and `windows-x86_64` branches contain the corresponding platform payloads

### Plugin Loading

Lazy.nvim automatically loads all plugin specs from `lua/plugins/*.lua`. Each plugin file returns a table with plugin configurations. The plugin manager handles installation, lazy-loading, and dependency management.

### Configuration Flow

1. `path.lua` prepends the installer-managed tools directory (`$NVIM_TOOLS_DIR` or `stdpath("data").."/tools"`) `bin/` to `PATH`, so Neovim and its child processes prefer those binaries over Mason/system copies; it uses `;` on Windows and normalizes Windows paths
2. `options.lua` sets up editor behavior (leader key, line numbers, tabs, treesitter folding, diagnostics, jsonc filetype detection, auto-save on focus loss)
3. `treesitter.lua` registers the `sh`/`jsonc` language aliases and enables built-in `vim.treesitter.start()` highlighting for supported filetypes (no nvim-treesitter plugin)
4. `ime.lua` auto-switches Windows IME via `im-select.exe` when entering/leaving insert mode (WSL only, skipped if executable not found)
5. `lazy.lua` bootstraps lazy.nvim and loads all plugins from `lua/plugins/`
6. `session.lua` saves/loads `mksession` per working directory (saves on VimLeavePre, restores on VimEnter)
7. `keymaps.lua` defines global keybindings (requires DAP to be loaded first)
8. `wrap.lua` is loaded via autocmd - enables line wrapping only for text-based filetypes

For x86_64 offline servers, initialize the submodule (`git submodule update --init --recursive`) on a
connected machine, copy the repository including `vendor/offline`, then run
`scripts/install-binaries-offline.sh`; it extracts the matching `tools.tar.xz.part-*` payload into
the same `stdpath("data")/tools` directory and then calls `scripts/install-parsers.sh` to copy the
pinned Tree-sitter parsers, queries, and parser-info files into `stdpath("data")/site`. For arm64,
switch the submodule to its `linux-arm64` branch before copying; the installer detects the
architecture automatically. The offline bundle does not include Node.js or Python; those runtimes
must already exist on the server.

For Windows x86_64 offline servers, switch the submodule to its `windows-x86_64` branch
(`git -C vendor/offline fetch origin windows-x86_64` / `git -C vendor/offline checkout windows-x86_64`)
and run `scripts/install-binaries-offline.ps1`; it installs tools into `stdpath("data")/tools`
and parsers into `stdpath("data")/site` using the same bundled versions.

## Key Components

### LSP Setup
- **Installer script** (`scripts/install-binaries.sh`) - Installs all 19 required tools plus optional `fd` into `stdpath("data")/tools/bin` via `uv tool`, npm, and GitHub Releases (Linux x86_64)
- **Offline installer** (`scripts/install-binaries-offline.sh`) - Detects Linux x86_64 / arm64, extracts the matching tool tree from the `vendor/offline` submodule, and calls `scripts/install-parsers.sh` for `stdpath("data")/site`; requires server-provided Node.js >= 18 and Python >= 3.10
- **Windows offline installer** (`scripts/install-binaries-offline.ps1`) - Verifies and extracts `windows-x86_64/tools.zip.part-*` and installs all parsers, licenses, and sources from the Windows branch; requires PowerShell 5.1+, Node.js >= 18, and Python >= 3.10
- **Mason v2** (`mason.lua`) - Fallback installer. Installs non-LSP tools (`clang-format`, `typos-lsp`) via the mason-registry API, but only when the command is missing from PATH (mason v2 removed the `ensure_installed` option from core setup)
- **mason-lspconfig** - Only adds servers (pyright, lua_ls, clangd, jsonls, yamlls, taplo) whose executable is missing from PATH
- **LSP Config** (`lsp.lua`) - Configures and enables pyright (auto-detects venv via `before_init`), lua_ls, clangd, jsonls, yamlls, taplo, and typos_lsp with nvim-cmp capabilities
- Prefer the installer script; if it has not been run, Mason falls back to installing missing servers. Exact tool and parser versions are in the `vendor/offline` version manifests and `THIRD_PARTY_NOTICES.md`
- Uses the new `vim.lsp.config()` and `vim.lsp.enable()` API (Neovim 0.11+)

### Completion
- **nvim-cmp** (`cmp.lua`) - Completion engine with LSP, buffer, and path sources
- Integrates with nvim-autopairs for auto-closing brackets after completion

### Debugging
- **nvim-dap** (`dap.lua`) - Debug Adapter Protocol support
- **nvim-dap-ui** - Automatic UI that opens/closes with debug sessions
- **nvim-dap-python** - Uses the standalone `debugpy-adapter` binary (installed via uv, independent of any Python environment); test runner is pytest, with launch configurations for the current file / selected test / custom args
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
- XML: xmlformatter (`--indent 4 --eof-newline`)

### File Navigation
- **Oil.nvim** (`oil.lua`) - Buffer-based file explorer; `gR` jumps to the project root; `<C-CR>` opens the current entry in a vertical split; `<S-CR>` opens it in a new tab; `<leader>y`/`<leader>Y` copy cursor path (relative/absolute) to the `+` register
- **oil-bar.nvim** (`oil-bar.lua`) - Left persistent Oil sidebar, toggled with `<leader>e`; preserves edit-window width ratios when the sidebar opens or closes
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
- On Windows, prefers PowerShell 7 (`pwsh`) and falls back to `cmd.exe`; also updates Neovim's `shell` / `shellcmdflag` / quoting options for ToggleTerm
- `<C-\>` toggles terminal (works in normal and terminal mode; `<esc>` in terminal mode)
- Floating lazygit terminal (function `_LAZYGIT_TOGGLE()` available)

### Syntax & UI
- **Treesitter** (`lua/config/treesitter.lua`) - Uses Neovim's built-in tree-sitter support (no nvim-treesitter plugin)
  - Parsers: lua, python, c, cpp, bash, json, markdown, markdown_inline, java, yaml, xml, dtd (jsonc uses the json parser via an explicit filetype alias)
  - The offline submodule pins these parser revisions (nvim-treesitter commit `4916d6592ede8c07973490d9322f187e07dfefac`) and includes the matching queries; the offline installer copies them to `stdpath("data")/site`
  - `FileType` autocmd calls `vim.treesitter.start()` for supported filetypes; `sh` maps to `bash` and `jsonc` maps to `json`
  - Indentation uses Neovim's filetype indentation; nvim-treesitter's `indentexpr` is no longer used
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
- `<leader>e` - Toggle the Oil sidebar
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
- **C/C++** - LSP (clangd), formatting (clang-format)
- **JSON** - LSP (jsonls), formatting (jq)
- **JSONC** - LSP (jsonls), formatting (prettier); `*.jsonc` and `tsconfig.*.json` are detected as the jsonc filetype
- **YAML** - LSP (yamlls)
- **TOML** - LSP (taplo)
- **XML** - Tree-sitter (xml/dtd) and formatting (xmlformatter)

To add a new language:
1. Add the server's package name → executable mapping to `lsp_commands` in `mason.lua`, and add the binary to `scripts/install-binaries.sh` if it isn't already installed there
2. Add server name to `lsp.lua`
3. Add formatter to `format.lua` formatters_by_ft
4. Add the parser to the offline parser bundle and add its filetype mapping in `lua/config/treesitter.lua`
5. Update the version manifests and third-party notices under `vendor/offline`
