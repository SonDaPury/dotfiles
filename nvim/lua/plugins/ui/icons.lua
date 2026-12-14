-- Icon provider: mini.icons (file, directory, filetype, extension, LSP kind, OS).
-- Plugins that expect nvim-web-devicons get mini.icons through its mock;
-- nvim-web-devicons itself must not be installed.

return {
  "nvim-mini/mini.icons",
  -- Loaded on first use: lazy.nvim loads it on require("mini.icons"), and the
  -- preload hook below loads it on require("nvim-web-devicons").
  lazy = true,
  opts = {
    -- Nerd Font glyphs by default; set vim.g.have_nerd_font = false before
    -- plugins load to fall back to ASCII icons.
    style = vim.g.have_nerd_font == false and "ascii" or "glyph",
  },
  init = function()
    package.preload["nvim-web-devicons"] = function()
      require("mini.icons").mock_nvim_web_devicons()
      return package.loaded["nvim-web-devicons"]
    end
  end,
}
