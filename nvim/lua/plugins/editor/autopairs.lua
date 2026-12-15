-- Auto pairs: mini.pairs xử lý ký tự gõ tay trong Insert mode.
-- Phân công tránh chèn trùng dấu đóng:
--   - mini.pairs: ( [ { " ' ` gõ tay, nhảy qua dấu đóng, <BS> xóa cặp, <CR> giữa cặp.
--   - Blink auto brackets: thêm ngoặc khi accept completion hàm/method.
--   - vim.snippet: ngoặc nằm sẵn trong nội dung snippet.
-- <CR> do Blink giữ (accept khi có item được chọn), fallback về <CR> của
-- mini.pairs (xuống dòng + indent giữa cặp rỗng), rồi tới <CR> native.
-- Không đóng <>, không auto spacing, không bọc vùng chọn (thuộc Surround).

-- Buffer tiện ích: không ghép cặp. Dùng cờ chính thức vim.b.minipairs_disable.
local function excluded(buf)
  local bo = vim.bo[buf]
  return bo.buftype ~= "" and bo.buftype ~= "nofile"
    or not bo.modifiable
    or vim.list_contains(require("config.exclusions").filetypes, bo.filetype)
end

-- Bật/tắt auto pairs cho buffer hiện tại (chỉ trong phiên làm việc).
local function toggle()
  local buf = vim.api.nvim_get_current_buf()
  if excluded(buf) then
    vim.notify("Auto pairs không dùng cho buffer này", vim.log.levels.WARN)
    return
  end
  local enabled = vim.b[buf].minipairs_disable == true
  vim.b[buf].minipairs_disable = not enabled
  vim.notify(("Auto pairs (buffer): %s"):format(enabled and "bật" or "tắt"), vim.log.levels.INFO)
end

return {
  "nvim-mini/mini.pairs",
  event = "InsertEnter",
  keys = {
    { "<leader>up", toggle, desc = "Bật/tắt auto pairs (buffer)" },
  },
  opts = {
    -- Chỉ Insert mode; Command-line và Terminal giữ hành vi native.
    modes = { insert = true, command = false, terminal = false },
    -- Mặc định của plugin: () [] {} "" '' `` (không có <>). Dấu nháy không
    -- ghép khi đứng sau chữ/số hoặc dấu \ (vd. don't, \").
  },
  config = function(_, opts)
    require("mini.pairs").setup(opts)
    local function apply(buf)
      if excluded(buf) then
        vim.b[buf].minipairs_disable = true
      end
    end
    -- Buffer đã mở trước lần load đầu (InsertEnter) cũng được kiểm tra.
    apply(vim.api.nvim_get_current_buf())
    vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "TermOpen" }, {
      group = vim.api.nvim_create_augroup("plugins_autopairs", { clear = true }),
      desc = "Tắt auto pairs trong buffer tiện ích",
      callback = function(args)
        apply(args.buf)
      end,
    })
  end,
}
