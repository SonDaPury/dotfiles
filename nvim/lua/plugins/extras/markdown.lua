-- Markdown rendering: render-markdown.nvim vẽ heading, code block, bảng,
-- checkbox, list, quote, callout (NOTE/TIP/IMPORTANT/WARNING/CAUTION), link,
-- đường kẻ... ngay trong buffer bằng extmark (không đổi nội dung file).
-- Render ở Normal/Command mode; Insert mode hiện Markdown thô; dòng dưới
-- cursor hiện cú pháp gốc (anti-conceal). Dùng parser markdown và
-- markdown_inline có sẵn (treesitter.lua), icon từ mini.icons, màu từ
-- highlight group của colorscheme.

-- Ngưỡng file lớn chung (treesitter.lua): > 1 MiB hoặc > 20.000 dòng.
local MAX_LINES = 20000

-- Không render trong float LSP hover, tài liệu completion (buftype nofile),
-- buffer tiện ích và file lớn.
local function ignore(buf)
  return vim.bo[buf].buftype ~= "" or vim.b[buf].large_file == true or vim.api.nvim_buf_line_count(buf) > MAX_LINES
end

local function toggle()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= "markdown" then
    vim.notify("Buffer hiện tại không phải Markdown", vim.log.levels.WARN)
    return
  end
  local rm = require("render-markdown")
  rm.buf_toggle()
  vim.notify(("Markdown rendering (buffer): %s"):format(rm.get(buf) and "bật" or "tắt"), vim.log.levels.INFO)
end

return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = "markdown",
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-mini/mini.icons" },
  keys = {
    { "<leader>um", toggle, desc = "Bật/tắt render Markdown (buffer)" },
  },
  opts = {
    enabled = true,
    file_types = { "markdown" },
    render_modes = { "n", "c", "t" },
    anti_conceal = { enabled = true },
    max_file_size = 1.0, -- MB
    ignore = ignore,
  },
}
