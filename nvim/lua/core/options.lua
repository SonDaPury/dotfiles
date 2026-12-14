-- Native Neovim options. No plugins, keymaps, autocmds or LSP here.
-- Filetype-specific overrides belong in after/ftplugin/<filetype>.lua.
--
-- Already Neovim defaults (intentionally not set):
--   hlsearch, incsearch, autoindent, autoread, swapfile, wrap,
--   history=10000, ttimeoutlen=50, shell=$SHELL.
-- Undo, swap and shada files live in stdpath("state"), outside this repository.

local opt = vim.opt

-- Line numbers
opt.number = true
opt.relativenumber = true

-- Indentation (global default: 2 spaces)
opt.expandtab = true
opt.tabstop = 2
opt.shiftwidth = 2
opt.softtabstop = -1 -- follow shiftwidth
opt.shiftround = true -- round indent to multiple of shiftwidth
opt.smartindent = true

-- Search
opt.ignorecase = true
opt.smartcase = true -- case-sensitive when the pattern has uppercase

-- UI
opt.termguicolors = true -- 24-bit true color
opt.cursorline = true
opt.signcolumn = "yes" -- fixed width, avoids text shifting
opt.laststatus = 3 -- single global statusline
opt.winborder = "rounded" -- default border for floating windows

-- Scrolling
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Text display
opt.linebreak = true -- wrap at word boundaries
opt.breakindent = true -- keep indentation on wrapped lines

-- Window management
opt.splitright = true
opt.splitbelow = true
opt.splitkeep = "screen" -- keep text in place when splitting

-- File management
opt.undofile = true -- persistent undo (stored in stdpath("state"))
opt.confirm = true -- ask instead of failing on unsaved changes

-- Clipboard: sync with the system clipboard when a provider exists.
-- Deferred because provider detection can slow down startup.
vim.schedule(function()
  if vim.fn.has("clipboard") == 1 then
    vim.opt.clipboard = "unnamedplus"
  end
end)

-- Command line
opt.inccommand = "split" -- live preview of :substitute in a split
opt.wildmode = "longest:full,full"
opt.wildignorecase = true

-- Folding (native, everything open by default)
opt.foldmethod = "indent"
opt.foldlevel = 99
opt.foldlevelstart = 99

-- Performance
opt.updatetime = 250 -- faster CursorHold and swap writes
opt.timeoutlen = 500 -- mapped sequence timeout

-- Mouse
opt.mouse = "a"
