-- TODO comments: todo-comments.nvim highlight keyword (TODO, FIX, HACK, WARN,
-- PERF, NOTE, TEST và alias mặc định như FIXME, BUG, XXX, INFO...) trong
-- comment (Treesitter xác định ngữ cảnh comment), icon ở sign column, tìm
-- toàn project bằng ripgrep qua fzf-lua hoặc quickfix native.
-- Màu lấy từ Diagnostic* của colorscheme (mặc định của plugin), không đổi
-- highlight diagnostics hay cấu hình signcolumn.
-- Highlight chỉ xử lý các dòng đang hiển thị trong window (w0..w$) và bỏ qua
-- dòng dài > 400 ký tự, nên không cần cơ chế riêng cho file lớn.

-- Buffer tiện ích không highlight. Plugin tự bỏ qua buftype đặc biệt trừ
-- quickfix; danh sách chung có sẵn qf, help, neo-tree, mason, lazy...
local function excluded_filetypes()
  return require("config.exclusions").filetypes
end

-- Vị trí nằm trong comment theo capture highlight Treesitter; buffer không có
-- Treesitter highlight thì chấp nhận (giống plugin fallback).
local function in_comment(buf, row, col)
  if not vim.treesitter.highlighter.active[buf] then
    return true
  end
  for _, c in ipairs(vim.treesitter.get_captures_at_pos(buf, row, col)) do
    if c.capture == "comment" or vim.startswith(c.capture, "comment.") then
      return true
    end
  end
  return false
end

-- jump_next/jump_prev của plugin không lọc được keyword trong string khi có
-- Treesitter (is_comment trả nil thay vì false), nên nhảy tiếp tới khi gặp
-- comment; hết TODO thì giữ nguyên vị trí ban đầu.
local function jump(direction)
  return function()
    local todo = require("todo-comments")
    local buf, win = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
    local origin = vim.api.nvim_win_get_cursor(win)
    for _ = 1, vim.api.nvim_buf_line_count(buf) do
      local before = vim.api.nvim_win_get_cursor(win)
      todo[direction]()
      local now = vim.api.nvim_win_get_cursor(win)
      if now[1] == before[1] and now[2] == before[2] then
        vim.api.nvim_win_set_cursor(win, origin)
        return
      end
      if in_comment(buf, now[1] - 1, now[2]) then
        return
      end
    end
  end
end

return {
  "folke/todo-comments.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  event = { "BufReadPost", "BufNewFile" },
  cmd = { "TodoQuickFix", "TodoFzfLua", "TodoLocList" },
  keys = {
    { "]o", jump("jump_next"), desc = "TODO comment tiếp theo" },
    { "[o", jump("jump_prev"), desc = "TODO comment trước đó" },
    -- Tích hợp fzf-lua chính thức của plugin (rg, theo cwd, bỏ qua gitignore).
    { "<leader>ft", "<Cmd>TodoFzfLua<CR>", desc = "Tìm TODO comments (fzf)" },
    { "<leader>st", "<Cmd>TodoQuickFix<CR>", desc = "TODO comments vào quickfix" },
  },
  opts = function()
    return {
      signs = true,
      highlight = {
        multiline = true,
        before = "",
        -- Nền chỉ phủ keyword, không tô phần nội dung comment.
        keyword = "bg",
        after = "",
        comments_only = true,
        exclude = excluded_filetypes(),
      },
    }
  end,
}
