-- Server Registry: nguồn dữ liệu duy nhất cho LSP (plugins/coding/lsp.lua) và
-- Mason (plugins/coding/mason.lua). Chỉ chứa dữ liệu, không cài hay khởi động gì.
--
-- Key là tên cấu hình LSP (tên của nvim-lspconfig). Thuộc tính:
--   enabled = false  -- không cài, không kích hoạt (mặc định true)
--   mason = false    -- không cài qua Mason, vẫn kích hoạt nếu có executable (mặc định true)
-- Cấu hình riêng (nếu cần): lsp/<tên>.lua, override ưu tiên cao hơn: after/lsp/<tên>.lua.

---@class config.ServerSpec
---@field enabled? boolean
---@field mason? boolean

---@type table<string, config.ServerSpec>
return {
  -- Web
  vtsls = {},
  html = {},
  cssls = {},
  jsonls = {},
  yamlls = {},
  lemminx = {},
  eslint = {},
  emmet_language_server = {},

  -- Docker: dockerls cho Dockerfile, docker_language_server (chính thức của
  -- Docker) cho Compose và Bake.
  dockerls = {},
  docker_language_server = {},

  -- Game development & lập trình chung
  lua_ls = {},
  clangd = {},
  basedpyright = {},

  -- Tùy chọn
  tailwindcss = { enabled = true },
}
