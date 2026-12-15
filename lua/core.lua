local keys = require("custom_keys")
local opts = require("custom_opts")

-- Setup keymapping
local function set_keymap()
	local map = vim.keymap.set
	local option = { noremap = true, silent = true }

	map("n", keys.jump_left_window, "<C-W>h", option)
	map("n", keys.jump_down_window, "<C-W>j", option)
	map("n", keys.jump_up_window, "<C-W>k", option)
	map("n", keys.jump_right_window, "<C-W>l", option)

	vim.cmd([[
    " press esc to cancel search highlight
    nnoremap <silent> <Esc> :nohlsearch<CR>:echo<CR>
	]])

	-- for markdown file
	vim.cmd([[
    " optimized up and down move when set wrap for markdown file
    autocmd FileType markdown noremap <buffer> j gj
    autocmd FileType markdown noremap <buffer> k gk
	autocmd FileType markdown setlocal wrap
	]])

	-- Supported by bufdelete
	vim.cmd([[
	cnoreabbrev bdelete Bdelete
	cnoreabbrev bdelete! Bdelete!
	cnoreabbrev bwipeout Bwipeout
	cnoreabbrev bwipeout! Bwipeout!
	]])

	-- Supported by bufferline
	map("n", keys.pick_tab, ":BufferLinePick<CR>", option)
	map("n", keys.new_tab, ":enew<CR>", option)
	for i = 1, 9 do
		map("n", keys.goto_tab .. i, "<Cmd>BufferLineGoToBuffer " .. i .. "<CR>", option)
	end
	-- Close the current tab and show the next one (see lua/close_tab.lua).
	-- Refuses if there are unsaved changes.
	local function close_tab()
		require("close_tab").close()
	end
	map("n", keys.close_tab, close_tab, option)
	map("n", keys.close_tab_alt, close_tab, option)
	map("n", keys.next_tab, ":BufferLineCycleNext<CR>", option)
	map("n", keys.prev_tab, ":BufferLineCyclePrev<CR>", option)
	map("n", keys.next_tab_alt, ":BufferLineCycleNext<CR>", option)
	map("n", keys.prev_tab_alt, ":BufferLineCyclePrev<CR>", option)
	-- Switch to the last used tab (the alternate buffer, like <C-^>). If that tab
	-- was closed, <C-^> would reopen it: go to the tab next to the current one
	-- instead (the one to its right, else to its left). With one tab, do nothing.
	-- Pressed in a diff, it leaves the diff first; pressed in a side panel (the
	-- file explorer, ...), it switches tabs in the file window, not the panel.
	map("n", keys.last_tab, function()
		require("git_diff").leave()
		local open_in_place = require("open_in_place")
		local win = open_in_place.file_window()
		if not win then
			-- Only side panels are left (e.g. the file explorer after :q in the
			-- last file): show the most recently used tab in a new file window
			local recent = vim.fn.getbufinfo({ buflisted = 1 })
			table.sort(recent, function(a, b)
				return a.lastused > b.lastused
			end)
			if recent[1] then
				vim.api.nvim_set_current_win(open_in_place.new_file_window())
				vim.cmd("buffer " .. recent[1].bufnr)
			end
			return
		end
		-- the tab to switch to, as seen from the file window (# is per window)
		local target = vim.api.nvim_win_call(win, function()
			local last = vim.fn.bufnr("#")
			if last > 0 and vim.bo[last].buflisted then
				return last
			end
			local current = vim.api.nvim_get_current_buf()
			local tabs = require("bufferline").get_elements().elements
			for i, tab in ipairs(tabs) do
				if tab.id == current then
					local neighbor = tabs[i + 1] or tabs[i - 1]
					return neighbor and neighbor.id
				end
			end
		end)
		if target then
			vim.api.nvim_set_current_win(win)
			vim.cmd("buffer " .. target)
		end
	end, option)

	-- System clipboard (the "+" register)
	map("n", keys.clipboard_copy, '"+yy', option)
	map("x", keys.clipboard_copy, '"+y', option)
	map({ "n", "x" }, keys.clipboard_paste, '"+p', option)
	map("i", keys.clipboard_paste, "<C-r>+", option)

	-- <C-d>/<C-u> scroll 75% of the window instead of half
	local function scroll_lines()
		return math.max(math.floor(vim.api.nvim_win_get_height(0) * 0.75), 1)
	end
	map({ "n", "x" }, "<C-d>", function() return scroll_lines() .. "<C-d>" end, { expr = true, silent = true })
	map({ "n", "x" }, "<C-u>", function() return scroll_lines() .. "<C-u>" end, { expr = true, silent = true })

	-- Scroll the view one line (or [count]) and move the cursor with it, so it stays at the same screen row
	map({ "n", "x" }, keys.scroll_line_down, function() return "<C-e>" .. vim.v.count1 .. "j" end, { expr = true, silent = true })
	map({ "n", "x" }, keys.scroll_line_up, function() return "<C-y>" .. vim.v.count1 .. "k" end, { expr = true, silent = true })

	-- Supported by nvim-tree
	map("n", keys.file_explorer, ":Neotree position=left source=filesystem action=show toggle=true<CR>", option)
	-- Same as above, but moves the cursor into the explorer
	map("n", keys.file_explorer_alt, ":Neotree position=left source=filesystem action=focus toggle=true<CR>", option)
	map("n", keys.git_status, ":Neotree position=float source=git_status action=show toggle=true<CR>", option)

	-- Supported by aerial
	map("n", keys.outline, ":AerialToggle! right<CR>", option)

	-- Supported by diffview
	-- Every diff below opens through lua/git_diff.lua: opened from inside a diff,
	-- it replaces that diff instead of stacking another one on top.
	map("n", keys.diff_open, function()
		require("git_diff").open()
	end, option)
	-- Pick a branch in Telescope, then compare the current files against it.
	-- Not Telescope's git_branches picker: its <CR> checks the branch out and
	-- its <C-d> deletes it.
	map("n", keys.diff_branch, function()
		local branches = vim.fn.systemlist({
			"git",
			"for-each-ref",
			"--sort=-committerdate",
			"--format=%(refname:lstrip=2)",
			"refs/heads",
			"refs/remotes",
		})
		if vim.v.shell_error ~= 0 then
			vim.notify("Not in a git repository", vim.log.levels.WARN)
			return
		end
		-- drop remote default-branch pointers such as origin/HEAD
		branches = vim.tbl_filter(function(branch)
			return not branch:match("/HEAD$")
		end, branches)

		local actions = require("telescope.actions")
		local action_state = require("telescope.actions.state")
		require("telescope.pickers")
			.new({}, {
				prompt_title = "Diff against branch",
				finder = require("telescope.finders").new_table({ results = branches }),
				sorter = require("telescope.config").values.generic_sorter({}),
				previewer = require("telescope.previewers").git_branch_log.new({}),
				attach_mappings = function(prompt_bufnr, map_picker)
					local function open_diff()
						local entry = action_state.get_selected_entry()
						actions.close(prompt_bufnr)
						if entry then
							require("git_diff").open({ entry.value })
						end
					end
					-- <C-t>/<M-CR> run select_default; <CR> is mapped to open_selected globally
					actions.select_default:replace(open_diff)
					map_picker({ "i", "n" }, "<CR>", open_diff)
					return true
				end,
			})
			:find()
	end, option)
	-- Pick a commit of the current branch in Telescope, then compare the
	-- current files against it (or, with keys.diff_commit_only, show only the
	-- changes made in that commit). Not Telescope's git_commits picker: its
	-- <CR> checks the commit out and its <C-r>h runs `git reset --hard`.
	map("n", keys.diff_commit, function()
		local commits = vim.fn.systemlist({ "git", "log", "--date=short", "--format=%h %ad %s" })
		if vim.v.shell_error ~= 0 then
			vim.notify("Not in a git repository, or no commits yet", vim.log.levels.WARN)
			return
		end

		local actions = require("telescope.actions")
		local action_state = require("telescope.actions.state")
		require("telescope.pickers")
			.new({}, {
				prompt_title = "Diff against commit",
				finder = require("telescope.finders").new_table({
					results = commits,
					entry_maker = require("telescope.make_entry").gen_from_git_commits({}),
				}),
				sorter = require("telescope.config").values.generic_sorter({}),
				-- the commit's message and changes (git show)
				previewer = require("telescope.previewers").git_commit_diff_as_was.new({}),
				attach_mappings = function(prompt_bufnr, map_picker)
					-- suffix "^!" limits the diff to the commit's own changes
					local function open_diff(suffix)
						return function()
							local entry = action_state.get_selected_entry()
							actions.close(prompt_bufnr)
							if entry then
								require("git_diff").open({ entry.value .. suffix })
							end
						end
					end
					-- <C-t>/<M-CR> run select_default; <CR> is mapped to open_selected globally
					actions.select_default:replace(open_diff(""))
					map_picker({ "i", "n" }, "<CR>", open_diff(""))
					map_picker({ "i", "n" }, keys.diff_commit_only, open_diff("^!"))
					return true
				end,
			})
			:find()
	end, option)
	-- Show the commit graph of all branches (like `git lg2`) in a popup.
	-- <CR> on a commit compares the current files against it,
	-- keys.diff_commit_only shows only that commit's changes, and <CR> on a
	-- visual selection the changes across those commits (see lua/plugins/git.lua).
	map("n", keys.diff_graph, function()
		require("git_diff").graph()
	end, option)
	map("n", keys.diff_close, ":DiffviewClose<CR>", option)

	-- Supported by toggleterm
	-- float terminal
	local float_terminal_default = require("toggleterm.terminal").Terminal:new({
		direction = "float",
		on_open = function(term)
			-- forced to change the working dir for terminal
			-- This will solve the problem of not updating the directory when switching sessions.
			local cwd = vim.fn.getcwd()
			if cwd ~= term.dir then
				term:change_dir(cwd)
			end
			-- when float term opened, disable bottom terminal
			vim.api.nvim_del_keymap("t", keys.terminal_bottom)
			vim.cmd("startinsert!")
		end,
		on_close = function(t, job, exit_code, name)
			-- when float term closed, enable bottom terminal
			map("t", keys.terminal_bottom, "<C-\\><C-n>:lua _bottom_term_toggle()<CR>", option)
		end,
	})
	function _float_term_toggle()
		float_terminal_default:toggle()
	end

	-- bottom terminal
	local bottom_terminal_default = require("toggleterm.terminal").Terminal:new({
		direction = "horizontal",
		on_open = function(term)
			-- forced to change the working dir for terminal
			-- This will solve the problem of not updating the directory when switching sessions.
			local cwd = vim.fn.getcwd()
			if cwd ~= term.dir then
				term:change_dir(cwd)
			end

			-- set keymapping
			local opts = { buffer = 0 }
			vim.api.nvim_buf_set_keymap(
				term.bufnr,
				"t",
				"<C-h>",
				[[<Cmd>wincmd h<CR>]],
				{ noremap = true, silent = true }
			)
			vim.api.nvim_buf_set_keymap(
				term.bufnr,
				"t",
				"<C-j>",
				[[<Cmd>wincmd j<CR>]],
				{ noremap = true, silent = true }
			)
			vim.api.nvim_buf_set_keymap(
				term.bufnr,
				"t",
				"<C-k>",
				[[<Cmd>wincmd k<CR>]],
				{ noremap = true, silent = true }
			)
			vim.api.nvim_buf_set_keymap(
				term.bufnr,
				"t",
				"<C-l>",
				[[<Cmd>wincmd l<CR>]],
				{ noremap = true, silent = true }
			)
			vim.cmd("startinsert!")
		end,
		on_exit = function(t, job, exit_code, name)
			vim.cmd("quit!")
		end,
	})
	function _bottom_term_toggle()
		bottom_terminal_default:toggle()
	end

	map("n", keys.terminal_float, ":lua _float_term_toggle()<CR>", option)
	map("t", keys.terminal_float, "<C-\\><C-n>:lua _float_term_toggle()<CR>", option)
	map("n", keys.terminal_bottom, ":lua _bottom_term_toggle()<CR>", option)
	map("t", keys.terminal_bottom, "<C-\\><C-n>:lua _bottom_term_toggle()<CR>", option)

	vim.cmd([[
    command! Termfloat :lua _float_term_toggle()
    ]])
	vim.cmd([[cnoreabbrev terminal Termfloat]])

	-- Supported by nvim-session-manager
	map("n", keys.switch_session, ":SessionManager load_session<CR>", option)
end

-- Set up transparency
local function set_transparency()
	local transparency = opts.window_transparency
	-- Setup global transparency for float window.
	vim.api.nvim_command(string.format("autocmd FileType * set winblend=%d", transparency))
	-- Setup global transparency for popup menu.
	vim.o.pumblend = transparency
end

-- Set up auto command
local function set_autocmd()
	local current_colorscheme = vim.g.colors_name
	vim.api.nvim_create_autocmd("VimEnter", {
		-- nested: fire ColorScheme so plugins (e.g. bufferline) re-apply their highlights
		nested = true,
		callback = function()
			vim.cmd("colorscheme" .. " " .. current_colorscheme)
		end,
	})
end

set_keymap()
set_transparency()
set_autocmd()
