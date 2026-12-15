-- Search & Replace: grug-far.nvim (engine ripgrep, dùng chung `rg` với
-- fzf-lua). fzf-lua lo tìm kiếm/điều hướng; grug-far lo thay thế hàng loạt;
-- /, ?, :s native và LSP rename giữ nguyên.
--
-- Trong buffer grug-far dùng keymap có sẵn của plugin (g? xem trợ giúp):
--   <localleader>r replace all (có xác nhận), <localleader>s sync kết quả đã
--   sửa, <localleader>j/k áp dụng từng thay đổi, <CR> tới vị trí trong code.
--   Thêm: <localleader>F chuyển literal ↔ regex.
-- Replace ghi thẳng ra file rồi :checktime để đồng bộ buffer; không chạy
-- Format on Save / ESLint fix; native undo không hoàn tác được thay đổi
-- trên nhiều file (dùng git để khôi phục).

-- Cờ ripgrep mặc định: smart case, file ẩn (trừ .git), vẫn bỏ qua gitignore.
local RG_ARGS = "--smart-case --hidden --glob=!.git/"

-- Mặc định tìm literal để dán/gõ đoạn code (có ( [ . * ...) tìm được ngay;
-- cần regex (capture group...) thì bấm <localleader>F để bỏ cờ này.
local LITERAL_FLAGS = "--fixed-strings"

local function has_rg()
  if vim.fn.executable("rg") == 1 then
    return true
  end
  vim.notify("Không tìm thấy `rg` (ripgrep): cài ripgrep để dùng Search & Replace", vim.log.levels.ERROR)
  return false
end

local function open(opts)
  if has_rg() then
    require("grug-far").open(opts)
  end
end

local function search_project()
  open({ prefills = { flags = LITERAL_FLAGS } })
end

local function search_selection()
  -- grug-far tự lấy vùng chọn hiện tại làm nội dung tìm kiếm.
  open({ visualSelectionUsage = "prefill-search", prefills = { flags = LITERAL_FLAGS } })
end

local function search_word()
  local word = vim.fn.expand("<cword>")
  if word == "" then
    vim.notify("Không có từ dưới cursor", vim.log.levels.WARN)
    return
  end
  open({ prefills = { search = word, flags = LITERAL_FLAGS } })
end

local function search_file()
  local name = vim.api.nvim_buf_get_name(0)
  if name == "" or vim.bo.buftype ~= "" or vim.fn.filereadable(name) == 0 then
    vim.notify("Buffer hiện tại chưa phải file trên đĩa", vim.log.levels.WARN)
    return
  end
  open({ prefills = { paths = vim.fn.fnameescape(vim.fn.fnamemodify(name, ":.")), flags = LITERAL_FLAGS } })
end

-- Buffer file đang có thay đổi chưa lưu: replace/sync ghi vào file trên đĩa
-- sẽ xung đột với nội dung trong buffer, nên yêu cầu lưu trước.
local function unsaved_buffers()
  local names = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local bo = vim.bo[buf]
    if bo.modified and bo.buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
      names[#names + 1] = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":.")
    end
  end
  return names
end

local function ensure_saved(action)
  local names = unsaved_buffers()
  if #names == 0 then
    return true
  end
  vim.notify(
    ("Có buffer chưa lưu, lưu trước khi %s (:wa):\n%s"):format(action, table.concat(names, "\n")),
    vim.log.levels.WARN
  )
  return false
end

local function replace_all()
  local inst = require("grug-far").get_instance(0)
  if not inst then
    return
  end
  local info = inst:get_status_info()
  if info.status == "progress" then
    vim.notify("Đang tìm kiếm, đợi xong rồi replace", vim.log.levels.WARN)
    return
  end
  local stats = info.stats
  if not stats or stats.matches == 0 then
    vim.notify("Không có kết quả để replace", vim.log.levels.WARN)
    return
  end
  if not ensure_saved("replace") then
    return
  end
  local msg = ("Thay thế %d kết quả trong %d file?"):format(stats.matches, stats.files)
  if vim.fn.confirm(msg, "&Replace\n&Hủy", 2) == 1 then
    inst:replace()
  end
end

local function toggle_regex()
  local inst = require("grug-far").get_instance(0)
  if not inst then
    return
  end
  local literal = inst:toggle_flags({ LITERAL_FLAGS })[1]
  vim.notify(("Search & replace: %s"):format(literal and "literal" or "regex"), vim.log.levels.INFO)
end

local function sync_all()
  local inst = require("grug-far").get_instance(0)
  if inst and ensure_saved("sync") then
    inst:sync_all()
  end
end

return {
  {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    keys = {
      { "<leader>sr", search_project, desc = "Search & replace (project)" },
      { "<leader>sr", search_selection, mode = "x", desc = "Search & replace vùng chọn" },
      { "<leader>sw", search_word, desc = "Search & replace từ dưới cursor" },
      { "<leader>sf", search_file, desc = "Search & replace trong file hiện tại" },
    },
    opts = {
      -- Split dọc sát bên phải; buffer không listed (không hiện trên
      -- bufferline) và tự xóa khi đóng.
      windowCreationCommand = "botright vsplit",
      transient = true,
      engines = { ripgrep = { extraArgs = RG_ARGS } },
      -- Live search (mặc định): tìm lại sau mỗi lần sửa input (debounce).
      -- Lịch sử tìm kiếm (mặc định bật) lưu trong stdpath("state")/grug-far.
    },
    config = function(_, opts)
      require("grug-far").setup(opts)
      local keymaps = require("grug-far.opts").getGlobalOptions().keymaps
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("plugins_grug_far", { clear = true }),
        pattern = "grug-far",
        desc = "Xác nhận trước khi replace all / sync trong grug-far",
        callback = function(args)
          -- Plugin gắn keymap ngay sau khi đặt filetype: ghi đè sau đó.
          vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(args.buf) then
              return
            end
            local map = function(lhs, fn, desc)
              if lhs then
                vim.keymap.set("n", lhs, fn, { buf = args.buf, desc = desc })
              end
            end
            map(keymaps.replace.n, replace_all, "Replace all (có xác nhận)")
            map(keymaps.syncLocations.n, sync_all, "Sync các kết quả đã sửa vào file")
            map("<localleader>F", toggle_regex, "Chuyển tìm literal / regex")
          end)
        end,
      })
    end,
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>s", group = "Search", mode = { "n", "x" } } } },
  },
}
