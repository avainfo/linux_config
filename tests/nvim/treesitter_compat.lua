local modern = vim.fn.has("nvim-0.12") == 1
-- Run from repository root with TREESITTER_PLUGIN_DIR and MARKDOWN_PLUGIN_DIR set.
-- Install only the three parsers needed for the LSP hover regression.
local root = vim.fn.getcwd()
vim.opt.rtp:prepend(root .. "/dotfiles/nvim")
vim.opt.rtp:prepend(assert(vim.env.TREESITTER_PLUGIN_DIR, "TREESITTER_PLUGIN_DIR is required"))
vim.opt.rtp:prepend(assert(vim.env.MARKDOWN_PLUGIN_DIR, "MARKDOWN_PLUGIN_DIR is required"))
vim.cmd("runtime! plugin/nvim-treesitter.lua")
if modern then
	vim.cmd("runtime! plugin/query_predicates.lua")
end
local spec = require("plugins.treesitter")[1]
assert(spec.branch == (modern and "main" or "master"))
assert(spec.name == (modern and "nvim-treesitter-main" or "nvim-treesitter"))
for _, plugin in ipairs({ "neogen", "refactoring", "render-markdown" }) do
	local deps = require("plugins." .. plugin)[1].dependencies
	assert(vim.iter(deps):any(function(dep)
		return type(dep) == "table" and dep.name == spec.name and dep[1] == spec[1]
	end), plugin .. " should use the current Treesitter branch")
end
local selected = { "c", "markdown", "markdown_inline" }
local task
if modern then
	local ts = require("nvim-treesitter")
	local install = ts.install
	ts.install = function(langs)
		for _, lang in ipairs(selected) do
			assert(vim.tbl_contains(langs, lang))
		end
		task = install(selected)
		return task
	end
	spec.config()
	assert(task:wait(180000), "parser install failed")
else
	local configs = require("nvim-treesitter.configs")
	local setup = configs.setup
	configs.setup = function(opts)
		for _, lang in ipairs(selected) do
			assert(vim.tbl_contains(opts.ensure_installed, lang))
		end
		opts.ensure_installed = selected
		opts.sync_install = true
		setup(opts)
	end
	spec.config()
end
assert(vim.treesitter.language.get_lang("yaml.docker-compose") == "yaml")
vim.cmd("runtime! plugin/render-markdown.lua")
require("plugins.render-markdown")[1].config()
vim.cmd("syntax enable")
local _, win = vim.lsp.util.open_floating_preview({
	"### memset",
	"",
	"```c",
	"void *memset(void *s, int c, size_t n);",
	"```",
	"",
	"Fill memory.",
}, "markdown", { border = "rounded", focus_id = "test" })
local buf = vim.api.nvim_win_get_buf(win)
local parser = vim.treesitter.get_parser(buf, "markdown")
parser:parse(true)
assert(parser:children().c, "C injection missing from LSP hover")
assert(vim.treesitter.highlighter.active[buf], "Markdown highlighting not attached")
assert(vim.wait(2000, function()
	local ns = vim.api.nvim_get_namespaces()["render-markdown.nvim"]
	return ns and #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}) > 0
end), "render-markdown did not render the hover")
assert(not vim.v.errmsg:find("range.*nil value"), vim.v.errmsg)
print("PASS: Neovim " .. tostring(vim.version()) .. " " .. spec.name .. " + Markdown hover + C injection")
