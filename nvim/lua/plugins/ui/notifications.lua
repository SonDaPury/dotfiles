-- Thông báo: mini.notify là provider duy nhất, thay thế vim.notify().
-- Hiển thị góc trên bên phải, viền bo góc, lưu lịch sử trong phiên làm việc
-- và hiển thị LSP progress bằng tính năng có sẵn của plugin.
-- Plugin LSP progress hoặc notification khác cần tắt phần trùng lặp khi thêm sau này.

-- Thời gian hiển thị (ms) cho mọi mức độ; highlight theo mức độ dùng mặc định
-- của plugin (DiagnosticError/Warn/Info/Hint/Ok).
local duration = 3000

return {
  "nvim-mini/mini.notify",
  lazy = false, -- khởi tạo sớm để nhận thông báo từ các plugin khác
  -- priority mặc định (50) < colorscheme (1000) nên load sau colorscheme.
  keys = {
    {
      "<leader>un",
      function()
        require("mini.notify").clear()
      end,
      desc = "Đóng tất cả thông báo",
    },
    {
      "<leader>nh",
      function()
        require("mini.notify").show_history()
      end,
      desc = "Xem lịch sử thông báo",
    },
  },
  opts = {
    lsp_progress = { enable = true },
    window = {
      -- Mặc định của plugin đã neo ở góc trên bên phải; chỉ đặt viền.
      config = { border = "rounded" },
    },
  },
  config = function(_, opts)
    local notify = require("mini.notify")
    notify.setup(opts)
    vim.notify = notify.make_notify({
      ERROR = { duration = duration },
      WARN = { duration = duration },
      INFO = { duration = duration },
      -- Mặc định DEBUG/TRACE có duration = 0 (không hiển thị).
      DEBUG = { duration = duration },
      TRACE = { duration = duration },
    })
  end,
}
