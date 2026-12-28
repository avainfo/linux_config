-- The two upstream branches use incompatible Tree-sitter APIs.
-- Keep distinct Lazy checkouts so upgrading Neovim does not load the old branch.
local M = {
	modern = vim.fn.has("nvim-0.12") == 1,
}

function M.dependency()
	return {
		"nvim-treesitter/nvim-treesitter",
		name = M.modern and "nvim-treesitter-main" or "nvim-treesitter",
	}
end

return M
