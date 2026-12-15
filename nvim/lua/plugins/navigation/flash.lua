-- Quick navigation: flash.nvim (jump, treesitter, remote).
-- Không tích hợp vào `/`, `?`, `f`, `F`, `t`, `T`: các motion native giữ nguyên.
-- Màu lấy từ highlight groups của colorscheme (nhiều colorscheme có sẵn cho flash);
-- backdrop chỉ đổi màu chữ nên không đụng tới nền trong suốt.

-- Không hoạt động trong các cửa sổ tiện ích, file explorer, terminal, picker.
local exclude = {
  "notify",
  "flash_prompt",
  "neo-tree",
  "neo-tree-popup",
  "fzf",
  "lazy",
  "mason",
  "help",
  "qf",
  function(win)
    local buf = vim.api.nvim_win_get_buf(win)
    -- Bỏ qua cửa sổ nổi không focus được và terminal.
    return not vim.api.nvim_win_get_config(win).focusable or vim.bo[buf].buftype == "terminal"
  end,
}

return {
  "folke/flash.nvim",
  -- `s`, `S`, `r`, `R` giữ nguyên trong Normal/Visual (không đụng `ss`/`sv`).
  -- Keymap ở mode "o" nên dùng được với mọi operator: d<leader>j, y<leader>J, cr...
  keys = {
    {
      "<leader>j",
      mode = { "n", "x", "o" },
      function()
        require("flash").jump()
      end,
      desc = "Flash jump",
    },
    {
      "<leader>J",
      mode = { "n", "x", "o" },
      function()
        require("flash").treesitter()
      end,
      desc = "Flash treesitter",
    },
    {
      "r",
      mode = "o",
      function()
        require("flash").remote()
      end,
      desc = "Flash remote",
    },
    {
      "R",
      mode = "o",
      function()
        require("flash").treesitter_search()
      end,
      desc = "Flash treesitter search",
    },
  },
  opts = {
    search = {
      mode = "fuzzy",
      multi_window = true, -- nhảy giữa các cửa sổ editor
      wrap = true, -- tìm cả hai hướng
      exclude = exclude,
    },
    labels = "asdfghjklqwertyuiopzxcvbnm",
    label = {
      after = true, -- label sau kết quả
      before = false,
    },
    jump = {
      autojump = false, -- luôn chọn label, không tự nhảy khi chỉ có 1 kết quả
    },
    highlight = {
      backdrop = true,
    },
    modes = {
      -- Không gắn flash vào `/`, `?` và `f`, `F`, `t`, `T`.
      search = { enabled = false },
      char = { enabled = false },
    },
  },
}
