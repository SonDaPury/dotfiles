-- Debugging: nvim-dap (engine), nvim-dap-ui (giao diện), nvim-dap-virtual-text
-- (giá trị biến inline). Chỉ hạ tầng; adapter của từng ngôn ngữ ở file riêng
-- (C/C++: debugging-cpp.lua, Python: debugging-python.lua).
--
-- Thêm ngôn ngữ sau này (không cần sửa file này):
--   - Cài adapter qua Mason (ensure_installed của mason.lua, vd. "codelldb").
--   - Khai báo dap.adapters.<tên> và dap.configurations.<filetype> trong
--     module của ngôn ngữ đó, hoặc dùng .vscode/launch.json của project
--     (nvim-dap tự đọc khi bắt đầu session).
-- Ngôn ngữ chưa có cấu hình: <F5> chỉ báo "No configuration found" của nvim-dap.

local function dap()
  return require("dap")
end

local function dapui()
  return require("dapui")
end

local function conditional_breakpoint()
  vim.ui.input({ prompt = "Điều kiện breakpoint: " }, function(condition)
    if condition and condition ~= "" then
      dap().set_breakpoint(condition)
    end
  end)
end

local function logpoint()
  vim.ui.input({ prompt = "Log message ({biểu thức} để in giá trị): " }, function(message)
    if message and message ~= "" then
      dap().set_breakpoint(nil, nil, message)
    end
  end)
end

-- Sign: icon + highlight lấy từ nhóm Diagnostic của colorscheme (nhiều
-- colorscheme không định nghĩa nhóm Dap*). `default` để colorscheme ghi đè được.
local signs = {
  DapBreakpoint = { text = "●", hl = "DiagnosticError" },
  DapBreakpointCondition = { text = "◆", hl = "DiagnosticWarn" },
  DapLogPoint = { text = "◉", hl = "DiagnosticInfo" },
  DapBreakpointRejected = { text = "○", hl = "DiagnosticHint" },
  DapStopped = { text = "→", hl = "DiagnosticOk", linehl = "DapStoppedLine" },
}

local function define_highlights()
  vim.api.nvim_set_hl(0, "DapStoppedLine", { link = "Visual", default = true })
  for name, sign in pairs(signs) do
    vim.api.nvim_set_hl(0, name, { link = sign.hl, default = true })
  end
end

local function define_signs()
  define_highlights()
  for name, sign in pairs(signs) do
    vim.fn.sign_define(name, { text = sign.text, texthl = name, linehl = sign.linehl or "", numhl = "" })
  end
  -- Đổi colorscheme xóa các highlight trên: định nghĩa lại.
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("plugins_dap_highlights", { clear = true }),
    desc = "Định nghĩa lại highlight sign của DAP",
    callback = define_highlights,
  })
end

return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      "rcarriga/nvim-dap-ui",
      "theHamsta/nvim-dap-virtual-text",
    },
    keys = {
      -- Phím chức năng (kiểu VS Code)
      {
        "<F5>",
        function()
          dap().continue()
        end,
        desc = "Debug: bắt đầu / tiếp tục",
      },
      {
        "<F6>",
        function()
          dap().pause()
        end,
        desc = "Debug: tạm dừng",
      },
      {
        "<F9>",
        function()
          dap().toggle_breakpoint()
        end,
        desc = "Debug: bật/tắt breakpoint",
      },
      {
        "<F10>",
        function()
          dap().step_over()
        end,
        desc = "Debug: step over",
      },
      {
        "<F11>",
        function()
          dap().step_into()
        end,
        desc = "Debug: step into",
      },
      {
        "<F12>",
        function()
          dap().step_out()
        end,
        desc = "Debug: step out",
      },
      {
        "<S-F5>",
        function()
          dap().terminate()
        end,
        desc = "Debug: kết thúc",
      },
      {
        "<C-S-F5>",
        function()
          dap().restart()
        end,
        desc = "Debug: khởi động lại",
      },
      -- Leader (dự phòng khi terminal không gửi được phím chức năng)
      {
        "<leader>db",
        function()
          dap().toggle_breakpoint()
        end,
        desc = "Bật/tắt breakpoint",
      },
      { "<leader>dB", conditional_breakpoint, desc = "Breakpoint có điều kiện" },
      { "<leader>dl", logpoint, desc = "Logpoint" },
      {
        "<leader>dC",
        function()
          dap().clear_breakpoints()
        end,
        desc = "Xóa tất cả breakpoint",
      },
      {
        "<leader>dc",
        function()
          dap().continue()
        end,
        desc = "Bắt đầu / tiếp tục",
      },
      {
        "<leader>dp",
        function()
          dap().pause()
        end,
        desc = "Tạm dừng",
      },
      {
        "<leader>dr",
        function()
          dap().restart()
        end,
        desc = "Khởi động lại",
      },
      {
        "<leader>dt",
        function()
          dap().terminate()
        end,
        desc = "Kết thúc",
      },
      {
        "<leader>do",
        function()
          dap().step_over()
        end,
        desc = "Step over",
      },
      {
        "<leader>di",
        function()
          dap().step_into()
        end,
        desc = "Step into",
      },
      {
        "<leader>dO",
        function()
          dap().step_out()
        end,
        desc = "Step out",
      },
      {
        "<leader>dg",
        function()
          dap().run_to_cursor()
        end,
        desc = "Chạy tới cursor",
      },
      {
        "<leader>du",
        function()
          dapui().toggle()
        end,
        desc = "Bật/tắt Debug UI",
      },
      {
        "<leader>de",
        function()
          dapui().eval()
        end,
        mode = { "n", "x" },
        desc = "Evaluate biểu thức / vùng chọn",
      },
      {
        "<leader>dR",
        function()
          dap().repl.toggle()
        end,
        desc = "Bật/tắt REPL",
      },
    },
    config = function()
      define_signs()
    end,
  },
  {
    "rcarriga/nvim-dap-ui",
    lazy = true,
    dependencies = { "nvim-neotest/nvim-nio" },
    opts = {
      layouts = {
        {
          position = "left",
          size = 40,
          elements = {
            { id = "scopes", size = 0.35 },
            { id = "breakpoints", size = 0.15 },
            { id = "stacks", size = 0.25 },
            { id = "watches", size = 0.25 },
          },
        },
        {
          position = "bottom",
          size = 12,
          elements = {
            { id = "repl", size = 0.5 },
            { id = "console", size = 0.5 },
          },
        },
      },
      floating = { border = "rounded" },
    },
    config = function(_, opts)
      local ui = require("dapui")
      ui.setup(opts)
      -- Tự mở UI khi session bắt đầu, tự đóng khi kết thúc.
      local listeners = require("dap").listeners
      listeners.before.attach.dapui_config = ui.open
      listeners.before.launch.dapui_config = ui.open
      listeners.before.event_terminated.dapui_config = ui.close
      listeners.before.event_exited.dapui_config = ui.close
    end,
  },
  {
    "theHamsta/nvim-dap-virtual-text",
    lazy = true,
    -- Mặc định: tô biến đổi giá trị, tự xóa khi session kết thúc.
    opts = { highlight_changed_variables = true },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>d", group = "Debug", mode = { "n", "x" } } } },
  },
}
