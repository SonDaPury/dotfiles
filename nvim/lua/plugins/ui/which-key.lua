-- Gợi ý keymaps: which-key tự nhận diện keymaps đã đăng ký và hiển thị `desc`.
-- Icons lấy từ mini.icons, màu từ colorscheme hiện tại (plugin có sẵn highlight
-- cho which-key). Không đụng tới 'timeoutlen' của core.

-- Chỉ các group đã có keymap thực tế. Group mới (Find, Git, Search, Terminal,
-- Window, Diagnostics/Quickfix...) do module của plugin tương ứng đăng ký khi
-- có keymap, bằng require("which-key").add() hoặc thêm vào `opts.spec`:
--   { "folke/which-key.nvim", opts = { spec = { { "<leader>g", group = "Git" } } } }
local groups = {
  { "<leader>b", group = "Buffer" },
  { "<leader>c", group = "Code" },
  { "<leader>n", group = "Notifications" },
  { "<leader>u", group = "UI" },
}

return {
  "folke/which-key.nvim",
  event = "VeryLazy", -- sau colorscheme (lazy = false)
  dependencies = { "nvim-mini/mini.icons" },
  -- Gộp `spec` từ nhiều module thay vì ghi đè.
  opts_extend = { "spec" },
  opts = {
    preset = "modern",
    delay = 300,
    win = { border = "rounded" },
    -- Tự hiện gợi ý cho mọi prefix trong Normal và Visual mode.
    triggers = {
      { "<auto>", mode = "nx" },
    },
    spec = {},
  },
  config = function(_, opts)
    local wk = require("which-key")
    wk.setup(opts)
    wk.add(groups)
  end,
}
