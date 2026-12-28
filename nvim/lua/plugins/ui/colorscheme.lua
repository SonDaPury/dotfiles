-- Colorscheme plugins. Registry variant, picker, lưu/khôi phục lựa chọn nằm
-- ở config/colorscheme.lua; setup từng plugin (gồm nền trong suốt) cũng ở đó
-- để chỉ chạy khi plugin thật sự được dùng.
--
-- Chỉ plugin của variant đã lưu (mặc định Solarized Osaka) load khi khởi
-- động, trước các UI plugin (priority 1000); plugin khác load khi preview
-- hoặc apply trong picker. Highlight của UI plugin lấy từ colorscheme đang
-- dùng (tích hợp sẵn của từng colorscheme hoặc fallback của plugin).

local colorscheme = require("config.colorscheme")
local active = colorscheme.plugins[colorscheme.startup_variant().plugin].name

local specs = {
  { "craftzdog/solarized-osaka.nvim" },
  { "folke/tokyonight.nvim" },
  { "catppuccin/nvim", name = "catppuccin" },
  { "rebelot/kanagawa.nvim" },
  { "EdenEast/nightfox.nvim" },
  { "sainnhe/everforest" },
  { "vague2k/vague.nvim" },
  { "sainnhe/gruvbox-material" },
  { "rose-pine/neovim", name = "rose-pine" },
  { "olimorris/onedarkpro.nvim" },
  { "bluz71/vim-nightfly-colors", name = "nightfly" },
  { "Mofiqul/vscode.nvim" },
  { "AlexvZyl/nordic.nvim" },
  { "eldritch-theme/eldritch.nvim" },
  { "Mofiqul/dracula.nvim" },
  -- zenbones dùng lush.nvim để dựng highlight.
  { "zenbones-theme/zenbones.nvim", dependencies = { "rktjmp/lush.nvim" } },
}

for _, spec in ipairs(specs) do
  local name = spec.name or spec[1]:match("[^/]+$")
  if name == active then
    spec.lazy = false
    spec.priority = 1000
    spec.config = function()
      colorscheme.restore()
    end
  else
    spec.lazy = true
  end
end

table.insert(specs, {
  "ibhagwan/fzf-lua",
  optional = true,
  keys = {
    {
      "<leader>uC",
      function()
        require("config.colorscheme").pick()
      end,
      desc = "Chọn colorscheme",
    },
  },
})

return specs
