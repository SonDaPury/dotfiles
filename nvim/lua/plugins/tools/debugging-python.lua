-- Debugging Python với debugpy, adapter cài qua Mason.
-- Phím tắt và giao diện nằm ở debugging.lua; file này chỉ khai báo adapter và
-- cấu hình launch/attach. Project có .vscode/launch.json (type "debugpy" hoặc
-- "python") thì các cấu hình trong đó cũng hiện trong danh sách chọn của <F5>.

local platform = require("config.platform")

local function notify_error(message)
  vim.notify(message, vim.log.levels.ERROR, { title = "Debug Python" })
end

local function venv_python(venv)
  local python = vim.fs.joinpath(venv, platform.is_windows and "Scripts/python.exe" or "bin/python")
  return vim.fn.executable(python) == 1 and python or nil
end

-- Python chạy chương trình: $VIRTUAL_ENV, rồi .venv/venv gần nhất tính từ `dir`
-- đi lên, cuối cùng là Python trong PATH. Không cần cài debugpy vào venv: adapter
-- của Mason tự đưa debugpy của nó vào chương trình.
local function find_python(dir)
  local active = vim.env.VIRTUAL_ENV
  local python = active and active ~= "" and venv_python(active)
  if python then
    return python
  end
  for _, venv in
    ipairs(vim.fs.find({ ".venv", "venv" }, { path = dir, upward = true, type = "directory", limit = math.huge }))
  do
    python = venv_python(venv)
    if python then
      return python
    end
  end
  python = vim.fn.exepath("python3")
  return python ~= "" and python or vim.fn.exepath("python")
end

-- Điền `python` cho mọi cấu hình launch chưa chỉ định, kể cả từ launch.json.
local function enrich_config(config, on_config)
  if config.request == "launch" and not config.python and not config.pythonPath then
    local file = vim.api.nvim_buf_get_name(0)
    local python = find_python(file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd())
    if python ~= "" then
      config = vim.tbl_extend("force", config, { python = { python } })
    end
  end
  on_config(config)
end

local function adapter(callback, config)
  if config.request == "attach" and config.connect then
    -- Chương trình đã mở cổng bằng `python -m debugpy --listen`: nối thẳng vào.
    callback({
      type = "server",
      host = config.connect.host or "127.0.0.1",
      port = tonumber(config.connect.port),
    })
    return
  end
  callback({
    type = "executable",
    command = vim.fn.exepath("debugpy-adapter"), -- đường dẫn đủ .cmd trên Windows
    enrich_config = enrich_config,
    options = { source_filetype = "python" },
  })
end

-- nvim-dap gọi các hàm trong cấu hình bên trong coroutine nên chờ được input.
-- Trả về nil khi người dùng hủy.
local function input(opts)
  local co = coroutine.running()
  vim.ui.input(opts, function(value)
    vim.schedule(function()
      coroutine.resume(co, value)
    end)
  end)
  return coroutine.yield()
end

local function current_file()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    notify_error("Buffer hiện tại chưa được lưu thành file")
    return require("dap").ABORT
  end
  vim.cmd("silent update") -- chạy đúng nội dung đang thấy trong buffer
  return file
end

local function input_args()
  local args = input({ prompt = "Tham số dòng lệnh: " })
  return args and require("dap.utils").splitstr(args) or require("dap").ABORT
end

local function input_module()
  local module = vim.trim(input({ prompt = "Module (python -m): " }) or "")
  return module ~= "" and module or require("dap").ABORT
end

local function input_address()
  local address = input({ prompt = "Địa chỉ debugpy (host:port): ", default = "127.0.0.1:5678" })
  if not address then
    return require("dap").ABORT
  end
  local host, port = vim.trim(address):match("^(.+):(%d+)$")
  if not host then
    notify_error("Địa chỉ không hợp lệ, cần dạng host:port")
    return require("dap").ABORT
  end
  return { host = host, port = tonumber(port) }
end

-- console = "integratedTerminal": chương trình chạy trong panel console của
-- Debug UI, nhập được stdin (input()).
local function launch(config)
  return vim.tbl_extend("force", {
    type = "debugpy",
    request = "launch",
    cwd = "${workspaceFolder}",
    console = "integratedTerminal",
  }, config)
end

return {
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "debugpy" } },
  },
  {
    "mfussenegger/nvim-dap",
    dependencies = { "mason-org/mason.nvim" }, -- đưa debugpy-adapter vào PATH
    -- Dùng `opts` thay vì `config` để không ghi đè `config` của debugging.lua.
    opts = function()
      local dap = require("dap")
      dap.adapters.debugpy = adapter
      dap.adapters.python = adapter -- tên type cũ trong launch.json

      dap.configurations.python = {
        launch({ name = "Debug file hiện tại", program = current_file }),
        launch({ name = "Debug file hiện tại, kèm tham số", program = current_file, args = input_args }),
        launch({ name = "Debug module (python -m)", module = input_module }),
        {
          name = "Attach vào debugpy đang chạy (host:port)",
          type = "debugpy",
          request = "attach",
          connect = input_address,
        },
      }
    end,
  },
}
