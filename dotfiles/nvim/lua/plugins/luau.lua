local modern = vim.fn.has("nvim-0.12") == 1

return {
	{
		"lopi-py/luau-lsp.nvim",
		-- The upstream rewrite requires Neovim 0.12. Keep independent
		-- checkouts just like Tree-sitter, including on shared dotfiles.
		name = modern and "luau-lsp-nvim-0.12" or "luau-lsp-nvim-0.11",
		commit = modern and "1c5b2e07bea310af23501c06c07a3f0c1d597169" or "97c4f400bbdd3b70016b06d99b585be310ae5864",
		ft = "luau",
		cond = function()
			return vim.fn.has("nvim-0.11.2") == 1
				and vim.fn.executable("luau-lsp") == 1
				and vim.fn.executable("rojo") == 1
		end,
		dependencies = { "hrsh7th/cmp-nvim-lsp" },
		config = function()
			require("luau-lsp").setup({
				platform = { type = "roblox" },
				types = { roblox_security_level = "None" },
				sourcemap = {
					enabled = true,
					autogenerate = true,
					rojo_project_file = "default.project.json",
					include_non_scripts = true,
					sourcemap_file = "sourcemap.json",
				},
				-- Use the language server's bundled flags rather than live client flags.
				fflags = { enable_by_default = true, sync = false },
				plugin = { enabled = false },
			})

			local common = require("config.lsp")
			-- Merge rather than indexing optional capabilities: some clients
			-- only provide a partial table (e.g. completion from nvim-cmp).
			local capabilities = vim.tbl_deep_extend("force", common.capabilities(), {
				workspace = { didChangeWatchedFiles = { dynamicRegistration = true } },
				-- Match luau-lsp.nvim's push-diagnostics workaround.
				textDocument = { diagnostic = vim.NIL },
			})
			vim.lsp.config("luau-lsp", {
				capabilities = capabilities,
				on_attach = function(client, bufnr)
					common.on_attach(client, bufnr)
					vim.keymap.set("n", "<leader>f", require("ava.format_42").format_current_file, {
						buffer = bufnr,
						desc = "Format Luau (StyLua)",
					})
				end,
				settings = {
					["luau-lsp"] = {
						completion = { imports = { enabled = true } },
					},
				},
			})
			-- luau-lsp.nvim enables its own server after types are ready.
		end,
	},
	{
		"mfussenegger/nvim-lint",
		ft = "luau",
		cond = function()
			return vim.fn.executable("selene") == 1
		end,
		config = function()
			local lint = require("lint")
			-- Respect the native Rust build on macOS, even if a different
			-- toolchain manager also supplies a Selene executable.
			local native = vim.fn.expand("~/.cargo/bin/selene")
			if vim.fn.has("mac") == 1 and vim.fn.executable(native) == 1 then
				lint.linters.selene.cmd = native
			end

			vim.api.nvim_create_autocmd("BufWritePost", {
				group = vim.api.nvim_create_augroup("AvaLuauLint", { clear = true }),
				callback = function(args)
					if vim.bo[args.buf].filetype ~= "luau" then
						return
					end
					-- No Selene defaults for Roblox: require a project's own config.
					local root = vim.fs.root(args.buf, "selene.toml")
					if root then
						vim.api.nvim_buf_call(args.buf, function()
							lint.try_lint("selene", { cwd = root })
						end)
					end
				end,
			})
		end,
	},
}
