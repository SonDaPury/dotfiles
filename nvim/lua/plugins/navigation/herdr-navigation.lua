-- Di chuyển giữa split Neovim và pane Herdr bằng <C-h/j/k/l> (kiểu
-- vim-tmux-navigator): thử `wincmd` trước, đã ở mép thì gọi
-- `herdr pane focus` sang pane bên cạnh.
-- Phía Herdr cần plugin herdr-vim-navigator và keybinding ctrl+h/j/k/l
-- (xem dotfiles/herdr/config.toml). Chỉ bật khi Neovim chạy trong Herdr.

local function navigate(direction)
  return function()
    require("herdr-navigation").navigate(direction)
  end
end

return {
  "bojackduy/nvim-herdr-navigation",
  -- Repo có submodule tham khảo (SSH), runtime không cần.
  submodules = false,
  cond = function()
    return vim.env.HERDR_PANE_ID ~= nil
  end,
  init = function(plugin)
    -- Plugin Neovim nằm trong thư mục con của repo.
    vim.opt.rtp:prepend(plugin.dir .. "/nvim-herdr-navigation")
  end,
  -- Keymap tự khai báo (desc tiếng Việt) thay cho keybindings của plugin.
  keys = {
    { "<C-h>", navigate("left"), desc = "Sang split / pane bên trái" },
    { "<C-j>", navigate("down"), desc = "Sang split / pane bên dưới" },
    { "<C-k>", navigate("up"), desc = "Sang split / pane bên trên" },
    { "<C-l>", navigate("right"), desc = "Sang split / pane bên phải" },
  },
  cmd = { "HerdrNavigateLeft", "HerdrNavigateDown", "HerdrNavigateUp", "HerdrNavigateRight" },
  config = function()
    -- Chỉ tạo các lệnh :HerdrNavigate*, không để plugin gán phím.
    require("herdr-navigation").setup()
  end,
}
