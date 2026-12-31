-- Hạ tầng cho Notebook (plugins/tools/notebook.lua): môi trường Python riêng của
-- Neovim, kernel theo venv của project, và cell `# %%`.

local python = require("util.python")

local M = {}

local data = vim.fs.joinpath(vim.fn.stdpath("data"), "jupyter")

-- Venv riêng chứa Python provider, jupytext và kernel dự phòng; không cài gì vào
-- Python hệ thống hay project.
M.env = vim.fs.joinpath(data, "env")
-- Kernelspec sinh ra cho venv của từng project (thêm vào $JUPYTER_PATH).
M.kernel_path = vim.fs.joinpath(data, "share")

local packages = { "pynvim", "jupyter_client", "nbformat", "jupytext", "ipykernel", "pillow" }

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "Notebook" })
end

---@return string? python
function M.host_python()
  return python.venv_python(M.env)
end

-- Tạo/cập nhật môi trường (build của molten-nvim; chạy lại: :Lazy build molten-nvim).
function M.install()
  local function run(cmd)
    local result = vim.system(cmd, { text = true }):wait()
    if result.code ~= 0 then
      error(table.concat(cmd, " ") .. "\n" .. vim.trim(result.stderr or ""))
    end
  end
  local uv = vim.fn.executable("uv") == 1
  if not M.host_python() then
    local system = vim.fn.exepath("python3")
    system = system ~= "" and system or vim.fn.exepath("python")
    if uv then
      run({ "uv", "venv", "--no-project", M.env })
    elseif system ~= "" then
      run({ system, "-m", "venv", M.env })
    else
      error("Notebook: cần uv hoặc python3 để tạo môi trường")
    end
  end
  local host = assert(M.host_python(), "Notebook: không tạo được " .. M.env)
  local pip = uv and { "uv", "pip", "install", "--python", host } or { host, "-m", "pip", "install" }
  run(vim.list_extend(vim.list_extend(pip, { "--upgrade" }), packages))
  -- Molten ghi connection file vào đây nhưng không tự tạo thư mục.
  run({
    host,
    "-c",
    "import os; from jupyter_core.paths import jupyter_data_dir as d; os.makedirs(d() + '/runtime', 0o700, exist_ok=True)",
  })
  vim.g.python3_host_prog = host
end

-- Magic của IPython (%time, !pip...) ở đầu dòng.
---@param buf integer
function M.has_magic(buf)
  return vim.iter(vim.api.nvim_buf_get_lines(buf, 0, -1, false)):any(function(line)
    return line:find("^%s*%%[%%%a]") ~= nil or line:find("^%s*!") ~= nil
  end)
end

---@return boolean
function M.has_kernel()
  -- Hàm remote plugin được nạp khi gọi lần đầu nên exists() không dùng được.
  local ok, kernels = pcall(vim.fn.MoltenRunningKernels, true)
  return ok and #kernels > 0
end

-- Kernelspec trỏ tới Python của venv; trả về tên kernel.
local function write_kernelspec(venv_python)
  local venv = vim.fs.dirname(vim.fs.dirname(venv_python))
  local project = vim.fs.basename(vim.fs.dirname(venv))
  local name = ("nvim-%s-%s"):format(project:lower():gsub("[^%w._-]", "-"), vim.fn.sha256(venv):sub(1, 8))
  local dir = vim.fs.joinpath(M.kernel_path, "kernels", name)
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({
    vim.json.encode({
      argv = { venv_python, "-m", "ipykernel_launcher", "-f", "{connection_file}" },
      display_name = ("Python (%s)"):format(project),
      language = "python",
    }),
  }, vim.fs.joinpath(dir, "kernel.json"))
  return name
end

-- Buffer có kernel đang khởi động -> extmark của các cell chờ chạy. Molten làm mất
-- output của code gửi trước khi kernel sẵn sàng.
---@type table<integer, integer[]>
local starting = {}
local ns = vim.api.nvim_create_namespace("notebook_waiting")

-- Bật kernel cho buffer: Python của venv project, không có thì kernel dự phòng.
-- Ngôn ngữ khác Python: để Molten hỏi. Trả về true nếu kernel đã được bật.
---@return boolean
function M.start_kernel()
  if M.has_kernel() then
    return true
  end
  if not M.host_python() or vim.fn.exists(":MoltenInit") ~= 2 then
    notify(
      "Môi trường Jupyter chưa sẵn sàng, chạy :Lazy build molten-nvim rồi mở lại Neovim",
      vim.log.levels.ERROR
    )
    return false
  end
  if vim.bo.filetype ~= "python" then
    vim.cmd("MoltenInit")
    return M.has_kernel()
  end
  local file = vim.api.nvim_buf_get_name(0)
  local venv_python = python.find_venv(file ~= "" and vim.fs.dirname(file) or vim.fn.getcwd())
  local kernel = "python3"
  if venv_python then
    local check = "import importlib.util, sys; sys.exit(importlib.util.find_spec('ipykernel') is None)"
    if vim.system({ venv_python, "-c", check }):wait().code ~= 0 then
      local install = vim.fn.executable("uv") == 1 and "uv pip install --python " .. venv_python .. " ipykernel"
        or venv_python .. " -m pip install ipykernel"
      notify("Venv của project chưa có ipykernel. Cài bằng:\n" .. install, vim.log.levels.ERROR)
      return false
    end
    kernel = write_kernelspec(venv_python)
  else
    notify("Không thấy venv của project, dùng Python riêng của Neovim", vim.log.levels.WARN)
  end
  starting[vim.api.nvim_get_current_buf()] = {}
  vim.cmd.MoltenInit(kernel)
  local ok = M.has_kernel()
  if not ok then
    starting[vim.api.nvim_get_current_buf()] = nil
  end
  return ok
end

function M.restart_kernel()
  if M.has_kernel() then
    starting[vim.api.nvim_get_current_buf()] = {}
    vim.cmd("MoltenRestart!")
  end
end

-- Gọi khi kernel sẵn sàng (User MoltenKernelReady): chạy các cell đang chờ.
function M.on_kernel_ready()
  local buf = vim.api.nvim_get_current_buf()
  local waiting = starting[buf] or {}
  starting[buf] = nil
  for _, mark in ipairs(waiting) do
    local pos = vim.api.nvim_buf_get_extmark_by_id(buf, ns, mark, { details = true })
    vim.api.nvim_buf_del_extmark(buf, ns, mark)
    if pos[1] then
      vim.fn.MoltenEvaluateRange(pos[1] + 1, pos[3].end_row + 1)
    end
  end
end

---@class util.notebook.Cell
---@field marker integer dòng `# %%` (0 nếu là phần trước marker đầu tiên)
---@field first integer dòng nội dung đầu, bỏ dòng trống
---@field last integer dòng nội dung cuối, bỏ dòng trống (< first nếu cell rỗng)
---@field stop integer dòng cuối của cell, gồm cả dòng trống
---@field code boolean

---@return util.notebook.Cell[]
function M.cells()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local cells = {}
  local current = { marker = 0, code = true }
  local function close(stop)
    local first, last = current.marker + 1, stop
    while first <= last and not lines[first]:find("%S") do
      first = first + 1
    end
    while last >= first and not lines[last]:find("%S") do
      last = last - 1
    end
    current.first, current.last, current.stop = first, last, stop
    if current.marker > 0 or first <= last then
      cells[#cells + 1] = current
    end
  end
  local start = 1
  -- Header YAML của jupytext (# --- ... # ---) không thuộc cell nào.
  if lines[1] == "# ---" then
    for i = 2, #lines do
      if lines[i] == "# ---" then
        start = i + 1
        current.marker = i
        current.header = true
        break
      end
    end
  end
  for i = start, #lines do
    if lines[i]:find("^# %%%%") then
      if not current.header then
        close(i - 1)
      end
      local tag = lines[i]:match("%[(%a+)%]")
      current = { marker = i, code = tag ~= "markdown" and tag ~= "md" and tag ~= "raw" }
    end
  end
  if not current.header then
    close(#lines)
  end
  return cells
end

---@return integer? index của cell chứa cursor
function M.current(cells)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  for i, cell in ipairs(cells) do
    if row >= cell.marker and row <= cell.stop then
      return i
    end
  end
end

---@param cells util.notebook.Cell[]
function M.run(cells)
  cells = vim.tbl_filter(function(cell)
    return cell.code and cell.first <= cell.last
  end, cells)
  if #cells == 0 then
    notify("Không có cell code để chạy", vim.log.levels.WARN)
    return
  end
  if not M.start_kernel() then
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  for _, cell in ipairs(cells) do
    if starting[buf] then
      local mark = vim.api.nvim_buf_set_extmark(buf, ns, cell.first - 1, 0, { end_row = cell.last - 1, end_col = 0 })
      table.insert(starting[buf], mark)
    else
      vim.fn.MoltenEvaluateRange(cell.first, cell.last)
    end
  end
end

-- Notebook trống, tương thích Jupyter.
---@param path string
function M.create(path)
  path = vim.fs.abspath(vim.fn.expand(path))
  path = path:find("%.ipynb$") and path or path .. ".ipynb"
  if not vim.uv.fs_stat(path) then
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    vim.fn.writefile({
      '{"cells": [{"cell_type": "code", "execution_count": null, "metadata": {}, "outputs": [], "source": []}],',
      ' "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"}},',
      ' "nbformat": 4, "nbformat_minor": 4}',
    }, path)
  end
  vim.cmd.edit(vim.fn.fnameescape(path))
end

return M
