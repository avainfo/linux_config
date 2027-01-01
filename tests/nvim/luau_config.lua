-- Run with: nvim --headless -u NONE -l tests/nvim/luau_config.lua
local root = vim.fn.getcwd()
vim.opt.rtp:prepend(root .. "/dotfiles/nvim")
require("config.autocmds")

local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp .. "/roblox/src", "p")
vim.fn.mkdir(tmp .. "/plain", "p")
vim.fn.writefile({ "{}" }, tmp .. "/roblox/default.project.json")
assert(vim.filetype.match({ filename = tmp .. "/roblox/src/main.luau" }) == "luau")
assert(vim.filetype.match({ filename = tmp .. "/roblox/src/main.lua" }) == "luau")
assert(vim.filetype.match({ filename = tmp .. "/roblox/.nvim.lua" }) == "lua")
assert(vim.filetype.match({ filename = tmp .. "/plain/init.lua" }) == "lua")
assert(vim.filetype.match({ filename = tmp .. "/roblox/.luaurc" }) == "jsonc")

local plugin = require("plugins.luau")[1]
local modern = vim.fn.has("nvim-0.12") == 1
assert(plugin.name == (modern and "luau-lsp-nvim-0.12" or "luau-lsp-nvim-0.11"))
assert(plugin.ft == "luau")
assert(require("plugins.luau")[2].ft == "luau")

local configured
package.loaded.conform = {
	setup = function(opts)
		configured = opts
	end,
}
require("plugins.format")[1].config()
assert(configured.formatters_by_ft.lua[1] == "stylua")
assert(configured.formatters_by_ft.luau[1] == "stylua_luau")
assert(configured.formatters.stylua_luau.inherit == "stylua")
assert(vim.deep_equal(configured.formatters.stylua_luau.prepend_args, { "--syntax", "luau" }))
vim.fn.delete(tmp, "rf")
print("PASS: Roblox filetypes, Luau LSP version selection, and formatter isolation")
