-- Native Neovim keymaps. Plugin keymaps belong in their plugin module.

local map = vim.keymap.set

vim.g.mapleader = " "

-- File management ------------------------------------------------------------

-- Save; prompt for a name when the buffer has none (e.g. created by <C-n>).
local function save()
  if vim.api.nvim_buf_get_name(0) ~= "" then
    vim.cmd("write")
    return
  end
  vim.ui.input({ prompt = "Lưu thành: ", completion = "file" }, function(name)
    if name and name ~= "" then
      vim.cmd.write(vim.fn.fnameescape(name))
    end
  end)
end

map({ "n", "i" }, "<C-s>", save, { desc = "Lưu file" })
map("n", "<C-n>", "<Cmd>tabnew<CR>", { desc = "Tạo file mới trong tab mới" })

-- Editing & clipboard --------------------------------------------------------
-- Deleting/changing a character or text goes to the black hole register so the
-- yanked text and clipboard are kept. d/y/p/r keep their native behaviour.

map({ "n", "x" }, "x", '"_x', { desc = "Xóa ký tự (không ghi register)" })
map({ "n", "x" }, "X", '"_X', { desc = "Xóa ký tự trước con trỏ (không ghi register)" })
map({ "n", "x" }, "c", '"_c', { desc = "Thay đổi (không ghi register)" })
map({ "n", "x" }, "C", '"_C', { desc = "Thay đổi đến cuối dòng (không ghi register)" })
map({ "n", "x" }, "s", '"_s', { desc = "Thay thế ký tự (không ghi register)" })
map({ "n", "x" }, "S", '"_S', { desc = "Thay thế cả dòng (không ghi register)" })

-- Window management ----------------------------------------------------------

map("n", "ss", "<Cmd>split<CR>", { desc = "Chia cửa sổ ngang" })
map("n", "sv", "<Cmd>vsplit<CR>", { desc = "Chia cửa sổ dọc" })

-- Mode switching -------------------------------------------------------------

map("i", "jj", "<Esc>", { desc = "Thoát Insert mode" })

-- Indentation (uses the buffer's shiftwidth) ---------------------------------

map("x", "<Tab>", ">gv", { desc = "Tăng thụt lề, giữ vùng chọn" })
map("x", "<S-Tab>", "<gv", { desc = "Giảm thụt lề, giữ vùng chọn" })
-- Keep Neovim's default snippet jump (vim.snippet) when a snippet is active.
map("i", "<Tab>", function()
  return vim.snippet.active({ direction = 1 }) and "<Cmd>lua vim.snippet.jump(1)<CR>" or "<C-t>"
end, { expr = true, desc = "Tăng thụt lề dòng hiện tại" })
map("i", "<S-Tab>", function()
  return vim.snippet.active({ direction = -1 }) and "<Cmd>lua vim.snippet.jump(-1)<CR>" or "<C-d>"
end, { expr = true, desc = "Giảm thụt lề dòng hiện tại" })

-- Search ---------------------------------------------------------------------

-- Keep native <CR> where it has a meaning (quickfix/location list, cmdwin).
map("n", "<CR>", function()
  if vim.bo.buftype == "quickfix" or vim.fn.getcmdwintype() ~= "" then
    return "<CR>"
  end
  return "<Cmd>nohlsearch<CR>"
end, { expr = true, desc = "Xóa highlight tìm kiếm" })

-- Diagnostics ----------------------------------------------------------------
-- [d / ]d (jump) and <C-w>d (float) are Neovim defaults, not redefined here.

local diagnostics = require("core.diagnostics")

map("n", "<leader>cd", function()
  vim.diagnostic.open_float({ scope = "line" })
end, { desc = "Xem diagnostics của dòng hiện tại" })
map("n", "<leader>cl", function()
  vim.diagnostic.setloclist({ open = true })
end, { desc = "Đưa diagnostics của buffer vào location list" })
map("n", "<leader>ud", diagnostics.toggle, { desc = "Bật/tắt diagnostics" })
map("n", "<leader>ut", diagnostics.toggle_virtual_text, { desc = "Bật/tắt virtual text của diagnostics" })
map("n", "<leader>uv", diagnostics.toggle_virtual_lines, { desc = "Bật/tắt virtual lines của diagnostics" })

-- Navigation -----------------------------------------------------------------

map("i", "<M-h>", "<Left>", { desc = "Di chuyển con trỏ sang trái" })
map("i", "<M-j>", "<Down>", { desc = "Di chuyển con trỏ xuống" })
map("i", "<M-k>", "<Up>", { desc = "Di chuyển con trỏ lên" })
map("i", "<M-l>", "<Right>", { desc = "Di chuyển con trỏ sang phải" })

map("n", "<M-j>", function()
  local target = math.min(vim.fn.line(".") + vim.v.count1, vim.fn.line("$"))
  if target > vim.fn.line(".") then
    vim.cmd.move(target)
  end
end, { desc = "Di chuyển dòng xuống" })

map("n", "<M-k>", function()
  local line = vim.fn.line(".")
  if line > 1 then
    vim.cmd.move(math.max(line - vim.v.count1 - 1, 0))
  end
end, { desc = "Di chuyển dòng lên" })

-- '< and '> are not updated until Visual mode ends, so use "v" and ".".
local function visual_lines()
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  return math.min(a, b), math.max(a, b)
end

map("x", "<M-j>", function()
  local _, last = visual_lines()
  local target = math.min(last + vim.v.count1, vim.fn.line("$"))
  if target == last then
    return ""
  end
  return (":<C-u>'<,'>move %d<CR>gv"):format(target)
end, { expr = true, silent = true, desc = "Di chuyển vùng chọn xuống" })

map("x", "<M-k>", function()
  local first = visual_lines()
  if first == 1 then
    return ""
  end
  return (":<C-u>'<,'>move %d<CR>gv"):format(math.max(first - vim.v.count1 - 1, 0))
end, { expr = true, silent = true, desc = "Di chuyển vùng chọn lên" })

-- Multi-cursor ---------------------------------------------------------------
-- Built on Neovim's native multicursor (:h multicursor): extra cursors are
-- extmarks in the "nvim.multicursor" namespace. The primary cursor holds the
-- latest occurrence (selected in Visual mode, cursor at its start); earlier
-- occurrences become extra cursors at their start.
-- Selections are made by feeding keys (not via :normal or the API) so Neovim
-- records them as a user action and replays them at every cursor.

local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")

---@class MCState
---@field pattern? string search pattern of the occurrences (Ctrl+D)
---@field text? string text of one occurrence
---@field cur? integer[] {row, col} (0-based) of the occurrence held by the primary
---@field stack { id: integer, pos: integer[], occurrence: boolean }[] added cursors, newest last

---@type table<integer, MCState>
local mc_state = {}

local function mc_get(buf)
  mc_state[buf] = mc_state[buf] or { stack = {} }
  return mc_state[buf]
end

local function mc_reset(buf)
  mc_state[buf] = nil
end

local function mc_cursors(buf)
  return vim.api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, {})
end

local function mc_active(buf)
  return #mc_cursors(buf) > 0
end

local function mc_has_cursor(buf, row, col)
  return #vim.api.nvim_buf_get_extmarks(buf, mc_ns, { row, col }, { row, col }, {}) > 0
end

local function mc_add(buf, row, col, occurrence)
  local id = vim.api.nvim_buf_set_extmark(buf, mc_ns, row, col, {})
  table.insert(mc_get(buf).stack, { id = id, pos = { row, col }, occurrence = occurrence })
end

local function is_visual()
  local m = vim.fn.mode()
  return m == "v" or m == "V" or m == "\22"
end

-- Text of the current Visual selection.
local function visual_text()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  return table.concat(lines, "\n")
end

local function literal(text)
  return (vim.fn.escape(text, [[\]]):gsub("\n", [[\n]]))
end

-- Start {row, col} (0-based) of every match of pattern, in buffer order.
local function find_all(pattern)
  local view = vim.fn.winsaveview()
  local matches = {}
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  local flags = "cW"
  while true do
    local pos = vim.fn.searchpos(pattern, flags)
    if pos[1] == 0 then
      break
    end
    table.insert(matches, { pos[1] - 1, pos[2] - 1 })
    flags = "W"
  end
  vim.fn.winrestview(view)
  return matches
end

-- Keys selecting `text` charwise from the cursor, leaving the cursor at its start.
local function selection_keys(text)
  local lines = vim.split(text, "\n", { plain = true })
  local function times(n, key)
    return n > 0 and (n .. key) or ""
  end
  if #lines == 1 then
    return "v" .. times(vim.fn.strchars(text) - 1, "l") .. "o"
  end
  local last = lines[#lines]
  if last == "" then
    return "v" .. times(#lines - 2, "j") .. "$o"
  end
  return "v" .. times(#lines - 1, "j") .. "0" .. times(vim.fn.strchars(last) - 1, "l") .. "o"
end

-- Select `text` starting at {row, col}; also selects it at every extra cursor.
local function select_match(text, row, col)
  -- Leave Visual mode with a fed <Esc> (not :normal) so every cursor leaves it too.
  local prefix = is_visual() and vim.keycode("<Esc>") or ""
  vim.api.nvim_win_set_cursor(0, { row + 1, col })
  vim.api.nvim_feedkeys(prefix .. selection_keys(text), "in", false)
end

-- Re-create the extra cursors so their selection is rebuilt from scratch.
-- Needed when the primary changes occurrence without adding a cursor
-- (skip, undo); otherwise the cursors keep a stale Visual area.
local function mc_refresh(buf)
  local st = mc_state[buf]
  for _, m in ipairs(mc_cursors(buf)) do
    vim.api.nvim_buf_del_extmark(buf, mc_ns, m[1])
    local id = vim.api.nvim_buf_set_extmark(buf, mc_ns, m[2], m[3], {})
    for _, entry in ipairs(st and st.stack or {}) do
      if entry.id == m[1] then
        entry.id = id
      end
    end
  end
end

local function before(a, b)
  return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
end

-- Next match after `from` (wrapping) that has no cursor yet.
local function next_free(buf, pattern, from)
  local matches = find_all(pattern)
  local after, wrapped = {}, {}
  for _, m in ipairs(matches) do
    local taken = mc_has_cursor(buf, m[1], m[2]) or (m[1] == from[1] and m[2] == from[2])
    if not taken then
      table.insert(before(from, m) and after or wrapped, m)
    end
  end
  return after[1] or wrapped[1]
end

-- Occurrence under the cursor: pattern, start {row, col} and text.
local function current_occurrence()
  if is_visual() then
    local s, e = vim.fn.getpos("v"), vim.fn.getpos(".")
    if before({ e[2], e[3] }, { s[2], s[3] }) then
      s = e
    end
    local text = visual_text()
    return [[\C\V]] .. literal(text), { s[2] - 1, s[3] - 1 }, text
  end
  local word = vim.fn.expand("<cword>")
  if word == "" then
    return nil
  end
  local pattern = [[\C\V\<]] .. literal(word) .. [[\>]]
  local lnum, col = unpack(vim.api.nvim_win_get_cursor(0))
  for _, m in ipairs(vim.fn.matchbufline(vim.api.nvim_get_current_buf(), pattern, lnum, lnum)) do
    if m.byteidx <= col and col < m.byteidx + #m.text then
      return pattern, { lnum - 1, m.byteidx }, word
    end
  end
  return nil
end

-- Is the primary still holding the occurrence recorded by Ctrl+D?
local function mc_continuing(buf)
  local st = mc_state[buf]
  if not (st and st.pattern and st.cur) then
    return false
  end
  local lnum, col = unpack(vim.api.nvim_win_get_cursor(0))
  return lnum - 1 == st.cur[1] and col == st.cur[2] and (is_visual() or mc_active(buf))
end

local function notify(msg)
  vim.notify(msg, vim.log.levels.INFO, { title = "Multi-cursor" })
end

local function select_next()
  local buf = vim.api.nvim_get_current_buf()
  if not mc_continuing(buf) then
    local pattern, pos, text = current_occurrence()
    if not pattern then
      return
    end
    mc_reset(buf)
    local st = mc_get(buf)
    st.pattern, st.cur, st.text = pattern, pos, text
    if not is_visual() then
      select_match(text, pos[1], pos[2])
      return -- First press in Normal mode only selects the word.
    end
  end
  local st = mc_state[buf]
  local nxt = next_free(buf, st.pattern, st.cur)
  if not nxt then
    notify("Đã chọn tất cả occurrence")
    return
  end
  mc_add(buf, st.cur[1], st.cur[2], true)
  st.cur = nxt
  select_match(st.text, nxt[1], nxt[2])
end

local function skip_occurrence()
  local buf = vim.api.nvim_get_current_buf()
  if not mc_continuing(buf) then
    return
  end
  local st = mc_state[buf]
  local nxt = next_free(buf, st.pattern, st.cur)
  if not nxt then
    notify("Không còn occurrence nào khác")
    return
  end
  st.cur = nxt
  mc_refresh(buf)
  select_match(st.text, nxt[1], nxt[2])
end

local function select_all()
  local buf = vim.api.nvim_get_current_buf()
  local pattern, pos, text = current_occurrence()
  if not pattern then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, mc_ns, 0, -1)
  mc_reset(buf)
  local st = mc_get(buf)
  st.pattern, st.cur, st.text = pattern, pos, text
  for _, m in ipairs(find_all(pattern)) do
    if m[1] ~= pos[1] or m[2] ~= pos[2] then
      mc_add(buf, m[1], m[2], true)
    end
  end
  select_match(text, pos[1], pos[2])
end

local function feed_native(keys)
  local count = vim.v.count > 0 and tostring(vim.v.count) or ""
  vim.api.nvim_feedkeys(count .. vim.keycode(keys), "n", false)
end

local function undo_cursor()
  local buf = vim.api.nvim_get_current_buf()
  local st = mc_state[buf]
  if not (mc_active(buf) and st) then
    return feed_native("<C-u>")
  end
  while #st.stack > 0 do
    local entry = table.remove(st.stack)
    local mark = vim.api.nvim_buf_get_extmark_by_id(buf, mc_ns, entry.id, {})
    if #mark > 0 then
      vim.api.nvim_buf_del_extmark(buf, mc_ns, entry.id)
      if entry.occurrence and st.pattern then
        -- Give the previous occurrence back to the primary cursor.
        st.cur = { mark[1], mark[2] }
        if is_visual() then
          mc_refresh(buf)
          select_match(st.text, mark[1], mark[2])
        else
          vim.api.nvim_win_set_cursor(0, { mark[1] + 1, mark[2] })
        end
      end
      return
    end
  end
end

-- Add a cursor one line above/below the outermost cursor, at the primary's display column.
local function add_cursor_vertical(dir)
  local buf = vim.api.nvim_get_current_buf()
  local lnum = vim.fn.line(".")
  for _, m in ipairs(mc_cursors(buf)) do
    local row = m[2] + 1
    lnum = dir < 0 and math.min(lnum, row) or math.max(lnum, row)
  end
  local target = lnum + dir
  if target < 1 or target > vim.fn.line("$") then
    return
  end
  local vcol = vim.fn.virtcol(".")
  local col = math.max(vim.fn.virtcol2col(0, target, vcol) - 1, 0)
  mc_add(buf, target - 1, col, false)
end

local function toggle_cursor_at_mouse()
  local pos = vim.fn.getmousepos()
  if pos.winid ~= vim.api.nvim_get_current_win() or pos.line == 0 then
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local row = pos.line - 1
  local len = #vim.fn.getline(pos.line)
  local col = math.max(math.min(pos.column - 1, len - 1), 0)
  local found = vim.api.nvim_buf_get_extmarks(buf, mc_ns, { row, col }, { row, col }, {})
  if #found > 0 then
    vim.api.nvim_buf_del_extmark(buf, mc_ns, found[1][1])
  else
    mc_add(buf, row, col, false)
  end
end

local function exit_multicursor()
  local buf = vim.api.nvim_get_current_buf()
  if not mc_active(buf) then
    return feed_native("<Esc>")
  end
  vim.api.nvim_buf_clear_namespace(buf, mc_ns, 0, -1)
  mc_reset(buf)
end

-- Run a multi-cursor action only for the primary cursor, never during the
-- cascade (when Neovim replays the action at each extra cursor).
local function primary_only(fn)
  return function()
    if not vim.v.cascading then
      fn()
    end
  end
end

map({ "n", "x" }, "<C-d>", primary_only(select_next), { desc = "Chọn occurrence tiếp theo (multi-cursor)" })
map({ "n", "x" }, "<C-k><C-d>", primary_only(skip_occurrence), { desc = "Bỏ qua occurrence hiện tại (multi-cursor)" })
map({ "n", "x" }, "<C-S-l>", primary_only(select_all), { desc = "Chọn tất cả occurrence (multi-cursor)" })
map({ "n", "x" }, "<C-u>", primary_only(undo_cursor), { desc = "Hoàn tác con trỏ vừa thêm (multi-cursor)" })
map({ "n", "x" }, "<C-M-Up>", primary_only(function()
  add_cursor_vertical(-1)
end), { desc = "Thêm con trỏ phía trên (multi-cursor)" })
map({ "n", "x" }, "<C-M-Down>", primary_only(function()
  add_cursor_vertical(1)
end), { desc = "Thêm con trỏ phía dưới (multi-cursor)" })
map({ "n", "x" }, "<M-LeftMouse>", primary_only(toggle_cursor_at_mouse), { desc = "Bật/tắt con trỏ tại vị trí chuột (multi-cursor)" })
map("n", "<Esc>", primary_only(exit_multicursor), { desc = "Thoát multi-cursor" })

-- Treesitter ---------------------------------------------------------------------
-- Công cụ native; parser do plugins/coding/treesitter.lua cài.

map("n", "<leader>ci", vim.show_pos, { desc = "Xem highlight/capture tại con trỏ" })
map("n", "<leader>cI", vim.treesitter.inspect_tree, { desc = "Mở cây cú pháp Treesitter" })
-- Chỉ bật/tắt highlight; fold, indent, textobjects và semantic tokens giữ nguyên.
-- Khi tắt, Neovim tự trả lại syntax regex (native).
map("n", "<leader>uT", function()
  local buf = vim.api.nvim_get_current_buf()
  if vim.treesitter.highlighter.active[buf] then
    vim.treesitter.stop(buf)
    vim.notify("Đã tắt Treesitter highlight", vim.log.levels.INFO, { title = "Treesitter" })
  elseif pcall(vim.treesitter.start, buf) then
    vim.notify("Đã bật Treesitter highlight", vim.log.levels.INFO, { title = "Treesitter" })
  else
    vim.notify("Buffer không có parser Treesitter", vim.log.levels.WARN, { title = "Treesitter" })
  end
end, { desc = "Bật/tắt Treesitter highlight" })
