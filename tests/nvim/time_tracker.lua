vim.opt.runtimepath:prepend(vim.fn.getcwd() .. "/dotfiles/nvim")
local tracker = require("ava.time_tracker")
local function eq(actual, expected)
	assert(actual == expected, string.format("Expected %s, got %s", tostring(expected), tostring(actual)))
end

local ranges = {}
local clock = tracker.new_clock(function(project, start_at, stop)
	ranges[project] = ranges[project] or {}
	table.insert(ranges[project], { start_at, stop })
end)
clock:switch("one", 0, 0)
clock:input(0, 0)
for t = 15, 150, 15 do
	clock:tick(t, t)
end
eq(tracker.duration(ranges.one), 120)
clock:input(150, 150)
clock:tick(165, 165)
eq(tracker.duration(ranges.one), 135)
-- A 1-hour suspend advances wall time but not the monotonic clock.
clock:tick(3765, 165)
clock:input(3765, 165)
clock:tick(3780, 180)
eq(tracker.duration(ranges.one), 150)
clock:switch("two", 3785, 185)
clock:input(3785, 185)
clock:tick(3800, 200)
eq(tracker.duration(ranges.one), 155)
eq(tracker.duration(ranges.two), 15)
clock:switch(nil, 3805, 205)
clock:tick(3820, 220)
eq(tracker.duration(ranges.two), 20)
-- A delayed heartbeat where both clocks advance must also be discarded.
clock:switch("two", 3820, 220)
clock:input(3820, 220)
clock:tick(4000, 400)
eq(tracker.duration(ranges.two), 20)
-- Concurrent instances and overlapping projects cannot inflate global totals.
local stats, today, total = tracker.summarize({
	a = { { 10, 30 }, { 20, 40 }, { 80, 100 } },
	b = { { 35, 50 } },
}, 25)
eq(stats.a.total, 50)
eq(stats.a.today, 35)
eq(stats.b.today, 15)
eq(today, 45)
eq(total, 60)

-- Oil's local acwrite buffers must resolve to the same project as source files.
local temp = vim.fn.tempname()
local repo = temp .. "/repo"
vim.fn.mkdir(repo .. "/.git", "p")
vim.fn.mkdir(repo .. "/src", "p")
vim.fn.mkdir(temp .. "/plain", "p")
local function buffer(name, kind)
	local buf = vim.api.nvim_create_buf(false, false)
	vim.api.nvim_buf_set_name(buf, name)
	vim.bo[buf].buftype = kind or ""
	return buf
end
local file = buffer(repo .. "/src/main.c")
local oil_root = buffer("oil://" .. repo .. "/", "acwrite")
local oil_src = buffer("oil://" .. repo .. "/src/", "acwrite")
local remote = buffer("oil-ssh://host//tmp/repo/", "acwrite")
local plain = buffer("oil://" .. temp .. "/plain/", "acwrite")
local missing = buffer("oil://" .. temp .. "/missing/", "acwrite")
local expected = vim.uv.fs_realpath(repo)
eq(tracker.project_for(file), expected)
eq(tracker.project_for(oil_root), expected)
eq(tracker.project_for(oil_src), expected)
eq(tracker.project_for(remote), nil)
eq(tracker.project_for(plain), vim.uv.fs_realpath(temp .. "/plain"))
eq(tracker.project_for(missing), nil)
local cwd = vim.fn.getcwd()
vim.cmd.cd(vim.fn.fnameescape(temp .. "/plain"))
eq(tracker.project_for(plain), vim.uv.fs_realpath(temp .. "/plain"))
vim.cmd.cd(vim.fn.fnameescape(cwd))

tracker.setup()
assert(vim.fn.exists(":TimeTracker") == 2)
for _, suffix in ipairs({ "p", "a", "d" }) do
	assert(type(vim.fn.maparg("<leader>t" .. suffix, "n", false, true).callback) == "function")
end
-- Exercise the real tracker autocmds and statusline in local and remote Oil buffers.
vim.api.nvim_set_current_buf(file)
assert(tracker.statusline():find("Today", 1, true))
vim.api.nvim_set_current_buf(oil_src)
vim.api.nvim_exec_autocmds("User", { pattern = "OilEnter", data = { buf = oil_src } })
assert(tracker.statusline():find("Today", 1, true))
vim.api.nvim_set_current_buf(remote)
vim.api.nvim_exec_autocmds("User", { pattern = "OilEnter", data = { buf = remote } })
eq(tracker.statusline(), "")
vim.fn.delete(temp, "rf")
print("time tracker checks passed")
vim.cmd.quitall({ bang = true })
