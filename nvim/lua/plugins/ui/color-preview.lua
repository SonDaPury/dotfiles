-- Xem trước màu: ô vuông ■ (virtual text) ngay trước giá trị màu, không đổi
-- màu chữ hay nền của code nên giữ nguyên syntax highlighting và nền trong suốt.
-- Dùng 'termguicolors' (Neovim tự bật khi terminal hỗ trợ true color).

-- Buffer tiện ích không hiển thị màu.
local exclude_filetypes = {
  "help",
  "qf",
  "man",
  "checkhealth",
  "lazy",
  "mason",
  "notify",
  "dashboard",
  "alpha",
  "ministarter",
  "snacks_dashboard",
  "neo-tree",
  "NvimTree",
  "oil",
  "minifiles",
  "toggleterm",
  "Trouble",
  "trouble",
}
local exclude_buftypes = { "terminal", "nofile", "quickfix", "prompt", "help" }

return {
  "brenoprata10/nvim-highlight-colors",
  event = { "BufReadPost", "BufNewFile" },
  keys = {
    {
      "<leader>uC",
      function()
        require("nvim-highlight-colors").toggle()
      end,
      desc = "Bật/tắt xem trước màu",
    },
  },
  init = function()
    -- Tránh hiển thị trùng: tắt document color native của LSP (mặc định bật
    -- từ Neovim 0.12), để plugin là nơi duy nhất vẽ màu.
    vim.api.nvim_create_autocmd("LspAttach", {
      group = vim.api.nvim_create_augroup("plugins_color_preview_lsp", { clear = true }),
      desc = "Tắt document color native của LSP",
      callback = function(args)
        vim.lsp.document_color.enable(false, { bufnr = args.buf })
      end,
    })
  end,
  opts = {
    render = "virtual",
    virtual_symbol = "■",
    virtual_symbol_prefix = "",
    virtual_symbol_suffix = " ", -- một khoảng trắng giữa ô vuông và giá trị màu
    virtual_symbol_position = "inline",

    -- Bật mọi định dạng màu plugin hỗ trợ.
    enable_hex = true,
    enable_short_hex = true,
    enable_rgb = true,
    enable_hsl = true,
    enable_hsl_without_function = true,
    enable_var_usage = true,
    enable_named_colors = true,
    enable_tailwind = true,
    enable_ansi = true,
    enable_xterm256 = true,
    enable_xtermTrueColor = true,

    -- Mở rộng khi cần, ví dụ: { label = "%-%-theme%-primary", color = "#0f1219" }.
    custom_colors = {},

    exclude_filetypes = exclude_filetypes,
    exclude_buftypes = exclude_buftypes,
  },
}
