-- Exclusions dùng chung cho Formatting và Linting (format/lint/fix tự động khi
-- lưu, mở file). Chỉ chứa dữ liệu. Thao tác thủ công vẫn chạy được trên các file
-- sinh tự động; buffer tiện ích thì không.

---@class config.Exclusions
local M = {}

-- Filetype của buffer tiện ích (explorer, picker, popup...).
M.filetypes = {
  "neo-tree",
  "neo-tree-popup",
  "Outline",
  "mason",
  "lazy",
  "fzf",
  "qf",
  "help",
  "man",
  "checkhealth",
  "mininotify",
  "which_key",
  "dropbar_menu",
  "grug-far",
  "dap-repl",
  "dap-float",
  "dapui_scopes",
  "dapui_breakpoints",
  "dapui_stacks",
  "dapui_watches",
  "dapui_console",
  "dapui_hover",
}

-- Pattern Lua khớp với đường dẫn (đã chuẩn hóa dấu /) của file sinh tự động
-- hoặc phụ thuộc. Giữ ở mức rõ ràng: không loại trừ cả dist/ hay build/.
M.paths = {
  "/node_modules/",
  "%.min%.[%w]+$",
  "/vendor/",
}

---@param path string
---@return boolean
function M.is_excluded_path(path)
  path = vim.fs.normalize(path)
  for _, pattern in ipairs(M.paths) do
    if path:find(pattern) then
      return true
    end
  end
  return false
end

return M
