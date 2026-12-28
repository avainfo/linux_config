local M = {}
local uv = vim.uv
local interval, idle, max_gap = 15, 120, 25
local storage, session, clock, timer
local cache, projects, totals = {}, {}, {}
local focused, running, warned = true, false, false
local last_refresh = 0

local function time()
	return os.time(), uv.hrtime() / 1e9
end

function M.new_clock(write)
	local state = {}

	function state:tick(now, mono)
		local previous, previous_mono = self.wall, self.mono
		self.wall, self.mono = now, mono
		if not previous or not self.project or not self.activity then
			return
		end
		local elapsed = now - previous
		local monotonic = mono - previous_mono
		-- Discard delayed heartbeats (suspend, frozen UI, clock adjustments).
		if elapsed < 0 or elapsed > max_gap or monotonic < 0 or monotonic > max_gap
			or math.abs(elapsed - monotonic) > 2 then
			self.activity = nil
			return
		end
		local stop = math.min(now, self.activity + idle)
		if stop > previous then
			write(self.project, previous, stop)
		end
	end

	function state:switch(project, now, mono)
		self:tick(now, mono)
		self.project, self.activity = project, nil
	end

	function state:input(now, mono)
		if not self.project then
			return
		end
		if not self.activity or now - self.activity >= idle or now - self.wall > max_gap then
			self:tick(now, mono)
		end
		self.activity = now
	end

	return state
end

local function merge(ranges)
	table.sort(ranges, function(a, b)
		return a[1] < b[1]
	end)
	local result = {}
	for _, range in ipairs(ranges) do
		local last = result[#result]
		if last and range[1] <= last[2] then
			last[2] = math.max(last[2], range[2])
		else
			result[#result + 1] = { range[1], range[2] }
		end
	end
	return result
end

function M.duration(ranges, start_at)
	local seconds = 0
	for _, range in ipairs(merge(ranges)) do
		seconds = seconds + math.max(0, range[2] - math.max(range[1], start_at or range[1]))
	end
	return seconds
end

local function midnight(now)
	local d = os.date("*t", now)
	d.hour, d.min, d.sec, d.isdst = 0, 0, 0, nil
	return os.time(d)
end

function M.summarize(by_project, day)
	local result, all = {}, {}
	for project, ranges in pairs(by_project) do
		result[project] = { today = M.duration(ranges, day), total = M.duration(ranges) }
		for _, range in ipairs(ranges) do
			all[#all + 1] = range
		end
	end
	return result, M.duration(all, day), M.duration(all)
end

function M.project_for(buf)
	local name = vim.api.nvim_buf_get_name(buf)
	local is_oil = vim.startswith(name, "oil://")
	if is_oil then
		-- Oil's local adapter uses oil:///absolute/path/; remote adapters use other schemes.
		name = name:sub(7)
		local stat = uv.fs_stat(name)
		if not stat or stat.type ~= "directory" then
			return nil
		end
		name = uv.fs_realpath(name) or vim.fs.normalize(name)
	elseif vim.bo[buf].buftype ~= "" or name == "" or name:match("^%a[%w+.-]*://") then
		return nil
	end

	local source = is_oil and name or buf
	local root = vim.fs.root(source, ".git")
		or vim.fs.root(source, { "Cargo.toml", "package.json", "pyproject.toml", "CMakeLists.txt", "Makefile", "go.mod", "pom.xml" })
	if not root then
		local cwd = vim.fn.getcwd()
		if name == cwd or vim.startswith(name, cwd == "/" and "/" or cwd .. "/") then
			root = cwd
		else
			root = is_oil and name or vim.fs.dirname(name)
		end
	end
	return uv.fs_realpath(root) or vim.fs.normalize(root)
end

local function append(project, start_at, stop)
	local file = storage .. "/" .. os.date("%Y-%m-%d", start_at) .. "-" .. session .. ".jsonl"
	local fd, err = uv.fs_open(file, "a", 384)
	if fd then
		local data = vim.json.encode({ project, start_at, stop }) .. "\n"
		local written, write_err = uv.fs_write(fd, data, -1)
		local synced, sync_err = uv.fs_fsync(fd)
		uv.fs_close(fd)
		if written == #data and synced then
			return
		end
		err = write_err or sync_err or "incomplete write"
	end
	if not warned then
		warned = true
		vim.schedule(function()
			vim.notify("Time tracker: " .. tostring(err), vim.log.levels.WARN)
		end)
	end
end

local function read_log(path)
	local stat = uv.fs_stat(path)
	if not stat then
		return {}
	end
	local old = cache[path]
	if old and old.size == stat.size and old.mtime == stat.mtime.sec and old.nsec == stat.mtime.nsec then
		return old.ranges
	end
	local f = io.open(path, "r")
	if not f then
		return {}
	end
	local ranges = {}
	for line in f:lines() do
		local ok, row = pcall(vim.json.decode, line)
		if ok and type(row) == "table" and type(row[1]) == "string"
			and type(row[2]) == "number" and type(row[3]) == "number" and row[3] > row[2] then
			local list = ranges[row[1]] or {}
			ranges[row[1]] = list
			list[#list + 1] = { row[2], row[3] }
		end
	end
	f:close()
	for project, list in pairs(ranges) do
		ranges[project] = merge(list)
	end
	cache[path] = { size = stat.size, mtime = stat.mtime.sec, nsec = stat.mtime.nsec, ranges = ranges }
	return ranges
end

local function refresh()
	local all, seen = {}, {}
	for _, name in ipairs(vim.fn.readdir(storage, function(n)
		return n:match("%.jsonl$") ~= nil
	end)) do
		local path = storage .. "/" .. name
		seen[path] = true
		for project, ranges in pairs(read_log(path)) do
			local list = all[project] or {}
			all[project] = list
			for _, range in ipairs(ranges) do
				list[#list + 1] = range
			end
		end
	end
	for path in pairs(cache) do
		if not seen[path] then
			cache[path] = nil
		end
	end
	local today, total
	totals, today, total = M.summarize(all, midnight(os.time()))
	last_refresh = os.time()
	return today, total
end

local function format(seconds)
	local minutes = math.floor(seconds / 60)
	return string.format("%dh%02d", math.floor(minutes / 60), minutes % 60)
end

function M.statusline()
	if not running then
		return ""
	end
	local win = tonumber(vim.g.statusline_winid) or vim.api.nvim_get_current_win()
	if not vim.api.nvim_win_is_valid(win) then
		return ""
	end
	local project = projects[vim.api.nvim_win_get_buf(win)]
	if not project then
		return ""
	end
	local stats = totals[project] or { today = 0, total = 0 }
	return string.format(" Today %s | Total %s ", format(stats.today), format(stats.total))
end

function M.report(scope)
	if not running then
		return
	end
	local project = clock.project
	clock:tick(time())
	local today, total = refresh()
	local lines = { "Coding time", "" }
	if scope == "project" then
		if not project then
			vim.notify("No project for this buffer")
			return
		end
		local stats = totals[project] or { today = 0, total = 0 }
		vim.list_extend(lines, { project, "", "Today: " .. format(stats.today), "Total: " .. format(stats.total) })
	else
		lines[#lines + 1] = "Today: " .. format(today) .. "  |  Total: " .. format(total)
		lines[#lines + 1] = ""
		local order = {}
		local field = scope == "today" and "today" or "total"
		for name, stats in pairs(totals) do
			if stats[field] > 0 then
				order[#order + 1] = name
			end
		end
		table.sort(order, function(a, b)
			if totals[a][field] == totals[b][field] then
				return a < b
			end
			return totals[a][field] > totals[b][field]
		end)
		for _, name in ipairs(order) do
			lines[#lines + 1] = string.format("%8s  %s", format(totals[name][field]), name)
		end
	end
	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	vim.bo[buf].modifiable = false
	vim.bo[buf].bufhidden = "wipe"
	local width = math.max(1, math.min(vim.o.columns - 4, 100))
	local height = math.max(1, math.min(#lines, vim.o.lines - 6))
	vim.api.nvim_open_win(buf, true, {
		relative = "editor", width = width, height = height,
		row = math.floor((vim.o.lines - height) / 2) - 1,
		col = math.floor((vim.o.columns - width) / 2),
		style = "minimal", border = "rounded", title = " Time tracker ",
	})
	vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, silent = true })
	vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = buf, silent = true })
end

function M.setup()
	if running then
		return
	end
	storage = vim.fn.stdpath("state") .. "/time-tracker"
	vim.fn.mkdir(storage, "p", 448)
	session = tostring(uv.os_getpid()) .. "-" .. tostring(uv.hrtime())
	clock = M.new_clock(append)
	running = true
	local group = vim.api.nvim_create_augroup("AvaTimeTracker", { clear = true })
	local namespace = vim.api.nvim_create_namespace("AvaTimeTracker")

	local function switch()
		local buf = vim.api.nvim_get_current_buf()
		local project = M.project_for(buf)
		projects[buf] = project
		if clock.project ~= project then
			clock:switch(project, time())
		end
	end

	vim.api.nvim_create_autocmd({ "BufEnter", "BufFilePost", "DirChanged", "WinEnter" }, {
		group = group, callback = switch,
	})
	vim.api.nvim_create_autocmd("User", {
		group = group, pattern = "OilEnter", callback = function(args)
			local buf = args.data and args.data.buf
			if buf == vim.api.nvim_get_current_buf() then
				switch()
			elseif buf and vim.api.nvim_buf_is_valid(buf) then
				projects[buf] = M.project_for(buf)
			end
		end,
	})
	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group, callback = function(args)
			projects[args.buf] = nil
		end,
	})
	vim.api.nvim_create_autocmd({ "FocusLost", "VimSuspend" }, {
		group = group, callback = function()
			focused = false
			clock:switch(clock.project, time())
		end,
	})
	vim.api.nvim_create_autocmd({ "FocusGained", "VimResume" }, {
		group = group, callback = function()
			focused = true
			clock:switch(clock.project, time())
		end,
	})
	vim.on_key(function(_, typed)
		if focused and typed and typed ~= "" then
			clock:input(time())
		end
	end, namespace)
	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = group, callback = function()
			clock:tick(time())
			vim.on_key(nil, namespace)
			if timer then
				timer:stop()
				timer:close()
			end
			running = false
		end,
	})
	switch()
	refresh()
	timer = uv.new_timer()
	timer:start(interval * 1000, interval * 1000, vim.schedule_wrap(function()
		if not running then
			return
		end
		clock:tick(time())
		if os.time() - last_refresh >= interval or os.time() < last_refresh then
			refresh()
		end
		vim.cmd("redrawstatus")
	end))
	for key, scope in pairs({ p = "project", a = "all", d = "today" }) do
		vim.keymap.set("n", "<leader>t" .. key, function()
			M.report(scope)
		end, { desc = "Coding time: " .. scope })
	end
	vim.api.nvim_create_user_command("TimeTracker", function(args)
		M.report(args.args ~= "" and args.args or "project")
	end, { nargs = "?", complete = function() return { "project", "all", "today" } end })
end

return M
