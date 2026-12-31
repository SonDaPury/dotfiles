-- Tìm Python của project. Dùng chung bởi Debugging (plugins/tools/
-- debugging-python.lua) và Notebook (util/notebook.lua).

local platform = require("config.platform")

local M = {}

---@param venv string
---@return string? python
function M.venv_python(venv)
  local python = vim.fs.joinpath(venv, platform.is_windows and "Scripts/python.exe" or "bin/python")
  return vim.fn.executable(python) == 1 and python or nil
end

-- $VIRTUAL_ENV, rồi .venv/venv gần nhất tính từ `dir` đi lên.
---@param dir string
---@return string? python
function M.find_venv(dir)
  local active = vim.env.VIRTUAL_ENV
  local python = active and active ~= "" and M.venv_python(active)
  if python then
    return python
  end
  local venvs = vim.fs.find({ ".venv", "venv" }, { path = dir, upward = true, type = "directory", limit = math.huge })
  for _, venv in ipairs(venvs) do
    python = M.venv_python(venv)
    if python then
      return python
    end
  end
end

return M
