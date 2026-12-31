-- Linter Registry: nguồn dữ liệu duy nhất cho external linters (nvim-lint) và
-- Mason. Chỉ chứa cấu hình: không đăng ký autocmd, không chạy lint.
-- ESLint KHÔNG khai báo ở đây: dùng ESLint Language Server (config/servers.lua).
--
-- Key là tên linter của nvim-lint (có thể khác tên package Mason). Thuộc tính:
--   enabled = false    -- không dùng, không cài (mặc định true)
--   mason = false      -- không cài qua Mason, vẫn dùng nếu có executable (mặc định true)
--   mason_package      -- tên package Mason (mặc định trùng key)
--   filetypes          -- filetype dùng linter này
--   condition          -- fun(ctx): boolean, ctx = { buf, filename, dirname };
--                         false thì không chạy (vd. project không có config)
--   options            -- ghi đè trường của linter nvim-lint (cmd, args, parser...);
--                         linter không có sẵn trong nvim-lint khai báo đầy đủ ở đây

---@class config.LinterContext
---@field buf integer
---@field filename string
---@field dirname string

---@class config.LinterSpec
---@field enabled? boolean
---@field mason? boolean
---@field mason_package? string
---@field filetypes string[]
---@field condition? fun(ctx: config.LinterContext): boolean
---@field options? table

local platform = require("config.platform")

-- Executable trong node_modules/.bin gần nhất (tính từ file đang lint).
local function node_bin(name)
  return function()
    local exe = platform.is_windows and name .. ".cmd" or name
    local dir = vim.fs.root(0, "node_modules")
    local path = dir and vim.fs.joinpath(dir, "node_modules", ".bin", exe)
    return path and vim.fn.executable(path) == 1 and path or name
  end
end

-- Ruff trong virtualenv .venv của project, nếu có.
local function venv_ruff()
  local dir = vim.fs.root(0, ".venv")
  if dir then
    local path = platform.is_windows and vim.fs.joinpath(dir, ".venv", "Scripts", "ruff.exe")
      or vim.fs.joinpath(dir, ".venv", "bin", "ruff")
    if vim.fn.executable(path) == 1 then
      return path
    end
  end
  return "ruff"
end

local stylelint_configs = {
  ".stylelintrc",
  ".stylelintrc.json",
  ".stylelintrc.yaml",
  ".stylelintrc.yml",
  ".stylelintrc.js",
  ".stylelintrc.cjs",
  ".stylelintrc.mjs",
  "stylelint.config.js",
  "stylelint.config.cjs",
  "stylelint.config.mjs",
}

-- Có config Stylelint (file riêng hoặc khóa "stylelint" trong package.json).
local function has_stylelint_config(ctx)
  if vim.fs.root(ctx.buf, stylelint_configs) then
    return true
  end
  local pkg_dir = vim.fs.root(ctx.buf, "package.json")
  if not pkg_dir then
    return false
  end
  local ok, pkg = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(vim.fs.joinpath(pkg_dir, "package.json")), "\n"))
  end)
  return ok and type(pkg) == "table" and pkg.stylelint ~= nil
end

-- Taplo không có sẵn trong nvim-lint. `taplo lint -` in lỗi dạng codespan ra
-- stderr:
--   error: conflicting keys
--     ┌─ -:4:2
--   4 │ [t]
--     │  ^ duplicate key
local function parse_taplo(output)
  local diagnostics = {}
  local current
  local function flush()
    if current and current.lnum then
      local message = current.title
      if #current.labels > 0 then
        message = message .. ": " .. table.concat(current.labels, "; ")
      end
      table.insert(diagnostics, {
        lnum = current.lnum,
        col = current.col,
        message = message,
        severity = current.severity,
        source = "taplo",
      })
    end
    current = nil
  end
  for line in vim.gsplit(output, "\n", { plain = true }) do
    local level, title = line:match("^(%a+): (.+)$")
    if level == "error" or level == "warning" then
      flush()
      current = {
        title = title,
        labels = {},
        severity = level == "error" and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN,
      }
    elseif current then
      local lnum, col = line:match("┌─ .-:(%d+):(%d+)%s*$")
      if lnum then
        current.lnum = tonumber(lnum) - 1
        current.col = tonumber(col) - 1
      else
        -- Nhãn chính đánh dấu bằng ^ (kể cả nhãn nhiều dòng: "│ ╰^ expected value").
        local label = line:match("^%s+│.-%^+%s+(%S.*)$")
        if label then
          table.insert(current.labels, vim.trim(label))
        end
      end
    end
  end
  flush()
  return diagnostics
end

-- markdownlint-cli2 (stderr), có hoặc không có cột:
--   stdin:1:1 error MD018/no-missing-space-atx No space after hash [Context: "#x"]
local function parse_markdownlint(output)
  local diagnostics = {}
  for line in vim.gsplit(output, "\n", { plain = true }) do
    local lnum, col, level, rule, message = line:match("^stdin:(%d+):?(%d*) (%a+) (%S+) (.+)$")
    if lnum then
      table.insert(diagnostics, {
        lnum = tonumber(lnum) - 1,
        col = col ~= "" and tonumber(col) - 1 or 0,
        message = message,
        code = rule:match("^[^/]+"),
        severity = level == "error" and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN,
        source = "markdownlint",
      })
    end
  end
  return diagnostics
end

---@class config.Linters
local M = {}

---@type table<string, config.LinterSpec>
M.linters = {
  -- CSS LSP lo lỗi cú pháp; Stylelint chỉ chạy khi project có config.
  stylelint = {
    filetypes = { "css", "scss", "less" },
    condition = has_stylelint_config,
    options = { cmd = node_bin("stylelint") },
  },
  yamllint = { filetypes = { "yaml" } },
  -- BasedPyright lo type checking; Ruff lo convention / bad practice.
  ruff = {
    filetypes = { "python" },
    options = {
      cmd = venv_ruff,
      -- Như bản gốc của nvim-lint, trừ tên file: notebook (.ipynb) mở dưới dạng
      -- Python nên báo tên .py, nếu không ruff đọc stdin như JSON.
      args = {
        "check",
        "--force-exclude",
        "--quiet",
        "--stdin-filename",
        function()
          return (vim.api.nvim_buf_get_name(0):gsub("%.ipynb$", ".py"))
        end,
        "--no-fix",
        "--output-format",
        "json",
        "-",
      },
    },
  },
  -- Parser riêng: parser có sẵn đưa cả mức lỗi vào message và mất mã rule.
  ["markdownlint-cli2"] = {
    filetypes = { "markdown" },
    options = { parser = parse_markdownlint },
  },
  -- Bản gốc của nvim-lint truyền tên file khi file tồn tại (shellcheck khi đó
  -- đọc đĩa, bỏ stdin): buffer chưa lưu thì dùng stdin để lint đúng nội dung.
  shellcheck = {
    filetypes = { "sh", "bash" },
    options = {
      args = {
        "--format",
        "json1",
        function()
          local name = vim.api.nvim_buf_get_name(0)
          if vim.bo.modified or vim.bo.buftype ~= "" or vim.fn.filereadable(name) == 0 then
            return "-"
          end
          return vim.fn.fnamemodify(name, ":p")
        end,
      },
    },
  },
  hadolint = { filetypes = { "dockerfile" } },
  taplo = {
    filetypes = { "toml" },
    options = {
      cmd = "taplo",
      stdin = true,
      args = { "lint", "--colors", "never", "-" },
      stream = "stderr",
      ignore_exitcode = true,
      parser = parse_taplo,
    },
  },
}

return M
