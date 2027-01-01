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

-- Exercise the Luau plugin's configuration with sparse completion-only
-- capabilities, as returned by cmp-nvim-lsp. No external plugins needed.
local original_make_capabilities = vim.lsp.protocol.make_client_capabilities
local original_lsp_config = vim.lsp.config
vim.lsp.protocol.make_client_capabilities = function()
	return { workspace = { configuration = true }, textDocument = { hover = { dynamicRegistration = true } } }
end
package.loaded.cmp_nvim_lsp = {
	default_capabilities = function()
		return { textDocument = { completion = { completionItem = { snippetSupport = true } } } }
	end,
}
package.loaded["luau-lsp"] = { setup = function() end }
local lsp_config
vim.lsp.config = function(name, config)
	assert(name == "luau-lsp")
	lsp_config = config
end
plugin.config()
assert(lsp_config.capabilities.workspace.configuration)
assert(lsp_config.capabilities.workspace.didChangeWatchedFiles.dynamicRegistration)
assert(lsp_config.capabilities.textDocument.hover.dynamicRegistration)
assert(lsp_config.capabilities.textDocument.completion.completionItem.snippetSupport)
assert(lsp_config.capabilities.textDocument.diagnostic == vim.NIL)
vim.lsp.config = original_lsp_config
vim.lsp.protocol.make_client_capabilities = original_make_capabilities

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
print("PASS: Roblox filetypes, Luau LSP version selection, capabilities, and formatter isolation")
