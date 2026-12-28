_G.ava_time_status = require("ava.time_tracker").statusline
_G.norminette_status = _G.norminette_status or function()
	return ""
end

vim.opt.statusline = table.concat({
	" %f",
	"%m",
	"%=",
	"%{%v:lua.norminette_status()%}",
	"%{v:lua.ava_time_status()}",
	" %l,%c",
	" %p%% ",
})
