-- Bufferline: listed buffers as tabs, closed safely with mini.bufremove.
-- Icons come from mini.icons through its nvim-web-devicons mock.

-- Buffers in bufferline's visible order (follows manual reordering).
local function visible_buffers()
  return vim.tbl_map(function(e)
    return e.id
  end, require("bufferline").get_elements().elements)
end

-- File buffers only: explorer, terminal and utility buffers are never
-- touched by bulk closes.
local function is_file_buffer(buf)
  return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == ""
end

local function is_empty_buffer(buf)
  return vim.api.nvim_buf_get_name(buf) == ""
    and vim.bo[buf].buftype == ""
    and not vim.bo[buf].modified
    and vim.api.nvim_buf_line_count(buf) == 1
    and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
end

-- Safe delete; asks before dropping unsaved changes. Returns true on success.
local function remove(buf)
  return require("mini.bufremove").delete(buf, false) ~= false
end

-- Close `buf` (default: current). The current window then shows the visible
-- neighbour on the right, else on the left; windows are never closed.
local function close(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  local order = visible_buffers()
  local target
  for i, id in ipairs(order) do
    if id == buf then
      target = order[i + 1] or order[i - 1]
      break
    end
  end
  local win = vim.api.nvim_get_current_win()
  local was_current = vim.api.nvim_win_get_buf(win) == buf
  if not remove(buf) then
    return false
  end
  if was_current and target and vim.api.nvim_buf_is_valid(target) and vim.bo[target].buflisted then
    vim.api.nvim_win_set_buf(win, target)
  end
  return true
end

local function close_others()
  local current = vim.api.nvim_get_current_buf()
  for _, buf in ipairs(visible_buffers()) do
    if buf ~= current and is_file_buffer(buf) then
      remove(buf)
    end
  end
end

local function close_all()
  close_others()
  local current = vim.api.nvim_get_current_buf()
  if is_file_buffer(current) and not is_empty_buffer(current) and remove(current) then
    -- Show an empty buffer, not a remaining terminal/utility buffer.
    if not is_empty_buffer(vim.api.nvim_get_current_buf()) then
      vim.cmd.enew()
    end
  end
end

return {
  {
    "nvim-mini/mini.bufremove",
    lazy = true, -- loaded on require()
    opts = {},
  },
  {
    "akinsho/bufferline.nvim",
    event = "VeryLazy", -- after the colorscheme (lazy = false) and UI startup
    dependencies = { "nvim-mini/mini.icons", "nvim-mini/mini.bufremove" },
    keys = {
      { "<leader>bd", close, desc = "Đóng buffer hiện tại" },
      { "<S-h>", "<Cmd>BufferLineCyclePrev<CR>", desc = "Sang buffer bên trái" },
      { "<S-l>", "<Cmd>BufferLineCycleNext<CR>", desc = "Sang buffer bên phải" },
      { "<b", "<Cmd>BufferLineMovePrev<CR>", desc = "Di chuyển buffer sang trái" },
      { ">b", "<Cmd>BufferLineMoveNext<CR>", desc = "Di chuyển buffer sang phải" },
      { "<leader>bo", close_others, desc = "Đóng các buffer khác" },
      { "<leader>bO", close_all, desc = "Đóng tất cả buffer" },
    },
    opts = {
      options = {
        mode = "buffers",
        always_show_bufferline = true,
        -- Keep the highlights below; otherwise the colorscheme's
        -- BufferLineIndicatorSelected (fg only) drops the selected background.
        themable = false,
        -- Mouse close button and right click use the same safe delete.
        close_command = close,
        right_mouse_command = close,
        diagnostics = "nvim_lsp", -- reads vim.diagnostic
        diagnostics_indicator = function(_, _, diag)
          local parts = {}
          if diag.error then
            table.insert(parts, "\u{f057} " .. diag.error)
          end
          if diag.warning then
            table.insert(parts, "\u{f071} " .. diag.warning)
          end
          return table.concat(parts, " ")
        end,
      },
      -- Make the current buffer stand out: with the transparent colorscheme
      -- every tab shares the terminal background, so give the selected one a
      -- ivory background (Solarized base3) with dark bold text.
      highlights = function(defaults)
        local c = require("solarized-osaka.colors").setup()
        local hl = vim.deepcopy(defaults.highlights)
        for name, group in pairs(hl) do
          if name:match("_selected$") then
            group.bg = c.base3
          end
        end
        local function set(name, attrs)
          hl[name] = vim.tbl_extend("force", hl[name] or {}, attrs)
        end
        set("buffer_selected", { fg = c.base04, bold = true, italic = false })
        -- Other text on the tab must stay readable on the light background.
        set("close_button_selected", { fg = c.base04 })
        set("duplicate_selected", { fg = c.base01 })
        set("numbers_selected", { fg = c.base04 })
        set("indicator_selected", { fg = c.yellow500 })
        return hl
      end,
    },
  },
}
