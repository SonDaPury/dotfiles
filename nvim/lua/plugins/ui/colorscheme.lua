-- Colorscheme: solarized-osaka (dark, transparent).
-- Plugin defaults cover native syntax, Treesitter, LSP semantic tokens and
-- diagnostics (severity colors + undercurl); highlight groups for other
-- plugins are enabled automatically for those installed through lazy.nvim.

return {
  "craftzdog/solarized-osaka.nvim",
  lazy = false, -- load at startup...
  priority = 1000, -- ...before any other UI plugin
  opts = {
    transparent = true,
  },
  config = function(_, opts)
    require("solarized-osaka").setup(opts)
    -- The light variant is picked when 'background' is "light"
    -- (e.g. auto-detected from the terminal); force the dark one.
    vim.o.background = "dark"
    vim.cmd.colorscheme("solarized-osaka")
  end,
}
