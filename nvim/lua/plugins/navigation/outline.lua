-- Symbol outline: outline.nvim ở sidebar bên phải, mỗi tabpage một outline.
-- Nguồn symbol: LSP native (document symbols), markdown, norg, man; không dùng CoC.
-- Buffer outline có buftype=nofile và không listed nên bufferline, indent guides
-- và color preview tự bỏ qua.

-- <leader>O: focus outline, mở nếu chưa mở.
local function focus()
  local outline = require("outline")
  if outline.is_open() then
    outline.focus_outline()
  else
    outline.open_outline({ focus_outline = true })
  end
end

-- Icon theo symbol kind từ mini.icons; trả về nil để dùng icon mặc định của
-- outline khi mini.icons không có kind đó.
local function icon_fetcher(kind)
  local icon, _, is_default = require("mini.icons").get("lsp", kind:lower())
  if is_default then
    return nil
  end
  return icon .. " "
end

return {
  "hedyhli/outline.nvim",
  cmd = { "Outline", "OutlineOpen", "OutlineFocusOutline" },
  dependencies = { "nvim-mini/mini.icons" },
  keys = {
    { "<leader>o", "<Cmd>Outline<CR>", desc = "Bật/tắt outline" },
    { "<leader>O", focus, desc = "Focus outline" },
  },
  opts = {
    outline_window = {
      position = "right",
      width = 35,
      relative_width = false, -- 35 cột cố định
      auto_width = { enabled = false },
      wrap = false,
      focus_on_open = true,
      auto_close = false, -- không đóng sau khi nhảy
      auto_jump = false, -- duyệt node không di chuyển editor
      show_numbers = false,
      show_relative_numbers = false,
      show_cursorline = true,
      center_on_jump = true,
      jump_highlight_duration = 300,
      no_provider_message = "Không có provider hỗ trợ buffer này",
    },
    outline_items = {
      show_symbol_details = false,
      show_symbol_lineno = false,
      highlight_hovered_item = true, -- symbol hiện tại và các node cha
      auto_set_cursor = true, -- theo vị trí con trỏ trong editor
    },
    guides = { enabled = true },
    symbol_folding = {
      autofold_depth = 1,
      auto_unfold = { hovered = true },
    },
    preview_window = {
      auto_preview = false,
      live = false, -- preview chỉ để xem, không chỉnh sửa
      border = "rounded",
    },
    providers = {
      priority = { "lsp", "markdown", "norg", "man" },
    },
    symbols = {
      filter = nil, -- không lọc symbol kind
      icon_fetcher = icon_fetcher,
    },
    keymaps = {
      show_help = "?",
      close = { "<Esc>", "q" },
      goto_location = "<CR>",
      peek_location = "o",
      restore_location = "<C-g>",
      hover_symbol = "<C-space>",
      toggle_preview = "K",
      rename_symbol = "r",
      code_actions = "a",
      fold = "h",
      unfold = "l",
      fold_toggle = "<Tab>",
      fold_toggle_all = "<S-Tab>",
      fold_all = "W",
      unfold_all = "E",
      fold_reset = "R",
      -- Không chiếm <C-j>/<C-k> (để dành cho điều hướng window).
      down_and_jump = {},
      up_and_jump = {},
    },
  },
}
