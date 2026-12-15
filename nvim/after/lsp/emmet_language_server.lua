-- emmet_language_server: HTML, stylesheet, React JSX/TSX và cả JS/TS thường
-- (nhiều project React viết JSX trong file .js). Đặt ở after/lsp để ghi đè
-- filetypes mặc định của nvim-lspconfig. Item Emmet đã được hạ điểm trong
-- completion (completion.lua) nên không chen lên trên gợi ý JS/TS.

---@type vim.lsp.Config
return {
  filetypes = {
    "html",
    "css",
    "scss",
    "sass",
    "less",
    "javascript",
    "javascriptreact",
    "typescript",
    "typescriptreact",
  },
  init_options = {
    -- Bung abbreviation trong file .js/.ts theo cú pháp JSX (className, {}...).
    includeLanguages = { javascript = "javascriptreact", typescript = "typescriptreact" },
  },
}
