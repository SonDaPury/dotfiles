-- Terminal trong Neovim: toggleterm.nvim (ngang, dọc, nổi, nhiều terminal).
-- Thêm số trước phím để chọn terminal: 2<C-\>, 2<leader>tf, 2<leader>ts...
-- Không có số thì dùng terminal đang mở, hoặc terminal dùng gần nhất.
--
-- Phím trong Terminal mode chỉ gán cho buffer của toggleterm (on_create), không
-- đụng tới terminal của AI agent (sidekick) hay của picker. <C-h/j/k/l> không
-- gán ở đây vì shell cần <C-l>, <C-k>: bấm <Esc><Esc> trước rồi mới chuyển split.

local ESC_TIMEOUT = 250 -- ms tối đa giữa hai lần bấm <Esc>

---@return Terminal
local function target()
  local terms = require("toggleterm.terminal")
  if vim.v.count > 0 then
    return (terms.get_or_create_term(vim.v.count))
  end
  local all = terms.get_all()
  for _, term in ipairs(all) do
    if term:is_open() then
      return term
    end
  end
  return terms.get_last_focused() or all[1] or (terms.get_or_create_term(1))
end

-- Mở terminal theo kiểu cửa sổ cho trước. Đang mở đúng kiểu đó thì đóng, đang
-- mở kiểu khác thì chuyển kiểu (shell vẫn giữ nguyên).
local function toggle(direction)
  return function()
    local term = target()
    if term:is_open() then
      local same = term.direction == direction
      term:close()
      if same then
        return
      end
    end
    term:open(nil, direction)
  end
end

-- Gửi dòng hiện tại / vùng chọn rồi trả focus về code. Không dùng hàm gửi có sẵn
-- của plugin: nó bỏ thụt đầu dòng (hỏng Python).
local function send()
  local term = target()
  local lines
  if vim.api.nvim_get_mode().mode:match("^[vV\22]") then
    lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
    vim.cmd("normal! \27") -- thoát Visual mode
  else
    lines = { vim.trim(vim.api.nvim_get_current_line()) }
  end

  local win = vim.api.nvim_get_current_win()
  if not term:is_open() then
    term:open()
  end
  term:send(lines, false)
  -- Terminal nổi tự đóng khi mất focus nên giữ focus ở đó để xem kết quả.
  if term:is_float() then
    return
  end
  vim.api.nvim_set_current_win(win)
  -- Plugin hẹn startinsert khi vào terminal; hủy để code vẫn ở Normal mode.
  vim.schedule(function()
    vim.cmd("stopinsert")
  end)
end

-- <Esc> đầu tiên được gửi ngay cho chương trình (lazygit, vi mode của fish...),
-- không phải chờ 'timeoutlen' như khi map thẳng <Esc><Esc>.
local function set_terminal_keymaps(term)
  local last_esc = 0
  vim.keymap.set("t", "<Esc>", function()
    local now = vim.uv.now()
    local double = now - last_esc < ESC_TIMEOUT
    last_esc = double and 0 or now
    return double and "<C-\\><C-n>" or "<Esc>"
  end, { buffer = term.bufnr, expr = true, desc = "Gửi Esc; bấm hai lần để về Normal mode" })
  vim.keymap.set("t", "<C-\\>", "<Cmd>ToggleTerm<CR>", { buffer = term.bufnr, desc = "Ẩn terminal" })
end

return {
  {
    "akinsho/toggleterm.nvim",
    cmd = { "ToggleTerm", "TermExec", "TermNew", "TermSelect" },
    keys = {
      { "<C-\\>", '<Cmd>execute v:count . "ToggleTerm"<CR>', desc = "Bật/tắt terminal" },
      { "<leader>tf", toggle("float"), desc = "Terminal nổi" },
      { "<leader>th", toggle("horizontal"), desc = "Terminal ngang bên dưới" },
      { "<leader>tv", toggle("vertical"), desc = "Terminal dọc bên phải" },
      { "<leader>ts", send, mode = { "n", "x" }, desc = "Gửi dòng / vùng chọn vào terminal" },
      { "<leader>tl", "<Cmd>TermSelect<CR>", desc = "Chọn terminal đang mở" },
    },
    opts = {
      direction = "horizontal",
      size = function(term)
        return term.direction == "vertical" and math.floor(vim.o.columns * 0.4) or 15
      end,
      float_opts = { border = "rounded" },
      shade_terminals = false, -- giữ màu nền của colorscheme
      persist_mode = false, -- luôn vào thẳng Terminal mode để gõ
      on_create = set_terminal_keymaps,
    },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>t", group = "Terminal", mode = { "n", "x" } } } },
  },
}
