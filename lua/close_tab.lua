-- Close a buffer tab and keep the window layout: every window showing it
-- switches to the next tab first. (:bdelete alone would close those windows,
-- leaving e.g. only the file explorer, and Bdelete would go back to the
-- previously viewed buffer.) Refuses if the buffer has unsaved changes.
-- Used by keys.close_tab (core.lua) and the tabs' close button (bufferline).
local M = {}

function M.close(buf)
	buf = buf or vim.api.nvim_get_current_buf()
	if vim.bo[buf].modified then
		vim.notify(
			("Unsaved changes: save the file first, or :Bdelete! %d to discard them"):format(buf),
			vim.log.levels.ERROR
		)
		return
	end
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		vim.api.nvim_win_call(win, function()
			vim.cmd("BufferLineCycleNext")
		end)
	end
	vim.cmd("Bdelete " .. buf)
end

return M
