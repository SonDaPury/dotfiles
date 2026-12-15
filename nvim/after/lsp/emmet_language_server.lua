-- emmet_language_server: chỉ HTML, stylesheet và React JSX/TSX (không áp lên
-- JS/TS thường). Đặt ở after/lsp để ghi đè filetypes mặc định của nvim-lspconfig.

---@type vim.lsp.Config
return {
  filetypes = { "html", "css", "scss", "sass", "less", "javascriptreact", "typescriptreact" },
}
