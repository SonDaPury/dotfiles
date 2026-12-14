-- Native Neovim autocommands. No plugins here.
-- Each feature has its own augroup (clear = true) so reloading the config
-- never registers an autocmd twice.

local autocmd = vim.api.nvim_create_autocmd

local function augroup(name)
  return vim.api.nvim_create_augroup("core_" .. name, { clear = true })
end

-- Normal file buffer (not help, quickfix, terminal, prompt, nofile, ...).
local function is_file_buffer(buf)
  return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == ""
end

-- Equalize splits in every tab when the terminal is resized -----------------

autocmd("VimResized", {
  group = augroup("resize_splits"),
  desc = "Equalize split sizes in all tabs",
  callback = function()
    local current = vim.api.nvim_get_current_tabpage()
    -- `wincmd =` keeps the active window of each tab.
    vim.cmd("tabdo wincmd =")
    vim.api.nvim_set_current_tabpage(current)
  end,
})

-- Show JSON as-is (some syntax/ftplugins conceal quotes) ---------------------

autocmd("FileType", {
  group = augroup("json_conceal"),
  pattern = { "json", "jsonc", "json5" },
  desc = "Disable conceal for JSON files",
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})

-- Trim trailing whitespace before saving ------------------------------------

-- Filetypes where trailing whitespace is meaningful.
local keep_trailing_ws = {
  markdown = true, -- two trailing spaces = hard line break
  diff = true, -- blank context lines are a single space
  mail = true, -- "-- " signature separator, format=flowed
}

autocmd("BufWritePre", {
  group = augroup("trim_whitespace"),
  desc = "Remove trailing spaces and tabs",
  callback = function(args)
    local buf = args.buf
    local bo = vim.bo[buf]
    if not is_file_buffer(buf) or not bo.modifiable or bo.binary or keep_trailing_ws[bo.filetype] then
      return
    end
    -- Edit only the trailing ranges via the API: no :substitute, so search
    -- pattern/history, cursor, viewport and marks stay untouched.
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    for i, line in ipairs(lines) do
      local s = line:find("[ \t]+$")
      if s then
        vim.api.nvim_buf_set_text(buf, i - 1, s - 1, i - 1, #line, {})
      end
    end
  end,
})

-- Restore the last cursor position when reopening a file -------------------

local no_restore_ft = {
  gitcommit = true,
  gitrebase = true,
  jj = true,
  hgcommit = true,
  svn = true,
}

autocmd("BufReadPost", {
  group = augroup("restore_cursor"),
  desc = "Jump to the last known cursor position",
  callback = function(args)
    local buf = args.buf
    if not is_file_buffer(buf) or no_restore_ft[vim.bo[buf].filetype] or vim.b[buf].core_cursor_restored then
      return
    end
    vim.b[buf].core_cursor_restored = true
    local row, col = unpack(vim.api.nvim_buf_get_mark(buf, '"'))
    if row > 0 and row <= vim.api.nvim_buf_line_count(buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
    end
  end,
})

-- Do not continue comments on <CR>, o and O ---------------------------------

autocmd("FileType", {
  group = augroup("no_auto_comment"),
  desc = "Remove c, r, o from formatoptions",
  callback = function(args)
    -- Deferred: filetype plugins run after this autocmd and set formatoptions.
    vim.schedule(function()
      if vim.api.nvim_buf_is_valid(args.buf) then
        vim.bo[args.buf].formatoptions = vim.bo[args.buf].formatoptions:gsub("[cro]", "")
      end
    end)
  end,
})

-- Briefly highlight yanked text ---------------------------------------------

autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  desc = "Highlight yanked text",
  callback = function()
    -- hl_op ignores delete/change (only y, p, P operators are highlighted).
    vim.hl.hl_op({ higroup = "IncSearch", timeout = 200 })
  end,
})

-- Reload files changed outside Neovim (works with 'autoread') ----------------
-- Modified buffers are never reloaded silently: Neovim asks first.

autocmd({ "FocusGained", "BufEnter", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  desc = "Check if files changed outside Neovim",
  callback = function(args)
    if vim.fn.mode() == "c" or vim.fn.getcmdwintype() ~= "" then
      return
    end
    if args.event == "BufEnter" then
      if is_file_buffer(args.buf) then
        vim.cmd.checktime(args.buf)
      end
      return
    end
    -- Focus/terminal events: check all file buffers (special ones are skipped by checktime).
    vim.cmd.checktime()
  end,
})

-- Close utility windows with q ----------------------------------------------

autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = { "help", "qf", "man", "checkhealth", "lspinfo", "notify" },
  desc = "Map q to close utility windows",
  callback = function(args)
    -- A help file being edited is a normal buffer: keep q for macros there.
    if args.match == "help" and vim.bo[args.buf].buftype ~= "help" then
      return
    end
    vim.keymap.set("n", "q", function()
      -- :close fails on the last window; fall back to deleting the buffer.
      if not pcall(vim.cmd.close) then
        vim.cmd.bdelete()
      end
    end, { buffer = args.buf, nowait = true, silent = true, desc = "Đóng cửa sổ tiện ích" })
  end,
})

-- Create missing parent directories on save ---------------------------------

autocmd("BufWritePre", {
  group = augroup("auto_mkdir"),
  desc = "Create parent directories before saving",
  callback = function(args)
    -- Skip special buffers and URIs (scp://, oil://, fugitive://, ...).
    if not is_file_buffer(args.buf) or args.match:match("^%a[%w+.-]*://") then
      return
    end
    local dir = vim.fs.dirname(vim.fn.fnamemodify(args.match, ":p"))
    if vim.fn.isdirectory(dir) == 1 then
      return
    end
    local ok, err = pcall(vim.fn.mkdir, dir, "p")
    if not ok then
      vim.notify(("Không thể tạo thư mục %s: %s"):format(dir, err), vim.log.levels.ERROR)
    end
  end,
})
