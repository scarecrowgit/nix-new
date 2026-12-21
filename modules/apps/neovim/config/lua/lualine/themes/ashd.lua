-- lualine theme "ashd": mode colours normal accent, insert green, visual magenta, replace red,
-- command blue. Built from the current palette (lua/ashd/init.lua); `require("ashd").load`
-- drops this module from package.loaded, so a theme switch picks up the new colours. The
-- hand-made colourscheme lumen brings its own theme.
if vim.g.colors_name == "lumen" then
  return require("lualine.themes.lumen")
end
return require("ashd").lualine()
