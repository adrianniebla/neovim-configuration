-- Open a file "in place": after a picker (Telescope, Neo-tree) opens a file,
-- close the buffer it replaced, so the file takes over the current tab instead
-- of adding a new one. The replaced buffer is kept if it has unsaved changes,
-- is still shown in another window, or isn't a normal file buffer.
local M = {}

-- Remember which buffer every window shows before opening
function M.snapshot()
	local before = {}
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		before[win] = vim.api.nvim_win_get_buf(win)
	end
	return before
end

local function closable(buf)
	return vim.api.nvim_buf_is_valid(buf)
		and vim.bo[buf].buflisted
		and vim.bo[buf].buftype == ""
		and not vim.bo[buf].modified
		and #vim.fn.win_findbuf(buf) == 0
end

-- Close the buffers that were replaced in a window since `before`
function M.close_replaced(before)
	for win, old in pairs(before) do
		if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) ~= old and closable(old) then
			-- :bdelete, not nvim_buf_delete (that wipes the buffer out), so the
			-- file's marks are still there when it's opened again
			vim.cmd("bdelete " .. old)
		end
	end
end

-- The window to show a file in: the current one, unless the cursor is in a
-- side panel or popup (the file explorer, the outline, a terminal, ...: any
-- window whose buffer isn't a tab). Then it's the window used last, else the
-- first one showing a tab (or the start screen). nil if there is none.
function M.file_window()
	local current = vim.api.nvim_get_current_win()
	if vim.bo.buflisted then
		return current
	end
	local function usable(win)
		local buf = vim.api.nvim_win_get_buf(win)
		return vim.api.nvim_win_get_config(win).relative == ""
			and (vim.bo[buf].buflisted or vim.bo[buf].filetype == "alpha")
	end
	local previous = vim.fn.win_getid(vim.fn.winnr("#"))
	if previous ~= 0 and previous ~= current and usable(previous) then
		return previous
	end
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if usable(win) then
			return win
		end
	end
	return nil
end

-- Make a file window when only side panels are left (e.g. the file explorer
-- after :q in the last file): a new window right of the panel, which gets its
-- normal width back. It shows an empty placeholder until a file is put in it.
function M.new_file_window()
	local panel
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.api.nvim_win_get_config(win).relative == "" then
			panel = win
			break
		end
	end
	local placeholder = vim.api.nvim_create_buf(false, true)
	vim.bo[placeholder].bufhidden = "wipe"
	local win = vim.api.nvim_open_win(placeholder, false, { split = "right", win = panel })
	if vim.bo[vim.api.nvim_win_get_buf(panel)].filetype == "neo-tree" then
		local width = require("neo-tree").config.window.width
		vim.api.nvim_win_set_width(panel, type(width) == "number" and width or 40)
	end
	return win
end

-- Run `open` (a function that opens a file) and close what it replaced
function M.run(open)
	local before = M.snapshot()
	open()
	M.close_replaced(before)
end

return M
