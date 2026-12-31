-- Formatter Registry: nguồn dữ liệu duy nhất cho Formatting (plugins/coding/
-- formatting.lua) và Mason (plugins/coding/mason.lua). Chỉ chứa dữ liệu, không
-- cài đặt, không đăng ký autocmd, không setup Conform.
--
-- Key là tên formatter của Conform (có thể khác tên package Mason). Thuộc tính:
--   enabled = false    -- không dùng, không cài (mặc định true)
--   mason = false      -- không cài qua Mason, vẫn dùng nếu có executable (mặc định true)
--   mason_package      -- tên package Mason (mặc định trùng key)
--   filetypes          -- các filetype dùng formatter này
--   priority           -- số nhỏ hơn được thử trước khi một filetype có nhiều
--                         ứng viên (mặc định 50); chỉ chạy ứng viên khả dụng đầu tiên
--   options            -- override cấu hình Conform của formatter (command, args,
--                         cwd, condition, timeout...) khi thật sự cần

---@class config.FormatterSpec
---@field enabled? boolean
---@field mason? boolean
---@field mason_package? string
---@field filetypes string[]
---@field priority? integer
---@field options? table

local prettier_filetypes = {
  "javascript",
  "typescript",
  "javascriptreact",
  "typescriptreact",
  "html",
  "css",
  "scss",
  "less",
  "json",
  "jsonc",
  "yaml",
  "markdown",
}

---@class config.Formatters
local M = {}

---@type table<string, config.FormatterSpec>
M.formatters = {
  -- Web: prettierd (daemon, nhanh) trước, prettier dự phòng.
  prettierd = { filetypes = prettier_filetypes, priority = 10 },
  prettier = { filetypes = prettier_filetypes, priority = 20 },

  -- --disable-correction: giữ nguyên whitespace trong text (mixed content,
  -- xml:space="preserve"); mặc định xmlformat gộp khoảng trắng. --selfclose:
  -- phần tử rỗng viết <x/> thay vì <x></x>.
  xmlformatter = {
    filetypes = { "xml" },
    options = { args = { "--selfclose", "--disable-correction", "-" } },
  },
  stylua = { filetypes = { "lua" } },
  ["clang-format"] = { filetypes = { "c", "cpp" } },
  -- Notebook (.ipynb) mở dưới dạng Python: báo tên .py để ruff không đọc stdin
  -- như JSON; có magic (%, !) thì bỏ qua vì đó không phải cú pháp Python.
  ruff_format = {
    mason_package = "ruff",
    filetypes = { "python" },
    options = {
      args = function(_, ctx)
        local name = ctx.filename:gsub("%.ipynb$", ".py")
        return { "format", "--force-exclude", "--stdin-filename", name, "-" }
      end,
      condition = function(_, ctx)
        return not ctx.filename:find("%.ipynb$") or not require("util.notebook").has_magic(ctx.buf)
      end,
    },
  },
  shfmt = { filetypes = { "sh", "bash" } },
  taplo = { filetypes = { "toml" } },
}

-- Filetype cần chạy nhiều formatter nối tiếp (khác mục đích, vd. sắp xếp rồi
-- format). Mặc định trống: mỗi lần format chỉ chạy một formatter.
---@type table<string, string[]>
M.sequential = {}

return M
