local compat = require("config.treesitter")

local parsers = {
	"bash",
	"c",
	"cpp",
	"doxygen",
	"json",
	"javascript",
	"jsdoc",
	"lua",
	"luau",
	"markdown",
	"markdown_inline",
	"python",
	"query",
	"rust",
	"tsx",
	"typescript",
	"vim",
	"vimdoc",
	"yaml",
}

local function start_highlight(buf)
	local ft = vim.bo[buf].filetype
	if ft ~= "" then
		local lang = vim.treesitter.language.get_lang(ft)
		-- Buffers without a parser (Oil, Telescope, etc.) do not need Tree-sitter highlighting.
		pcall(vim.treesitter.start, buf, lang)
	end
end

local function setup_modern()
	local ts = require("nvim-treesitter")
	ts.setup({
		-- Avoid mixing parsers/queries from the legacy branch with the rewrite.
		install_dir = vim.fn.stdpath("data") .. "/treesitter-0.12",
	})

	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("AvaTreesitterHighlight", { clear = true }),
		callback = function(args)
			start_highlight(args.buf)
		end,
	})

	-- Install missing parsers asynchronously, then attach to already open buffers.
	ts.install(parsers):await(function(err, success)
		if err or not success then
			vim.schedule(function()
				vim.notify(
					"Tree-sitter: some parsers could not be installed. Check :TSLog and tree-sitter CLI >= 0.26.1.",
					vim.log.levels.WARN
				)
			end)
		end
		vim.schedule(function()
			for _, buf in ipairs(vim.api.nvim_list_bufs()) do
				if vim.api.nvim_buf_is_loaded(buf) then
					start_highlight(buf)
				end
			end
		end)
	end)
end

local spec = compat.dependency()
spec.branch = compat.modern and "main" or "master"
spec.lazy = false
spec.build = ":TSUpdate"
spec.config = function()
	vim.treesitter.language.register("yaml", "yaml.docker-compose")

	if compat.modern then
		setup_modern()
	else
		require("nvim-treesitter.configs").setup({
			ensure_installed = parsers,
			highlight = {
				enable = true,
				additional_vim_regex_highlighting = false,
			},
		})
	end
end

return { spec }
