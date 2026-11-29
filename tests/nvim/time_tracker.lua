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

tracker.setup()
assert(vim.fn.exists(":TimeTracker") == 2)
for _, suffix in ipairs({ "p", "a", "d" }) do
	assert(type(vim.fn.maparg("<leader>t" .. suffix, "n", false, true).callback) == "function")
end
print("time tracker checks passed")
vim.cmd.quitall({ bang = true })
