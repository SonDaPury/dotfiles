-- File explorer: neo-tree ở sidebar bên trái, chỉ dùng hai source
-- `filesystem` (Explorer) và `git_status` (Source Control).
-- Icons qua mini.icons (mock nvim-web-devicons), màu từ colorscheme hiện tại.

-- Toggle: mở lại đúng source, thư mục gốc, các thư mục đã mở rộng và vị trí
-- con trỏ của lần trước (state của neo-tree được giữ khi đóng cửa sổ).
local function toggle()
  require("neo-tree.command").execute({ toggle = true, source = "last" })
end

-- File hợp lệ để reveal: buffer file thông thường, có tên, tồn tại trên đĩa.
local function revealable_file(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if vim.bo[buf].buftype ~= "" or name == "" or not vim.uv.fs_stat(name) then
    return nil
  end
  return name
end

-- Reveal: mở/focus source filesystem và đặt con trỏ tại file đang active.
local function reveal()
  local buf = vim.api.nvim_get_current_buf()
  -- Đang đứng trong neo-tree thì lấy file ở cửa sổ editor trước đó.
  if vim.bo[buf].filetype == "neo-tree" then
    local prev = vim.fn.win_getid(vim.fn.winnr("#"))
    buf = prev ~= 0 and vim.api.nvim_win_get_buf(prev) or buf
  end
  local file = revealable_file(buf)
  if not file then
    vim.notify("Buffer hiện tại không phải file, chỉ mở Explorer", vim.log.levels.INFO)
    require("neo-tree.command").execute({ source = "filesystem", action = "focus" })
    return
  end
  require("neo-tree.command").execute({ source = "filesystem", action = "focus", reveal_file = file })
end

-- `l`: mở file, mở rộng thư mục (không thu gọn thư mục đang mở).
local function expand_or_open(state)
  local node = state.tree:get_node()
  if node.type == "directory" and node:is_expanded() then
    return
  end
  state.commands.open(state)
end

-- Giữ nền trong suốt: nhiều colorscheme tô nền sidebar cho neo-tree. Chỉ áp
-- dụng khi colorscheme đang trong suốt (Normal không có nền).
local function transparent_background()
  if vim.api.nvim_get_hl(0, { name = "Normal", link = false }).bg then
    return
  end
  for _, group in ipairs({ "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeEndOfBuffer" }) do
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.bg = nil
    vim.api.nvim_set_hl(0, group, hl)
  end
end

return {
  "nvim-neo-tree/neo-tree.nvim",
  branch = "v3.x",
  cmd = "Neotree",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "MunifTanjim/nui.nvim",
    "nvim-mini/mini.icons",
  },
  keys = {
    { "<leader>e", toggle, desc = "Bật/tắt file explorer" },
    { "<leader>E", reveal, desc = "Hiện file hiện tại trong explorer" },
  },
  init = function()
    -- Lazy-load khi Neovim được mở với một thư mục (vd. `nvim .`) để neo-tree
    -- thay netrw.
    vim.api.nvim_create_autocmd("BufEnter", {
      group = vim.api.nvim_create_augroup("plugins_neotree_hijack", { clear = true }),
      desc = "Load neo-tree khi mở thư mục",
      callback = function(args)
        if package.loaded["neo-tree"] then
          return true -- đã load, xóa autocmd
        end
        local stat = vim.uv.fs_stat(args.file)
        if stat and stat.type == "directory" then
          require("neo-tree")
          return true
        end
      end,
    })
  end,
  opts = {
    sources = { "filesystem", "git_status" },
    default_source = "filesystem",
    -- Đóng neo-tree khi nó là cửa sổ cuối cùng, để :q thoát Neovim luôn.
    close_if_last_window = true,
    popup_border_style = "rounded",
    enable_git_status = true,
    enable_diagnostics = true,
    -- Mở file vào cửa sổ editor, không thay thế các cửa sổ tiện ích này.
    open_files_do_not_replace_types = { "terminal", "trouble", "qf", "help", "man", "notify" },
    source_selector = {
      winbar = true,
      sources = {
        { source = "filesystem", display_name = " 󰉓 Files " },
        { source = "git_status", display_name = " 󰊢 Git " },
      },
    },
    default_component_configs = {
      -- Mũi tên mở rộng/thu gọn trước thư mục.
      indent = {
        with_expanders = true,
        expander_collapsed = "\u{f460}", -- chevron-right
        expander_expanded = "\u{f47c}", -- chevron-down
      },
    },
    window = {
      position = "left",
      width = 30,
      mappings = {
        ["<cr>"] = "open",
        ["l"] = expand_or_open,
        ["h"] = "close_node",
        ["a"] = { "add", config = { show_path = "relative" } },
        ["r"] = "rename",
        ["d"] = "delete",
        ["y"] = "copy_to_clipboard",
        ["x"] = "cut_to_clipboard",
        ["p"] = "paste_from_clipboard",
        ["R"] = "refresh",
        ["s"] = "open_vsplit",
        ["S"] = "open_split",
        ["t"] = "open_tabnew",
        [">"] = "next_source",
        ["<"] = "prev_source",
        ["?"] = "show_help",
      },
    },
    filesystem = {
      -- Không tự reveal khi chuyển buffer; chỉ reveal bằng <leader>E.
      follow_current_file = { enabled = false },
      use_libuv_file_watcher = true,
      hijack_netrw_behavior = "open_default",
      filtered_items = {
        visible = false,
        hide_dotfiles = false, -- hiện dotfiles
        hide_gitignored = true, -- ẩn file gitignore, bật lại bằng H
        hide_hidden = false, -- file hidden trên Windows
        hide_by_name = { ".git", ".DS_Store" }, -- dotfile không cần thiết, bật lại bằng H
      },
      window = {
        mappings = {
          ["H"] = "toggle_hidden",
        },
      },
    },
  },
  config = function(_, opts)
    require("neo-tree").setup(opts)
    transparent_background()
    vim.api.nvim_create_autocmd("ColorScheme", {
      group = vim.api.nvim_create_augroup("plugins_neotree_transparent", { clear = true }),
      desc = "Giữ nền trong suốt cho neo-tree",
      callback = transparent_background,
    })
  end,
}
