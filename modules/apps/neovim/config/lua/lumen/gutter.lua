-- The gutter: a dot for the worst diagnostic, the line number, then a bar for the git state
-- right next to the text. In a diff the bar and the shade come from the diff itself, and
-- each side says in its window bar what it is.
local M = {}

local api = vim.api

--- @return string? dot  highlight group of the diagnostic dot
--- @return string? bar  highlight group of the git bar
local function signs(buf, lnum)
  local dot, bar, best
  local marks = api.nvim_buf_get_extmarks(buf, -1, { lnum - 1, 0 }, { lnum - 1, -1 }, { details = true, type = "sign" })
  for _, mark in ipairs(marks) do
    local hl = mark[4].sign_hl_group
    if type(hl) == "string" and mark[4].sign_text then
      if hl:find("^GitSigns") then
        bar = hl
      elseif not best or (mark[4].priority or 0) > best then
        dot, best = { hl, vim.trim(mark[4].sign_text) }, mark[4].priority or 0
      end
    end
  end
  return dot, bar
end

--- The colour of a mark on the shade of its line, as one highlight group.
local function on_shade(hl, shade)
  local name = "Lumen_" .. hl .. "_" .. shade
  if vim.fn.hlexists(name) == 0 or vim.tbl_isempty(api.nvim_get_hl(0, { name = name })) then
    api.nvim_set_hl(0, name, {
      fg = api.nvim_get_hl(0, { name = hl, link = false }).fg,
      bg = api.nvim_get_hl(0, { name = "LumenNr" .. shade, link = false }).bg,
    })
  end
  return "%#" .. name .. "#"
end

local function is_index(buf)
  return api.nvim_buf_get_name(buf):find("^gitsigns://") ~= nil
end

function M.column()
  local win = vim.g.statusline_winid
  if not vim.wo[win].number and not vim.wo[win].relativenumber then
    return "%s"
  end
  local buf = api.nvim_win_get_buf(win)
  local lnum = vim.v.lnum
  local number = ""
  if vim.v.virtnum == 0 then
    number = tostring((vim.wo[win].relativenumber and vim.v.relnum > 0) and vim.v.relnum or lnum)
  elseif vim.v.virtnum < 0 then
    return "          "
  end
  local shade = vim.wo[win].cursorline and vim.v.relnum == 0 and "Cursor" or ""

  local dot, bar = signs(buf, lnum)
  if vim.wo[win].diff then
    local hl = api.nvim_win_call(win, function()
      return vim.fn.synIDattr(vim.fn.diff_hlID(lnum, 1), "name")
    end)
    if hl == "DiffAdd" then
      shade = is_index(buf) and "Gone" or "Add"
      bar = is_index(buf) and "GitSignsDelete" or "GitSignsAdd"
    elseif hl == "DiffChange" or hl == "DiffText" then
      shade, bar = "Change", "GitSignsChange"
    end
  end

  local base = "%#LumenNr" .. shade .. "#"
  return table.concat({
    base, " ",
    dot and vim.v.virtnum == 0 and (on_shade(dot[1], shade) .. dot[2] .. base) or " ",
    string.format(" %4s ", number),
    bar and (on_shade(bar, shade) .. "▎" .. base) or " ",
    " ",
  })
end

--- "beam.ts index" on one side of a diff, "beam.ts working tree" on the other.
function M.winbar()
  -- %{% %} runs with the window it draws as the current one
  local buf = api.nvim_get_current_buf()
  local name = api.nvim_buf_get_name(buf)
  local side = "working tree"
  if is_index(buf) then
    local rev = name:match("//([^/]*):[^:]*$") or ""
    side = (rev == ":0" or rev == "") and "index" or rev:sub(1, 8)
  end
  return "  %#LumenBarName#" .. vim.fn.fnamemodify(name, ":t"):gsub("%%", "%%%%") .. " %#LumenBarSide#" .. side
end

local BAR = "%{%v:lua.require'lumen.gutter'.winbar()%}"

local function dress(win)
  if not api.nvim_win_is_valid(win) or api.nvim_win_get_config(win).relative ~= "" then
    return
  end
  if vim.wo[win].diff then
    local map = "DiffDelete:LumenDiffFill"
    if is_index(api.nvim_win_get_buf(win)) then
      map = map .. ",DiffAdd:LumenDiffGone"
    end
    vim.wo[win][0].winhighlight = map
    vim.wo[win][0].winbar = BAR
    vim.wo[win][0].foldenable = false
  elseif vim.wo[win].winbar == BAR then
    vim.wo[win][0].winhighlight = ""
    vim.wo[win][0].winbar = ""
  end
end

--- Dress every window of the tab. The two window bars take the place of the tab row.
local function dress_all()
  local wins = api.nvim_tabpage_list_wins(0)
  local diff = false
  for _, win in ipairs(wins) do
    dress(win)
    diff = diff or vim.wo[win].diff
  end
  if vim.bo.filetype ~= "lumenstart" then
    vim.o.showtabline = diff and 0 or 2
  end
end

function M.setup()
  vim.o.statuscolumn = "%!v:lua.require'lumen.gutter'.column()"
  local au = api.nvim_create_augroup("lumen_gutter", { clear = true })
  local later = vim.schedule_wrap(dress_all)
  api.nvim_create_autocmd("OptionSet", { group = au, pattern = "diff", callback = later })
  api.nvim_create_autocmd({ "BufWinEnter", "WinClosed", "TabEnter", "DiffUpdated" }, { group = au, callback = later })
end

return M
