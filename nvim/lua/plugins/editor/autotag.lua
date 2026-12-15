-- Auto tag: nvim-ts-autotag tự đóng tag khi gõ ">", tự đổi tên tag cặp (khi
-- rời Insert mode) và hoàn thành closing tag khi gõ "</". Dùng parser
-- Treesitter có sẵn (treesitter.lua cài html, xml, tsx...); thiếu parser thì
-- plugin tự bỏ qua.
-- Phân công: mini.pairs lo ngoặc/dấu nháy (không ghép <>), Auto Tag chỉ lo tag.

-- `javascript`/`typescript`: project React hay viết JSX trong file .js; plugin
-- coi hai filetype này như typescriptreact (alias mặc định), chỉ đóng tag khi
-- Treesitter thấy đang ở trong JSX.
local filetypes = { "html", "xml", "javascript", "javascriptreact", "typescript", "typescriptreact" }

-- Plugin không có API công khai để bật/tắt theo buffer; dùng attach/detach
-- của module internal (gắn/gỡ mapping ">" "/" và autocmd rename của buffer).
local function internal()
  return require("nvim-ts-autotag.internal")
end

-- Buffer không dùng Auto Tag: người dùng tắt, file lớn, buffer không sửa được.
local function suspended(buf)
  local bo = vim.bo[buf]
  return vim.b[buf].autotag_disable == true or vim.b[buf].large_file == true or bo.buftype ~= "" or not bo.modifiable
end

local function toggle()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.list_contains(filetypes, vim.bo[buf].filetype) then
    vim.notify(("Auto tag không hỗ trợ filetype `%s`"):format(vim.bo[buf].filetype), vim.log.levels.WARN)
    return
  end
  local enabled = vim.b[buf].autotag_disable == true
  vim.b[buf].autotag_disable = not enabled
  if enabled then
    if suspended(buf) then
      vim.notify("Auto tag (buffer): bật — nhưng buffer đang bị bỏ qua (file lớn?)", vim.log.levels.WARN)
      return
    end
    internal().attach(buf)
  else
    internal().detach(buf)
  end
  vim.notify(("Auto tag (buffer): %s"):format(enabled and "bật" or "tắt"), vim.log.levels.INFO)
end

return {
  "windwp/nvim-ts-autotag",
  ft = filetypes,
  keys = {
    { "<leader>ug", toggle, desc = "Bật/tắt auto tag (buffer)" },
  },
  opts = {
    opts = {
      enable_close = true,
      enable_rename = true,
      enable_close_on_slash = true,
    },
  },
  config = function(_, opts)
    -- Setup chính thức (không dùng module autotag cũ của nvim-treesitter).
    -- Plugin tự attach ở FileType; lazy.nvim phát lại FileType sau khi load
    -- nên buffer đầu tiên cũng được attach.
    require("nvim-ts-autotag").setup(opts)
    -- Đăng ký sau autocmd của plugin nên chạy sau nó: gỡ lại nếu buffer bị
    -- bỏ qua (giữ trạng thái tắt cả khi filetype được đặt lại, vd. :edit).
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("plugins_autotag", { clear = true }),
      pattern = filetypes,
      desc = "Không dùng auto tag cho buffer bị tắt hoặc file lớn",
      callback = function(args)
        if suspended(args.buf) then
          internal().detach(args.buf)
        end
      end,
    })
  end,
}
