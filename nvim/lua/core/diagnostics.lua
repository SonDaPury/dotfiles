-- Native diagnostics (vim.diagnostic). Source-agnostic: applies to LSP,
-- linters and any plugin that reports through vim.diagnostic.
-- Native keymaps kept as-is: [d / ]d (jump), <C-w>d (float at cursor).

local M = {}

local severity = vim.diagnostic.severity

-- Nerd Font glyphs: times-circle, warning, info-circle, lightbulb.
local icons = {
  [severity.ERROR] = "\u{f057} ",
  [severity.WARN] = "\u{f071} ",
  [severity.INFO] = "\u{f05a} ",
  [severity.HINT] = "\u{f0335} ",
}

local severity_hl = {
  [severity.ERROR] = "DiagnosticError",
  [severity.WARN] = "DiagnosticWarn",
  [severity.INFO] = "DiagnosticInfo",
  [severity.HINT] = "DiagnosticHint",
}

local virtual_text = {
  spacing = 2,
  source = "if_many",
  prefix = "■", -- colored by severity; icons are kept for signs and floats
}

local virtual_lines = { current_line = false }

vim.diagnostic.config({
  virtual_text = virtual_text,
  virtual_lines = false, -- toggled on demand, never together with virtual_text
  signs = {
    text = {
      [severity.ERROR] = icons[severity.ERROR],
      [severity.WARN] = icons[severity.WARN],
      [severity.INFO] = icons[severity.INFO],
      [severity.HINT] = icons[severity.HINT],
    },
  },
  underline = true,
  severity_sort = true, -- errors first in signs, virtual text and floats
  update_in_insert = false, -- refresh on InsertLeave
  float = {
    border = "rounded",
    source = true,
    header = "",
    prefix = function(diagnostic)
      return icons[diagnostic.severity], severity_hl[diagnostic.severity]
    end,
  },
})

-- Undercurl --------------------------------------------------------------------
-- The default DiagnosticUnderline* groups use a straight underline; switch them
-- to undercurl and re-apply after every colorscheme change.

local function set_undercurl()
  for _, name in ipairs({ "Error", "Warn", "Info", "Hint", "Ok" }) do
    local group = "DiagnosticUnderline" .. name
    local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
    hl.underline = nil
    hl.undercurl = true
    vim.api.nvim_set_hl(0, group, hl)
  end
end

set_undercurl()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("core_diagnostic_undercurl", { clear = true }),
  desc = "Use undercurl for diagnostic underlines",
  callback = set_undercurl,
})

-- Toggles (used by keymaps) ------------------------------------------------------

local function notify(msg)
  vim.notify(msg, vim.log.levels.INFO, { title = "Diagnostics" })
end

-- virtual_text state to restore when virtual_lines is turned off.
local text_before_lines = true

function M.toggle()
  local enabled = not vim.diagnostic.is_enabled()
  vim.diagnostic.enable(enabled)
  notify(enabled and "Đã bật diagnostics" or "Đã tắt diagnostics")
end

function M.toggle_virtual_text()
  local enabled = not vim.diagnostic.config().virtual_text
  if enabled then
    -- Never show both: enabling virtual text hides virtual lines.
    vim.diagnostic.config({ virtual_text = virtual_text, virtual_lines = false })
  else
    vim.diagnostic.config({ virtual_text = false })
  end
  notify(enabled and "Đã bật virtual text" or "Đã tắt virtual text")
end

function M.toggle_virtual_lines()
  local config = vim.diagnostic.config()
  local enabled = not config.virtual_lines
  if enabled then
    text_before_lines = config.virtual_text ~= false
    vim.diagnostic.config({ virtual_lines = virtual_lines, virtual_text = false })
  else
    vim.diagnostic.config({ virtual_lines = false, virtual_text = text_before_lines and virtual_text or false })
  end
  notify(enabled and "Đã bật virtual lines" or "Đã tắt virtual lines")
end

return M
