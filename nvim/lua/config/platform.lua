-- Nhận diện hệ điều hành, dùng chung cho các module cần xử lý khác biệt.

local uname = vim.uv.os_uname()

local M = {}

M.is_windows = vim.fn.has("win32") == 1
M.is_mac = vim.fn.has("mac") == 1
M.is_wsl = vim.fn.has("wsl") == 1
M.is_linux = not M.is_mac and not M.is_windows and uname.sysname == "Linux"

return M
