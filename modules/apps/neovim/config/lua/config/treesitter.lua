-- Treesitter highlighting. The parsers and their queries come from nixpkgs (../../../default.nix
-- passes their directory in NVIM_TREESITTER_LANGUAGES), so nothing is compiled here. Loaded
-- after lazy.nvim, which resets the runtime path.
local languages = vim.env.NVIM_TREESITTER_LANGUAGES
if languages then
  vim.opt.rtp:append(languages)
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
  callback = function(event)
    -- fails for a language without a parser: that buffer keeps the regex syntax
    pcall(vim.treesitter.start, event.buf)
  end,
})
