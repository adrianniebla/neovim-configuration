-- Opening Diffview and the commit graph (gitgraph.nvim) for the diff
-- shortcuts in core.lua; both plugins are set up in lua/plugins/git.lua.
local M = {}

local graph_win

-- Close the commit graph popup, if it's open
function M.close_graph()
	if graph_win and vim.api.nvim_win_is_valid(graph_win) then
		pcall(vim.api.nvim_win_close, graph_win, true)
	end
	graph_win = nil
end

-- If the cursor is in a diff, close it: back to the window you were working
-- in before. Doesn't load Diffview if it isn't loaded yet.
function M.leave()
	local lib = package.loaded["diffview.lib"]
	if lib and lib.get_current_view() then
		vim.cmd("DiffviewClose")
	end
end

-- Open Diffview with the given arguments (a commit, branch or range; none
-- compares the current files with the last commit). Opened from inside a
-- diff, it replaces that diff instead of stacking another tab page on top.
function M.open(args)
	M.close_graph()
	if require("diffview.lib").get_current_view() then
		vim.cmd("DiffviewClose")
	end
	vim.cmd({ cmd = "DiffviewOpen", args = args or {} })
end

-- Show the commit graph of all branches (like `git lg2`) in a popup.
-- It closes when a commit is opened, when it loses focus, or with q / <Esc>.
function M.graph()
	if graph_win and vim.api.nvim_win_is_valid(graph_win) then
		vim.api.nvim_set_current_win(graph_win)
		return
	end
	vim.fn.system({ "git", "rev-parse", "--is-inside-work-tree" })
	if vim.v.shell_error ~= 0 then
		vim.notify("Not in a git repository", vim.log.levels.WARN)
		return
	end

	local keys = require("custom_keys")
	local width = math.floor(vim.o.columns * 0.9)
	local height = math.floor((vim.o.lines - vim.o.cmdheight) * 0.85)
	-- a placeholder until gitgraph puts its own buffer in the window
	local placeholder = vim.api.nvim_create_buf(false, true)
	vim.bo[placeholder].bufhidden = "wipe"
	graph_win = vim.api.nvim_open_win(placeholder, true, {
		relative = "editor",
		width = width,
		height = height,
		col = math.floor((vim.o.columns - width) / 2),
		row = math.floor((vim.o.lines - vim.o.cmdheight - height) / 2) - 1,
		border = "rounded",
		title = " Commit graph ",
		title_pos = "center",
		footer = (" <CR>: compare with the current files · %s: only its changes · q: close "):format(
			keys.diff_commit_only
		),
		footer_pos = "center",
	})
	require("gitgraph").draw({}, { all = true, max_count = 5000 })

	-- close it when another window is entered (a mouse click, <C-w>w, ...)
	vim.api.nvim_create_autocmd("WinLeave", {
		group = vim.api.nvim_create_augroup("GitGraphPopup", { clear = true }),
		callback = function()
			if vim.api.nvim_get_current_win() == graph_win then
				vim.schedule(M.close_graph)
				return true -- remove this autocmd
			end
		end,
	})
end

return M
