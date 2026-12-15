-- basedpyright: dùng interpreter của .venv trong project (hoặc $VIRTUAL_ENV)
-- khi cấu hình chưa chỉ định python.pythonPath. pyproject.toml và
-- pyrightconfig.json của project vẫn được server ưu tiên.

local platform = require("config.platform")

local function venv_python(venv)
  local python = platform.is_windows and vim.fs.joinpath(venv, "Scripts", "python.exe")
    or vim.fs.joinpath(venv, "bin", "python")
  return vim.uv.fs_stat(python) and python or nil
end

---@type vim.lsp.Config
return {
  before_init = function(_, config)
    config.settings = config.settings or {}
    local python = config.settings.python or {}
    if python.pythonPath or not config.root_dir then
      return
    end
    local path = venv_python(vim.fs.joinpath(config.root_dir, ".venv"))
      or (vim.env.VIRTUAL_ENV and venv_python(vim.env.VIRTUAL_ENV))
    if path then
      python.pythonPath = path
      config.settings.python = python -- sửa tại chỗ: client đọc settings từ bảng này
    end
  end,
}
