-- Debugging C/C++ với codelldb (LLDB), adapter cài qua Mason.
-- Phím tắt và giao diện nằm ở debugging.lua; file này chỉ khai báo adapter và
-- cấu hình launch/attach. Project có .vscode/launch.json (type "codelldb" hoặc
-- "lldb") thì các cấu hình trong đó cũng hiện trong danh sách chọn của <F5>.

local platform = require("config.platform")

-- Compiler theo filetype: dùng compiler đầu tiên có trong PATH.
local toolchains = {
  c = { compilers = { "clang", "gcc", "cc" }, flags = { "-std=c17" } },
  cpp = { compilers = { "clang++", "g++", "c++" }, flags = { "-std=c++20" } },
}

local function notify_error(message)
  vim.notify(message, vim.log.levels.ERROR, { title = "Debug C/C++" })
end

-- Compile riêng file hiện tại kèm debug symbols, trả về đường dẫn executable.
-- Output nằm trong stdpath("cache") để không làm bẩn project. nvim-dap gọi hàm
-- này trong coroutine nên có thể chờ compiler mà không chặn UI.
local function build_current_file()
  local abort = require("dap").ABORT
  local source = vim.api.nvim_buf_get_name(0)
  local toolchain = toolchains[vim.bo.filetype]
  if source == "" or not toolchain then
    notify_error("Buffer hiện tại không phải file C/C++ đã lưu")
    return abort
  end
  local compiler = vim.iter(toolchain.compilers):find(function(name)
    return vim.fn.executable(name) == 1
  end)
  if not compiler then
    notify_error("Không tìm thấy compiler: " .. table.concat(toolchain.compilers, ", "))
    return abort
  end
  vim.cmd("silent update") -- compile đúng nội dung đang thấy trong buffer

  local dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "dap-cpp")
  vim.fn.mkdir(dir, "p")
  -- Hash đường dẫn: hai file main.cpp ở hai project không ghi đè nhau.
  local name = vim.fn.fnamemodify(source, ":t:r") .. "-" .. vim.fn.sha256(source):sub(1, 8)
  local output = vim.fs.joinpath(dir, name .. (platform.is_windows and ".exe" or ""))

  local cmd = { compiler, "-g", "-O0", "-Wall", "-Wextra" }
  vim.list_extend(cmd, toolchain.flags)
  vim.list_extend(cmd, { source, "-o", output })

  local co = coroutine.running()
  vim.system(cmd, { text = true, cwd = vim.fs.dirname(source) }, function(result)
    vim.schedule(function()
      coroutine.resume(co, result)
    end)
  end)
  local result = coroutine.yield()
  if result.code ~= 0 then
    notify_error("Compile thất bại:\n" .. vim.trim(result.stderr or ""))
    return abort
  end
  return output
end

local function pick_executable()
  return require("dap.utils").pick_file({ executables = true })
end

local function input_args()
  local co = coroutine.running()
  vim.ui.input({ prompt = "Tham số dòng lệnh: " }, function(input)
    vim.schedule(function()
      coroutine.resume(co, input)
    end)
  end)
  local input = coroutine.yield()
  if not input then
    return require("dap").ABORT
  end
  return require("dap.utils").splitstr(input)
end

local function pick_process()
  return require("dap.utils").pick_process()
end

-- terminal = "integrated": chương trình chạy trong panel console của Debug UI,
-- nhập được stdin (std::cin, scanf).
local function launch(config)
  return vim.tbl_extend("force", {
    type = "codelldb",
    request = "launch",
    cwd = "${workspaceFolder}",
    terminal = "integrated",
    stopOnEntry = false,
  }, config)
end

return {
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "codelldb" } },
  },
  {
    "mfussenegger/nvim-dap",
    dependencies = { "mason-org/mason.nvim" }, -- đưa codelldb vào PATH
    -- Dùng `opts` thay vì `config` để không ghi đè `config` của debugging.lua.
    opts = function()
      local dap = require("dap")
      local adapter = {
        type = "server",
        port = "${port}",
        executable = {
          command = "codelldb",
          args = { "--port", "${port}" },
          detached = not platform.is_windows,
        },
      }
      dap.adapters.codelldb = adapter
      dap.adapters.lldb = adapter -- tên type của extension CodeLLDB trong launch.json

      local configurations = {
        launch({
          name = "Compile & debug file hiện tại",
          program = build_current_file,
          cwd = "${fileDirname}",
        }),
        launch({
          name = "Debug executable có sẵn (CMake, Make...)",
          program = pick_executable,
        }),
        launch({
          name = "Debug executable có sẵn, kèm tham số",
          program = pick_executable,
          args = input_args,
        }),
        {
          name = "Attach vào process đang chạy",
          type = "codelldb",
          request = "attach",
          pid = pick_process,
        },
      }
      dap.configurations.cpp = configurations
      dap.configurations.c = configurations
    end,
  },
}
