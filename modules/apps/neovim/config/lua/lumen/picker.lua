-- Telescope as one window (board screen 04): the query with its counter and the previewed
-- path in one header, results and preview under it, the editor dimmed behind.
local M = {}

local api = vim.api
local ns = api.nvim_create_namespace("lumen_picker")

--- The dot after a changed file: path relative to the working directory -> highlight group.
local dots = {}

local function read_git()
  dots = {}
  local cwd = vim.fn.getcwd()
  vim.system({ "git", "-C", cwd, "rev-parse", "--show-prefix" }, { text = true }, function(prefix)
    if prefix.code ~= 0 then
      return
    end
    local root = vim.trim(prefix.stdout)
    vim.system({ "git", "-C", cwd, "status", "--porcelain=v1", "-z", "-uall", "--", "." }, { text = true }, function(res)
      if res.code ~= 0 then
        return
      end
      local found = {}
      local entries = vim.split(res.stdout, "\0", { plain = true, trimempty = true })
      local i = 1
      while i <= #entries do
        local x, y, path = entries[i]:sub(1, 1), entries[i]:sub(2, 2), entries[i]:sub(4)
        if vim.startswith(path, root) then
          found[path:sub(#root + 1)] = x == "?" and "LumenDotUntracked"
            or (x == "U" or y == "U") and "LumenDotConflict"
            or y ~= " " and "LumenDotChanged"
            or "LumenDotStaged"
        end
        -- a rename is followed by the old name
        i = i + ((x == "R" or x == "C") and 2 or 1)
      end
      vim.schedule(function()
        dots = found
        vim.cmd.redraw({ bang = true })
      end)
    end)
  end)
end

api.nvim_set_decoration_provider(ns, {
  on_win = function(_, _, buf)
    return next(dots) ~= nil and vim.bo[buf].filetype == "TelescopeResults"
  end,
  on_line = function(_, win, buf, row)
    local line = api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    local hl = dots[vim.trim(line)]
    if hl then
      api.nvim_buf_set_extmark(buf, ns, row, 0, {
        ephemeral = true,
        virt_text = { { "●", hl } },
        virt_text_win_col = api.nvim_win_get_width(win) - 3,
        hl_mode = "combine",
      })
    end
  end,
})

--- The directory steps back, the file name carries the entry.
function M.path_display(opts, path)
  local cwd = vim.fs.normalize(opts.cwd or vim.fn.getcwd()) .. "/"
  if vim.startswith(path, cwd) then
    path = path:sub(#cwd + 1)
  end
  if vim.startswith(path, "/") then
    path = vim.fn.fnamemodify(path, ":~")
  end
  path = path:gsub("^%./", "")
  local dir = path:match("^.*/")
  return path, dir and { { { 0, #dir }, "LumenPickerDir" } } or {}
end

function M.status_text(picker)
  local all = picker.stats.processed or 0
  return string.format("%d/%d", all - (picker.stats.filtered or 0), all)
end

local function measure(has_preview)
  local columns, lines = vim.o.columns, vim.o.lines - vim.o.cmdheight - 1
  local width = math.min(columns - 4, math.max(math.floor(columns * 0.78), 60))
  local height = math.min(lines - 2, math.max(math.floor(lines * 0.57), 16))
  local preview = has_preview and width >= 90
  return {
    columns = columns,
    lines = lines,
    width = width,
    height = height,
    row = math.max(0, math.floor((lines - height) / 2) - 1),
    col = math.floor((columns - width) / 2),
    -- inner width of the left side; the preview gets the rest
    left = preview and math.floor(width * 0.393) - 1 or width - 2,
    preview = preview,
  }
end

--- The box lines of the frame, with a divider under the header and before the preview.
local function frame_lines(m)
  local right = m.width - m.left - 3
  local function line(a, fill, b, c)
    return a .. fill:rep(m.left) .. (m.preview and b .. fill:rep(right) or "") .. c
  end
  local lines = { line("┌", "─", "┬", "┐"), line("│", " ", "│", "│"), line("├", "─", "┼", "┤") }
  for _ = 1, m.height - 4 do
    lines[#lines + 1] = line("│", " ", "│", "│")
  end
  lines[#lines + 1] = line("└", "─", "┴", "┘")
  return lines
end

local function float(buf, enter, config, hl)
  config = vim.tbl_extend("force", { relative = "editor", style = "minimal", border = "none" }, config)
  local win = api.nvim_open_win(buf or api.nvim_create_buf(false, true), enter, config)
  vim.wo[win].winhighlight = hl
  return win
end

function M.create_layout(picker)
  local Layout = require("telescope.pickers.layout")
  local frame, backdrop, m

  local function configs()
    m = measure(picker.previewer ~= nil and picker.previewer ~= false)
    return {
      prompt = { row = m.row + 1, col = m.col + 3, width = m.left - 4, height = 1 },
      results = { row = m.row + 3, col = m.col + 1, width = m.left, height = m.height - 4 },
      preview = m.preview and {
        row = m.row + 3,
        col = m.col + m.left + 3,
        width = m.width - m.left - 5,
        height = m.height - 4,
      },
      frame = { row = m.row, col = m.col, width = m.width, height = m.height },
      backdrop = { row = 0, col = 0, width = m.columns, height = m.lines },
    }
  end

  local function draw_frame()
    local buf = api.nvim_win_get_buf(frame)
    api.nvim_buf_set_lines(buf, 0, -1, false, frame_lines(m))
  end

  local title_mark
  local function title(_, text)
    if not (m.preview and frame and api.nvim_win_is_valid(frame)) then
      return
    end
    local room = m.width - m.left - 6
    text = vim.trim(text or "")
    if vim.fn.strdisplaywidth(text) > room then
      text = "…" .. text:sub(-(room - 1))
    end
    title_mark = api.nvim_buf_set_extmark(api.nvim_win_get_buf(frame), ns, 1, 0, {
      id = title_mark,
      virt_text = { { text, "TelescopePreviewTitle" } },
      virt_text_win_col = m.left + 4,
    })
  end

  local function window(win, border)
    return Layout.Window({ winid = win, bufnr = api.nvim_win_get_buf(win), border = border })
  end

  local function open_preview(self, config)
    self.preview = window(
      float(nil, false, vim.tbl_extend("force", config, { zindex = 50 }), "Normal:TelescopePreviewNormal,EndOfBuffer:TelescopePreviewNormal"),
      { change_title = title }
    )
  end

  local function close(win)
    if win and api.nvim_win_is_valid(win) then
      pcall(api.nvim_win_close, win, true)
    end
  end

  return Layout({
    picker = picker,
    mount = function(self)
      read_git()
      local c = configs()
      backdrop = float(nil, false, vim.tbl_extend("force", c.backdrop, { zindex = 45, focusable = false }), "Normal:LumenBackdrop")
      vim.wo[backdrop].winblend = 40
      frame = float(nil, false, vim.tbl_extend("force", c.frame, { zindex = 46, focusable = false }), "Normal:TelescopeBorder")
      for _, win in ipairs({ backdrop, frame }) do
        vim.bo[api.nvim_win_get_buf(win)].bufhidden = "wipe"
      end
      draw_frame()
      self.results = window(float(nil, false, vim.tbl_extend("force", c.results, { zindex = 50 }), "Normal:TelescopeResultsNormal,EndOfBuffer:TelescopeResultsNormal"))
      if c.preview then
        open_preview(self, c.preview)
      end
      self.prompt = window(float(nil, true, vim.tbl_extend("force", c.prompt, { zindex = 50 }), "Normal:TelescopePromptNormal"))
    end,
    unmount = function(self)
      close(self.results.winid)
      if self.preview then
        close(self.preview.winid)
      end
      close(self.prompt.winid)
      close(frame)
      close(backdrop)
      local bufs = { self.prompt.bufnr, self.results.bufnr }
      vim.schedule(function()
        for _, buf in ipairs(bufs) do
          if api.nvim_buf_is_valid(buf) then
            pcall(api.nvim_buf_delete, buf, { force = true })
          end
        end
      end)
    end,
    update = function(self)
      local c = configs()
      local function place(win, config)
        if win and api.nvim_win_is_valid(win) then
          api.nvim_win_set_config(win, vim.tbl_extend("force", { relative = "editor" }, config))
        end
      end
      place(backdrop, c.backdrop)
      place(frame, c.frame)
      draw_frame()
      title_mark = nil
      place(self.prompt.winid, c.prompt)
      place(self.results.winid, c.results)
      if c.preview and self.preview then
        place(self.preview.winid, c.preview)
      elseif c.preview then
        open_preview(self, c.preview)
        if picker.previewer and picker.previewer.state and picker.previewer.state.winid then
          picker.previewer.state.winid = self.preview.winid
        end
      elseif self.preview then
        close(self.preview.winid)
        self.preview = nil
      end
    end,
  })
end

return M
