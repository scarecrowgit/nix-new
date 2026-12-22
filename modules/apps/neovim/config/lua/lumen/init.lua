-- The Lumen look of the editor itself: screens 02 to 05 of the "Lumen — terminal" board.
-- colors/lumen.lua has the colours; this directory has what a colourscheme cannot do: the
-- start screen (start.lua), the gutter and the diff (gutter.lua), the file picker
-- (picker.lua). lua/plugins/zz_lumen.lua sets the plugins up. All of it is chosen when
-- Neovim starts and only for the ashd theme lumen; the other themes keep their screens.
local M = {}

--- Is lumen the current ashd theme? Read once, so that every part agrees.
function M.active()
  if M._active == nil then
    local ok, name = pcall(function()
      return require("ashd").current()
    end)
    M._active = ok and name == "lumen"
  end
  return M._active
end

--- Take away kitty's window padding while Neovim runs, or give it back: the board draws the
--- editor to the edges. modules/base/lumen/kitty.conf allows exactly this request.
local function padding(value)
  -- tmux would need passthrough, and its window is not only ours
  if not vim.env.KITTY_WINDOW_ID or vim.env.TMUX then
    return
  end
  value = value or vim.NIL
  vim.api.nvim_ui_send("\27P@kitty-cmd" .. vim.json.encode({
    cmd = "set-spacing",
    version = { 0, 26, 0 },
    no_response = true,
    payload = {
      match_window = "id:" .. vim.env.KITTY_WINDOW_ID,
      settings = {
        ["padding-left"] = value,
        ["padding-right"] = value,
        ["padding-top"] = value,
        ["padding-bottom"] = value,
      },
    },
  }) .. "\27\\")
end

local function fill_window()
  local au = vim.api.nvim_create_augroup("lumen_window", { clear = true })
  vim.api.nvim_create_autocmd({ "UIEnter", "VimResume" }, {
    group = au,
    callback = function()
      padding(0)
    end,
  })
  vim.api.nvim_create_autocmd({ "VimLeavePre", "VimSuspend" }, {
    group = au,
    callback = function()
      padding(nil)
    end,
  })
end

function M.setup()
  fill_window()

  -- After a live switch to another theme these screens stay until Neovim restarts, so their
  -- groups borrow that theme's colours
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("lumen_other_theme", { clear = true }),
    callback = function()
      if vim.g.colors_name == "lumen" then
        return
      end
      for name, target in pairs({
        LumenStartItem = "Normal", LumenStartSelected = "Title", LumenStartFile = "Normal", LumenStartKey = "Comment",
        LumenNr = "LineNr", LumenNrCursor = "CursorLineNr", LumenNrAdd = "DiffAdd", LumenNrChange = "DiffChange",
        LumenNrGone = "DiffDelete", LumenDiffFill = "NonText", LumenDiffGone = "DiffDelete",
        LumenBarName = "Title", LumenBarSide = "Comment",
        LumenDotChanged = "GitSignsChange", LumenDotStaged = "GitSignsAdd", LumenDotUntracked = "DiagnosticWarn",
        LumenDotConflict = "GitSignsDelete", LumenExplorerTitle = "Comment", LumenExplorerCurrent = "Title",
        LumenBackdrop = "Normal", LumenPickerDir = "Comment", LumenMenu = "Pmenu", LumenMenuSelected = "PmenuSel",
      }) do
        vim.api.nvim_set_hl(0, name, { link = target })
      end
      vim.api.nvim_set_hl(0, "LumenNoCursor", { blend = 100, nocombine = true })
    end,
  })

  vim.o.cursorline = true
  -- The tab row also carries the explorer's heading; the statusline is the last row (noice
  -- draws the command line)
  vim.o.showtabline = 2
  -- Only once noice is there: a message during start would otherwise wait for a key
  vim.api.nvim_create_autocmd("UIEnter", {
    once = true,
    callback = function()
      vim.defer_fn(function()
        vim.o.cmdheight = 0
      end, 50)
    end,
  })
  vim.o.pumheight = 8
  vim.opt.fillchars:append({ diff = "╱", eob = " " })

  -- The dot and the undercurl carry the colour, the words stay grey
  local dot = "●"
  vim.diagnostic.config({
    severity_sort = true,
    virtual_text = { prefix = "", spacing = 1 },
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = dot,
        [vim.diagnostic.severity.WARN] = dot,
        [vim.diagnostic.severity.INFO] = dot,
        [vim.diagnostic.severity.HINT] = dot,
      },
    },
  })

  require("lumen.gutter").setup()
  require("lumen.start").setup()
end

return M
