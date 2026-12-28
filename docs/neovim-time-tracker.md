# Neovim coding time

Time tracking starts automatically when you use a named local file or browse a local directory with Oil. No account,
external plugin or database executable is required.

| Shortcut | Report |
| --- | --- |
| `Space t p` | Current project: today and all time |
| `Space t a` | All projects, ordered by all-time duration |
| `Space t d` | Today's projects, ordered by duration |

The same reports are available via `:TimeTracker project`, `:TimeTracker all`
and `:TimeTracker today`. Press `q` or Escape to close the report.

The statusline displays today's time and the all-time total for the buffer's
project. Projects are identified by their canonical Git root, then common build
markers, then the working directory or file's parent (the browsed directory for Oil).
Local Oil buffers share the same project counter as source files, including
navigation, file creation, renaming and moving entries.

The tracker records activity from typed keys in file and local Oil buffers, with a two-minute
idle grace period. Focus loss and Neovim suspension stop tracking immediately
when those events are delivered (tmux focus-events is enabled). Delayed or
discontinuous heartbeats are discarded to avoid counting system sleep.
Intervals are written and synced every 15 seconds during activity, and at
project switches or normal exit. A crash may lose the last unflushed interval.
Overlapping intervals are merged across local Neovim instances, both per
project and for the global totals. Global totals may be lower than the sum of
project totals if different projects overlap.

Logs live in `stdpath("state")/time-tracker` (normally
`~/.local/state/nvim/time-tracker` on Linux). They contain project paths and
timestamps, not code or typed keys. No network requests are made. Back up this
directory to preserve your history. Different computers and SSH sessions have
separate histories; terminal, remote Oil and unnamed buffers are not tracked.

This is an estimate of active editor time, not an invoice-ready timesheet:
reading without input beyond two minutes is excluded, and up to two minutes
of inactivity may count if no focus-loss event arrives. Statistics begin after
installation and update approximately every 15 seconds.

Test: `nvim --headless -u NONE -l tests/nvim/time_tracker.lua`.
