-- Start screen: one white beam comes in from the left edge and leaves as five rays, one per
-- action, in spectrum order. The most recent files of this directory are below.
local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("lumen_start")

local BG, WHITE = { 0x0A, 0x0A, 0x0A }, { 0xFF, 0xFF, 0xFF }

local items = {
  { key = "f", name = "Find file", ray = { 0x9B, 0x87, 0xF5 }, run = "Telescope find_files" },
  { key = "r", name = "Recent files", ray = { 0x5B, 0x9D, 0xFF }, run = "Telescope oldfiles" },
  { key = "g", name = "Find text", ray = { 0x4F, 0xD1, 0xB5 }, run = "Telescope live_grep" },
  { key = "s", name = "Restore session", ray = { 0xF2, 0xC1, 0x4E }, run = "lua require('persistence').load()" },
  { key = "q", name = "Quit", ray = { 0xFF, 0x6B, 0x5B }, run = "qa" },
}
-- Work here too, but are not drawn
local quiet = {
  { key = "n", run = "enew | startinsert" },
  { key = "c", run = "edit $MYVIMRC" },
  { key = "l", run = "Lazy" },
}

local RAY = 26 -- columns from the split to a dot
local MENU = 36 -- columns from a name to its key
local STEP = 2 -- rows from one ray to the next

local function group(rgb)
  local hex = string.format("%02X%02X%02X", rgb[1], rgb[2], rgb[3])
  api.nvim_set_hl(0, "LumenRay" .. hex, { fg = "#" .. hex })
  return "LumenRay" .. hex
end

local function mix(a, b, t)
  local c = {}
  for i = 1, 3 do
    c[i] = math.floor(a[i] + (b[i] - a[i]) * t + 0.5)
  end
  return c
end

--- The three last used files under the working directory, relative to it.
local function recent()
  local cwd = (vim.uv.fs_realpath(vim.fn.getcwd()) or vim.fn.getcwd()) .. "/"
  local files = {}
  for _, file in ipairs(vim.v.oldfiles) do
    if vim.startswith(file, cwd) and not file:find("/.git/", 1, true) and vim.uv.fs_stat(file) then
      files[#files + 1] = file:sub(#cwd + 1)
      if #files == 3 then
        break
      end
    end
  end
  return files
end

local state = {}

local function draw()
  local buf, win = state.buf, state.win
  if not (buf and api.nvim_buf_is_valid(buf) and win and api.nvim_win_is_valid(win)) then
    return
  end
  if api.nvim_win_get_buf(win) ~= buf then
    return
  end
  local width, height = api.nvim_win_get_width(win), api.nvim_win_get_height(win)

  local rows = {} ---@type table<integer, {col: integer, text: string, hl: string}[]>
  local function put(row, col, text, hl)
    rows[row] = rows[row] or {}
    table.insert(rows[row], { col = col, text = text, hl = hl })
  end

  local files = state.files
  local total = (#items - 1) * STEP + 1 + (#files > 0 and 3 + #files or 0)
  local top = math.max(0, math.floor((height - total) * 0.45))
  -- The names start a little left of the middle, as on the board
  local text = math.floor(width * 0.465)
  local beam = text >= RAY + 8 and text + MENU < width
  if not beam then
    text = math.max(2, math.floor((width - MENU) / 2))
  end
  local split = text - 4 - RAY
  local middle = top + math.floor(#items / 2) * STEP

  if beam then
    for col = 0, split - 1 do
      put(middle, col, "─", group(mix(BG, WHITE, col / split)))
    end
    for row = top, top + (#items - 1) * STEP do
      local item = (row - top) % STEP == 0 and (row - top) / STEP + 1 or nil
      local char = "│"
      if item == 1 then
        char = "╭"
      elseif item == #items then
        char = "╰"
      elseif row == middle then
        char = "┼"
      elseif item then
        char = "├"
      end
      put(row, split, char, group(WHITE))
    end
  end

  state.rows = {}
  for i, item in ipairs(items) do
    local row = top + (i - 1) * STEP
    if beam then
      for col = 1, RAY - 1 do
        put(row, split + col, "─", group(mix(WHITE, item.ray, col / RAY)))
      end
      put(row, split + RAY, "●", group(item.ray))
    end
    put(row, text, item.name, state.at == i and "LumenStartSelected" or "LumenStartItem")
    put(row, text + MENU - 1, item.key, "LumenStartKey")
    state.rows[row] = i
  end
  if #files > 0 then
    local row = top + (#items - 1) * STEP + 3
    local cwd = vim.fn.fnamemodify(vim.fn.getcwd(), ":~")
    put(row, text, ("RECENT IN " .. cwd):upper(), "LumenStartKey")
    for i, file in ipairs(files) do
      local dir, name = file:match("^(.*/)([^/]*)$")
      dir, name = dir or "", name or file
      put(row + i, text, dir, "LumenStartKey")
      put(row + i, text + vim.fn.strdisplaywidth(dir), name,
        state.at == #items + i and "LumenStartSelected" or "LumenStartFile")
      state.rows[row + i] = #items + i
    end
  end

  local lines = {}
  for row = 1, height do
    lines[row] = ""
  end
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].modified = false
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for row, cells in pairs(rows) do
    if row < height then
      for _, cell in ipairs(cells) do
        if cell.text ~= "" then
          api.nvim_buf_set_extmark(buf, ns, row, 0, {
            virt_text = { { cell.text, cell.hl } },
            virt_text_win_col = cell.col,
            hl_mode = "combine",
          })
        end
      end
    end
  end
end

local function open(i)
  if i <= #items then
    vim.cmd(items[i].run)
  elseif state.files[i - #items] then
    vim.cmd.edit(vim.fn.fnameescape(state.files[i - #items]))
  end
end

local function move(by)
  local n = #items + #state.files
  state.at = state.at and (state.at - 1 + by) % n + 1 or (by > 0 and 1 or n)
  draw()
end

-- The screen has no text to put a cursor on, so it is hidden while the screen has the focus
local saved
local function cursor(hide)
  if hide and not saved then
    saved = vim.o.guicursor
    vim.o.guicursor = "a:LumenNoCursor"
  elseif not hide and saved then
    vim.o.guicursor = saved
    saved = nil
  end
end

function M.open()
  local buf = api.nvim_get_current_buf()
  local win = api.nvim_get_current_win()
  state = { buf = buf, win = win, files = recent() }

  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].buflisted = false
  vim.bo[buf].swapfile = false
  for option, value in pairs({
    number = false, relativenumber = false, cursorline = false, signcolumn = "no",
    statuscolumn = "", list = false, wrap = false, foldcolumn = "0", spell = false,
  }) do
    api.nvim_set_option_value(option, value, { scope = "local", win = win })
  end
  vim.bo[buf].filetype = "lumenstart"

  local function map(key, run)
    vim.keymap.set("n", key, run, { buffer = buf, nowait = true, silent = true })
  end
  for i, item in ipairs(items) do
    map(item.key, function()
      open(i)
    end)
  end
  for _, item in ipairs(quiet) do
    map(item.key, "<cmd>" .. item.run .. "<cr>")
  end
  for _, key in ipairs({ "j", "<Down>", "<Tab>" }) do
    map(key, function()
      move(1)
    end)
  end
  for _, key in ipairs({ "k", "<Up>", "<S-Tab>" }) do
    map(key, function()
      move(-1)
    end)
  end
  map("<CR>", function()
    open(state.at or 1)
  end)

  local tabline = vim.o.showtabline
  vim.o.showtabline = 0
  local au = api.nvim_create_augroup("lumen_start", { clear = true })
  api.nvim_create_autocmd({ "VimResized", "WinResized", "ColorScheme" }, { group = au, callback = draw })
  api.nvim_create_autocmd({ "BufEnter", "WinEnter", "CmdlineLeave" }, {
    group = au,
    callback = function()
      cursor(api.nvim_get_current_buf() == buf)
    end,
  })
  api.nvim_create_autocmd({ "BufLeave", "WinLeave", "CmdlineEnter", "VimLeavePre" }, {
    group = au,
    callback = function()
      cursor(false)
    end,
  })
  api.nvim_create_autocmd("BufWipeout", {
    group = au,
    buffer = buf,
    callback = function()
      cursor(false)
      vim.o.showtabline = math.max(tabline, 2)
      pcall(api.nvim_del_augroup_by_id, au)
    end,
  })
  cursor(true)
  draw()
end

--- Open the screen when Neovim starts with nothing to show: no file, no piped text.
function M.setup()
  local piped = false
  api.nvim_create_autocmd("StdinReadPre", {
    callback = function()
      piped = true
    end,
  })
  api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      local buf = api.nvim_get_current_buf()
      local empty = api.nvim_buf_line_count(buf) == 1 and api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
      if vim.fn.argc(-1) == 0 and not piped and empty and vim.bo[buf].filetype == "" and api.nvim_buf_get_name(buf) == "" then
        M.open()
      end
    end,
  })
end

return M
