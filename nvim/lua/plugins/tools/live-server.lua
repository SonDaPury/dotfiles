-- Live Server: live-server.nvim phục vụ thư mục project qua HTTP tại
-- http://127.0.0.1:5500 (giống Live Server của VS Code), tự reload trình duyệt
-- khi HTML/JS thay đổi trên đĩa (sau khi lưu), CSS được thay nóng không reload.
-- Server viết bằng Lua (libuv), không cần Node; chỉ nghe trên localhost.

-- Phục vụ thư mục làm việc (gốc project) để đường dẫn tuyệt đối như
-- /css/style.css hoạt động; plugin mặc định dùng thư mục của file hiện tại.
local function root()
  return vim.fn.getcwd()
end

return {
  {
    "barrettruth/live-server.nvim",
    cmd = { "LiveServerStart", "LiveServerStop", "LiveServerToggle" },
    keys = {
      {
        "<leader>ls",
        function()
          require("live-server").start(root())
        end,
        desc = "Bật live server (cổng 5500)",
      },
      {
        "<leader>lx",
        function()
          require("live-server").stop(root())
        end,
        desc = "Tắt live server",
      },
      {
        "<leader>lt",
        function()
          require("live-server").toggle(root())
        end,
        desc = "Bật/tắt live server",
      },
    },
    init = function()
      -- Plugin đọc cấu hình từ biến này (không có setup()).
      vim.g.live_server = {
        port = 5500,
        browser = true, -- tự mở trình duyệt khi bật
        ignore = { "/node_modules/", "/%.git/" },
      }
    end,
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>l", group = "Live Server" } } },
  },
}
