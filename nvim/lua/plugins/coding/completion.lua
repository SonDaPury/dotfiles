-- Completion: blink.cmp là nơi duy nhất setup Blink. Module snippets.lua chỉ
-- mở rộng opts (lazy.nvim merge), không gọi setup lần hai.

-- Filetype tiện ích không bật completion. Thêm filetype vào đây khi cần.
local excluded_filetypes = {
  "neo-tree",
  "neo-tree-popup",
  "Outline",
  "mason",
  "lazy",
  "lazy_backdrop",
  "fzf",
  "qf",
  "help",
  "man",
  "checkhealth",
  "minifiles",
  "mininotify",
  "mininotify-history",
  "which_key",
  "dropbar_menu",
  "dropbar_menu_fzf",
  "grug-far",
  "dap-repl",
  "dap-float",
  "dapui_scopes",
  "dapui_breakpoints",
  "dapui_stacks",
  "dapui_watches",
  "dapui_console",
  "dapui_hover",
  "notify",
  "TelescopePrompt",
}

-- Multi-cursor native: cursor phụ là extmark trong namespace "nvim.multicursor"
-- (xem core/keymaps.lua). Tạm tắt completion khi còn cursor phụ để accept hay
-- expand snippet không làm lệch vị trí các cursor.
local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")

local function multicursor_active(buf)
  return #vim.api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, { limit = 1 }) > 0
end

local function enabled()
  local buf = vim.api.nvim_get_current_buf()
  local bo = vim.bo[buf]
  if bo.buftype == "terminal" or bo.buftype == "quickfix" or bo.buftype == "prompt" then
    return false
  end
  if not bo.modifiable or bo.readonly then
    return false
  end
  if vim.list_contains(excluded_filetypes, bo.filetype) then
    return false
  end
  return not multicursor_active(buf)
end

-- Bật/tắt completion cho buffer hiện tại. Dùng cờ vim.b.completion mà Blink tự
-- đọc: false = tắt; nil = theo enabled() ở trên. Không đụng tới LSP client.
local function toggle_completion()
  local disabled = vim.b.completion == false
  if disabled then
    vim.b.completion = nil
  else
    vim.b.completion = false
    require("blink.cmp").hide()
  end
  vim.notify(("Completion: %s (buffer hiện tại)"):format(disabled and "bật" or "tắt"), vim.log.levels.INFO)
end

-- Buffer source: chỉ quét buffer thường đang hiển thị, bỏ qua file lớn (cờ
-- vim.b.large_file do treesitter.lua đặt theo ngưỡng 1 MiB / 20.000 dòng).
local function buffer_bufnrs()
  local bufs = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == "" and not vim.b[buf].large_file and not vim.list_contains(bufs, buf) then
      bufs[#bufs + 1] = buf
    end
  end
  return bufs
end

return {
  "saghen/blink.cmp",
  version = "1.*", -- release stable: tải sẵn binary Rust fuzzy matcher, không cần cargo
  -- BufReadPre/BufNewFile: load trước khi LSP client khởi động (FileType) để
  -- capabilities có sẵn. InsertEnter cho buffer chưa có tên.
  event = { "InsertEnter", "BufReadPre", "BufNewFile" },
  dependencies = { "nvim-mini/mini.icons" },
  keys = {
    { "<leader>ua", toggle_completion, desc = "Bật/tắt completion (buffer)" },
  },
  opts_extend = { "sources.default" },
  ---@module "blink.cmp"
  ---@type blink.cmp.Config
  opts = {
    enabled = enabled,

    keymap = {
      preset = "none",
      ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
      ["<C-n>"] = { "select_next", "fallback" },
      ["<C-p>"] = { "select_prev", "fallback" },
      ["<Down>"] = { "select_next", "fallback" },
      ["<Up>"] = { "select_prev", "fallback" },
      -- Menu đang mở thì accept item đang chọn; menu đóng thì fallback (xuống dòng).
      ["<CR>"] = { "accept", "fallback" },
      ["<C-y>"] = { "accept", "fallback" },
      ["<C-e>"] = { "hide", "fallback" },
      ["<C-b>"] = { "scroll_documentation_up", "fallback" },
      ["<C-f>"] = { "scroll_documentation_down", "fallback" },
      -- Snippet jump trong Insert và Select mode; không có đích thì fallback về
      -- mapping thụt lề của core/keymaps.lua.
      ["<Tab>"] = { "snippet_forward", "fallback" },
      ["<S-Tab>"] = { "snippet_backward", "fallback" },
      -- Signature help thủ công: hiện, đang hiện thì đóng; không có Blink
      -- signature (buffer bị loại trừ) thì giữ hành vi mặc định của <C-k>.
      ["<C-k>"] = { "show_signature", "hide_signature", "fallback" },
    },

    completion = {
      -- Tự hiện menu ngay khi gõ, không cần độ dài keyword tối thiểu.
      trigger = { show_on_keyword = true, show_on_trigger_character = true },
      list = {
        max_items = 200,
        -- Tự chọn item đầu tiên để Enter chấp nhận ngay; chỉ chọn, không chèn
        -- vào buffer cho tới khi accept.
        selection = { preselect = true, auto_insert = false },
      },
      accept = {
        auto_brackets = { enabled = true },
      },
      menu = {
        auto_show = true,
        border = "rounded",
        max_height = 12,
        scrollbar = true,
        draw = {
          -- Đúng ba cột: icon, tên, loại. Không có cột source.
          columns = { { "kind_icon" }, { "label" }, { "kind" } },
          components = {
            kind_icon = {
              text = function(ctx)
                local icon = require("mini.icons").get("lsp", ctx.kind)
                return icon .. ctx.icon_gap
              end,
              highlight = function(ctx)
                local _, hl = require("mini.icons").get("lsp", ctx.kind)
                return hl
              end,
            },
          },
        },
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 300,
        window = {
          border = "rounded",
          max_width = 80,
          max_height = 20,
          scrollbar = true,
        },
      },
      ghost_text = { enabled = false },
    },

    sources = {
      default = { "lsp", "path", "snippets", "buffer" },
      providers = {
        lsp = {
          -- Emmet gợi ý cả trong code JS thường ([1].filt, ./Bu...). Đẩy item
          -- Emmet xuống cuối để preselect + Enter không chọn nhầm; abbreviation
          -- như ul>li*2 vẫn đứng đầu vì chỉ Emmet khớp.
          transform_items = function(_, items)
            for _, item in ipairs(items) do
              if item.client_name == "emmet_language_server" then
                item.score_offset = (item.score_offset or 0) - 100
              end
            end
            return items
          end,
        },
        buffer = {
          enabled = function()
            return not vim.b.large_file
          end,
          opts = { get_bufnrs = buffer_bufnrs },
        },
      },
    },

    fuzzy = { implementation = "prefer_rust_with_warning" },

    -- Signature help trong Insert mode do Blink đảm nhận (tự hiện theo trigger
    -- character của LSP server, <C-k> thủ công). Normal mode dùng gK native
    -- (core/lsp.lua). Highlight: BlinkCmpSignatureHelp* của colorscheme.
    signature = {
      enabled = true,
      trigger = { enabled = true },
      window = {
        border = "rounded",
        max_width = 80,
        max_height = 12,
        scrollbar = true,
        show_documentation = true,
      },
    },

    -- Giữ completion native của command-line và terminal.
    cmdline = { enabled = false },
    term = { enabled = false },
  },
  config = function(_, opts)
    require("blink.cmp").setup(opts)
    -- Gộp capabilities của Blink vào cấu hình chung của mọi LSP server. Chạy
    -- trước FileType nên client đầu tiên đã nhận đủ capabilities.
    require("core.lsp").extend_capabilities(require("blink.cmp").get_lsp_capabilities())
  end,
}
