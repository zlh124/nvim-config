local function find_sidebar()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		local ok, is_sidebar = pcall(vim.api.nvim_win_get_var, win, "oil_sidebar")
		if ok and is_sidebar then
			return win
		end
	end
end

local function capture_widths()
	local widths = {}
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.api.nvim_win_get_config(win).relative == "" then
			widths[win] = vim.api.nvim_win_get_width(win)
		end
	end
	return widths
end

local function proportional_resize(old_widths)
	local sidebar = find_sidebar()
	local columns = {}

	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.api.nvim_win_get_config(win).relative == "" then
			local col = vim.api.nvim_win_get_position(win)[2]
			local group = columns[col]
			if not group then
				group = { col = col, wins = {} }
				columns[col] = group
			end
			group.wins[#group.wins + 1] = win
		end
	end

	local groups = {}
	for _, group in pairs(columns) do
		local is_sidebar = false
		for _, win in ipairs(group.wins) do
			if win == sidebar then
				is_sidebar = true
				break
			end
		end
		if not is_sidebar then
			groups[#groups + 1] = group
		end
	end
	table.sort(groups, function(a, b)
		return a.col < b.col
	end)

	local old_total, new_total = 0, 0
	local weights = {}
	for i, group in ipairs(groups) do
		local old = old_widths[group.wins[1]]
		if not old then
			return
		end
		weights[i] = old
		old_total = old_total + old
		new_total = new_total + vim.api.nvim_win_get_width(group.wins[1])
	end
	if old_total == 0 or new_total == 0 then
		return
	end

	local targets, assigned, remainders = {}, 0, {}
	for i, old in ipairs(weights) do
		local exact = old * new_total / old_total
		local target = math.floor(exact)
		targets[i] = target
		assigned = assigned + target
		remainders[i] = { index = i, remainder = exact - target }
	end
	table.sort(remainders, function(a, b)
		return a.remainder > b.remainder
	end)
	for i = 1, new_total - assigned do
		targets[remainders[i].index] = targets[remainders[i].index] + 1
	end

	for i, group in ipairs(groups) do
		vim.api.nvim_win_set_width(group.wins[1], targets[i])
	end
end

local function toggle_sidebar()
	local old_widths = capture_widths()
	require("oil-bar.core").toggle()
	local sidebar = find_sidebar()
	if sidebar then
		vim.wo[sidebar].winfixwidth = true
	end
	proportional_resize(old_widths)
end

return {
	{
		"Maelwalser/oil-bar.nvim",
		dependencies = { "stevearc/oil.nvim" },
		opts = {
			keymap = "<leader>e",
		},
		config = function(_, opts)
			require("oil-bar").setup(opts)
			vim.keymap.set("n", "<leader>e", toggle_sidebar, {
				desc = "Toggle Oil sidebar",
			})
		end,
	},
}
