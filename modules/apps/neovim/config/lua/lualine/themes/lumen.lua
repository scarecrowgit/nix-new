-- lualine theme "lumen": only the mode chip changes, and only in brightness. Normal is quiet,
-- insert is white, the other modes are in between.
local function mode(fg, bg)
  local side = { fg = "#A1A1A1", bg = "#161616" }
  return {
    a = { fg = fg, bg = bg, gui = "bold" },
    b = side,
    c = { fg = "#A1A1A1", bg = "#111111" },
    y = side,
    z = side,
  }
end

return {
  normal = mode("#EDEDED", "#222222"),
  insert = mode("#0A0A0A", "#FFFFFF"),
  terminal = mode("#0A0A0A", "#FFFFFF"),
  visual = mode("#FFFFFF", "#5A5A5A"),
  replace = mode("#FFFFFF", "#5A5A5A"),
  command = mode("#FFFFFF", "#2E2E2E"),
  inactive = mode("#808080", "#111111"),
}
