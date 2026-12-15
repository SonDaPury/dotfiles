-- Fuzzy finder: fzf-lua (engine fzf, tìm file bằng fd, tìm nội dung bằng rg).
-- Bố cục dọc từ trên xuống: preview (65%) → ô tìm kiếm → danh sách kết quả.
-- Icons lấy trực tiếp từ mini.icons, màu đồng bộ colorscheme qua fzf_colors.
-- fzf-lua tự dò `fd`/`fdfind`/`rg` và tự fallback sang `find`/`grep`;
-- `delta` chỉ được dùng cho git diff khi có trong PATH.

local function picker(name, opts)
  return function()
    require("fzf-lua")[name](opts)
  end
end

local keys = {
  -- File & nội dung
  { "<leader>ff", picker("files"), desc = "Tìm file" },
  { "<leader>fb", picker("buffers"), desc = "Tìm buffer" },
  { "<leader>fr", picker("oldfiles"), desc = "File mở gần đây" },
  { "<leader>fR", picker("resume"), desc = "Mở lại picker gần nhất" },
  { "<leader>fg", picker("live_grep"), desc = "Tìm nội dung (live grep)" },
  { "<leader>fw", picker("grep_cword"), desc = "Tìm từ dưới con trỏ" },
  { "<leader>fw", picker("grep_visual"), mode = "x", desc = "Tìm vùng chọn" },
  { "<leader>fl", picker("blines"), desc = "Tìm dòng trong buffer hiện tại" },
  { "<leader>fL", picker("lines"), desc = "Tìm dòng trong các buffer đang mở" },
  -- Neovim
  { "<leader>fk", picker("keymaps"), desc = "Tìm keymap" },
  { "<leader>fc", picker("commands"), desc = "Tìm lệnh" },
  { "<leader>fh", picker("helptags"), desc = "Tìm help" },
  { "<leader>fm", picker("marks"), desc = "Tìm mark" },
  { "<leader>fj", picker("jumps"), desc = "Tìm jumplist" },
  { "<leader>fy", picker("registers"), desc = "Tìm register" },
  -- Diagnostics & danh sách
  { "<leader>fd", picker("diagnostics_document"), desc = "Diagnostics của buffer" },
  { "<leader>fD", picker("diagnostics_workspace"), desc = "Diagnostics của workspace" },
  { "<leader>fq", picker("quickfix"), desc = "Quickfix list" },
  { "<leader>fQ", picker("loclist"), desc = "Location list" },
  -- LSP (dùng client native đang attach, không quản lý server ở đây)
  { "<leader>fs", picker("lsp_document_symbols"), desc = "Symbol trong buffer" },
  { "<leader>fS", picker("lsp_live_workspace_symbols"), desc = "Symbol trong workspace" },
}

return {
  {
    "ibhagwan/fzf-lua",
    cmd = "FzfLua", -- mọi picker khác (git, LSP, history...) qua :FzfLua <tên>
    dependencies = { "nvim-mini/mini.icons" },
    keys = keys,
    init = function()
      -- vim.ui.select dùng fzf-lua: load plugin ở lần gọi đầu tiên,
      -- config() sẽ đăng ký UI chính thức qua register_ui_select().
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.ui.select = function(...)
        require("lazy").load({ plugins = { "fzf-lua" } })
        return vim.ui.select(...)
      end
    end,
    opts = function()
      local actions = require("fzf-lua.actions")
      return {
        -- Đồng bộ màu fzf với highlight groups của colorscheme.
        fzf_colors = true,
        fzf_opts = {
          ["--layout"] = "reverse", -- ô tìm kiếm ở trên, kết quả bên dưới
          ["--info"] = "inline-right", -- bộ đếm kết quả
          ["--pointer"] = "❯",
          ["--highlight-line"] = true, -- tô cả dòng đang chọn
          ["--no-scrollbar"] = true,
        },
        winopts = {
          width = 0.95,
          height = 0.90,
          row = 0.5,
          col = 0.5,
          border = "rounded",
          backdrop = 60, -- làm tối editor phía sau
          preview = {
            default = "builtin", -- previewer native: syntax + treesitter của Neovim
            layout = "vertical", -- luôn dọc, kể cả khi editor hẹp
            vertical = "up:65%",
            scrollbar = false,
            wrap = false,
            title = true,
            winopts = {
              number = true,
              relativenumber = false,
              cursorline = true,
              signcolumn = "no",
              list = false,
            },
          },
        },
        keymap = {
          -- `true`: giữ các phím mặc định (F1 help, F2 fullscreen, F3 wrap,
          -- F4 preview, S-Up/S-Down cuộn preview...).
          builtin = {
            true,
            ["<S-up>"] = "preview-page-up",
            ["<S-down>"] = "preview-page-down",
          },
          fzf = {
            true,
            ["ctrl-j"] = "down",
            ["ctrl-k"] = "up",
            ["tab"] = "toggle+down",
            ["shift-tab"] = "toggle+up",
            ["shift-up"] = "preview-page-up",
            ["shift-down"] = "preview-page-down",
          },
        },
        actions = {
          -- Áp dụng cho mọi picker dạng file (files, grep, buffers, LSP...).
          files = {
            true,
            ["ctrl-s"] = actions.file_split,
            ["ctrl-v"] = actions.file_vsplit,
            ["ctrl-t"] = actions.file_tabedit,
            ["ctrl-q"] = actions.file_sel_to_qf,
          },
        },
        defaults = {
          file_icons = "mini",
        },
        files = {
          hidden = true, -- hiện dotfiles (.git luôn bị loại trong fd_opts mặc định)
          -- File gitignore ẩn mặc định; bật/tắt bằng alt-i, dotfiles bằng alt-h.
          git_icons = true,
        },
        grep = {
          hidden = true,
          rg_opts = [[--column --line-number --no-heading --color=always --smart-case ]]
            .. [[--max-columns=4096 -g "!.git" -e]],
        },
        oldfiles = {
          include_current_session = true,
        },
      }
    end,
    config = function(_, opts)
      if vim.fn.executable("fzf") ~= 1 then
        vim.notify("fzf-lua cần `fzf` trong PATH, picker sẽ không hoạt động.", vim.log.levels.ERROR)
      end
      local fzf = require("fzf-lua")
      fzf.setup(opts)
      fzf.register_ui_select()
    end,
  },
  -- Group cho which-key.
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>f", group = "Find" } } },
  },
}
