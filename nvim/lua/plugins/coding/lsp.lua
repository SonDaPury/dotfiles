-- Kích hoạt LSP servers từ Server Registry (config/servers.lua) bằng API native.
-- Đây là nơi DUY NHẤT gọi vim.lsp.enable(); mason-lspconfig chỉ cài đặt
-- (automatic_enable = false).
--
-- Thứ tự merge cấu hình (native): vim.lsp.config("*") → lsp/<tên>.lua trên
-- runtimepath (nvim-lspconfig ghi đè lsp/ của config nếu trùng key) →
-- after/lsp/<tên>.lua. Behavior chung khi attach (keymaps, highlight...) do
-- core/lsp.lua quản lý.
--
-- Quản lý client dùng lệnh native/nvim-lspconfig, không tạo keymap riêng:
--   :checkhealth vim.lsp (:LspInfo)  thông tin client, health
--   :lsp restart [tên]               khởi động lại server
--   :lsp stop [tên]                  dừng server
--   :LspLog                          xem log

-- Danh sách server được bật trong Registry.
local function enabled_servers()
  local names = {}
  for name, spec in pairs(require("config.servers")) do
    if spec.enabled ~= false then
      table.insert(names, name)
    end
  end
  table.sort(names)
  return names
end

return {
  "neovim/nvim-lspconfig",
  -- Load khi mở/tạo file; FileType của file đầu tiên chạy sau BufReadPre nên
  -- không mất sự kiện attach.
  event = { "BufReadPre", "BufNewFile" },
  -- Mason phải setup trước để bin của Mason có trong PATH khi server khởi động.
  dependencies = { "mason-org/mason-lspconfig.nvim" },
  config = function()
    local servers = enabled_servers()

    -- Capabilities toàn cục đã được đặt trong vim.lsp.config("*") (native +
    -- core.lsp.extend_capabilities từ completion plugin) trước dòng này.
    -- Server thiếu executable sẽ được Neovim bỏ qua, không làm lỗi server khác.
    vim.lsp.enable(servers)

    -- Server vừa được Mason cài xong: enable lại để Neovim attach ngay vào các
    -- buffer đang mở (vim.lsp.enable chạy lại FileType), không cần khởi động lại.
    local mappings = require("mason-lspconfig").get_mappings().package_to_lspconfig
    require("mason-registry"):on(
      "package:install:success",
      vim.schedule_wrap(function(pkg)
        local name = mappings[pkg.name]
        if name and vim.list_contains(servers, name) then
          vim.lsp.enable(name)
        end
      end)
    )
  end,
}
