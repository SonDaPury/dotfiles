-- Statusline: lualine with one global statusline for all splits.
-- Theme: "auto", derived from the current colorscheme (lualine reloads it
-- on ColorScheme, so the picker's live preview updates the statusline).
-- Icons come from mini.icons through its nvim-web-devicons mock.
-- Git info is read by lualine itself (no Git plugin); diagnostics come from
-- vim.diagnostic and LSP clients from vim.lsp.

return {
  "nvim-lualine/lualine.nvim",
  event = "VeryLazy", -- after the colorscheme (lazy = false) and UI startup
  dependencies = { "nvim-mini/mini.icons" },
  opts = {
    options = {
      -- theme = "solarized-osaka",
      globalstatus = true,
      component_separators = { left = "│", right = "│" },
      section_separators = { left = "", right = "" },
      disabled_filetypes = {
        statusline = { "dashboard", "alpha", "ministarter", "snacks_dashboard" },
      },
    },
    sections = {
      lualine_a = { "mode" },
      lualine_b = {
        "branch",
        "diff",
        { "diagnostics", sources = { "nvim_diagnostic" } },
      },
      lualine_c = {
        -- File icon only, glued to the filename.
        { "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 } },
        { "filename", symbols = { modified = "[+]", readonly = "[RO]", unnamed = "[No Name]" } },
      },
      lualine_x = {
        "lsp_status",
        { "filetype", icons_enabled = false },
        "encoding",
      },
      lualine_y = { "progress" },
      lualine_z = { "location" },
    },
    -- Built-in layouts for utility buffers.
    extensions = { "lazy", "man", "quickfix" },
  },
}
