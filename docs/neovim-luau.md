# Neovim: Roblox / Luau

Install Rojo, `luau-lsp`, StyLua, and Selene outside Neovim (for example via
Rokit). On Intel macOS, if the Selene release is ARM-only, install the native
executable using Rustup/Cargo:

```sh
cargo install --locked --version 0.33.0 --target x86_64-apple-darwin selene
```

The optional Luau plugins are enabled only when the corresponding CLI tools
are on PATH. The language-server integration uses separate compatible
checkouts for Neovim 0.11.2+ and 0.12+. Open Neovim in a Rojo project:

```sh
cd ~/dev/roblox/sandbox
nvim .
```

- Open a `.luau` file (or a `.lua` file under a Rojo project). Normal Lua
  outside those projects, and `.nvim.lua`, continue to use LuaLS.
- `:Lazy sync` installs the configured plugins; `:TSInstall luau` can
  install the parser if it is missing.
- Luau LSP downloads Roblox API types and maintains `sourcemap.json` using
  the project's `default.project.json`. Add the generated sourcemap to
  your game's Git ignore file.
- `:LspInfo`, `:checkhealth luau-lsp` and `:LuauLsp log` help debug the
  integration. The first server start may take time while types download.
- Normal LSP keys (gd, K, gr, rename, code actions) work with Luau.
- Space+f or Space+fm formats with StyLua using Luau syntax.
- Selene runs on save only in Luau projects with a `selene.toml`, from the
  configuration's directory. It does not lint unrelated Lua files.

For a Roblox game, put this in the project's `selene.toml`:

```toml
std = "roblox"
```

Rojo's live synchronization remains separate: run `rojo serve` and connect
the Studio plugin. The LSP sourcemap watcher does not require the Studio
companion plugin or replace live synchronization.
