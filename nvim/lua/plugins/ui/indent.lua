-- Indent guides (indent-blankline, dashed, low contrast) + active scope
-- (mini.indentscope, solid, highlighted). Colors come from the colorscheme's
-- IblIndent and MiniIndentscopeSymbol groups; neither sets a background, so
-- the transparent background is kept.

-- Shared by both plugins.
local exclude_filetypes = {
  "help",
  "qf",
  "man",
  "checkhealth",
  "lazy",
  "mason",
  "notify",
  "trouble",
  "dashboard",
  "alpha",
  "ministarter",
  "snacks_dashboard",
  "neo-tree",
  "NvimTree",
  "oil",
  "minifiles",
  "toggleterm",
  "Trouble",
}
local exclude_buftypes = { "terminal", "nofile", "quickfix", "prompt", "help" }

local enabled = true

-- Toggle both plugins together.
local function toggle()
  enabled = not enabled
  require("ibl").update({ enabled = enabled })
  vim.g.miniindentscope_disable = not enabled
  if enabled then
    require("mini.indentscope").draw()
  else
    require("mini.indentscope").undraw()
  end
  vim.notify(enabled and "Đã bật indent guides" or "Đã tắt indent guides", vim.log.levels.INFO, { title = "Indent" })
end

local file_events = { "BufReadPost", "BufNewFile", "BufWritePre" }

return {
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    event = file_events,
    keys = {
      { "<leader>ui", toggle, desc = "Bật/tắt indent guides và scope" },
    },
    opts = {
      indent = {
        char = "┊",
        tab_char = "┊",
        priority = 1, -- below mini.indentscope (priority 2) where they overlap
      },
      whitespace = {
        remove_blankline_trail = true, -- no guides drawn into trailing whitespace
      },
      scope = { enabled = false }, -- the active scope is drawn by mini.indentscope
      exclude = {
        filetypes = exclude_filetypes,
        buftypes = exclude_buftypes,
      },
    },
  },
  {
    "nvim-mini/mini.indentscope",
    event = file_events,
    init = function()
      -- Disable in excluded buffers (mini.indentscope reads b:miniindentscope_disable).
      vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "TermOpen" }, {
        group = vim.api.nvim_create_augroup("plugins_indentscope_exclude", { clear = true }),
        desc = "Disable mini.indentscope in utility buffers",
        callback = function(args)
          local buf = args.buf
          if
            vim.tbl_contains(exclude_filetypes, vim.bo[buf].filetype)
            or vim.tbl_contains(exclude_buftypes, vim.bo[buf].buftype)
          then
            vim.b[buf].miniindentscope_disable = true
          end
        end,
      })
    end,
    opts = function()
      local indentscope = require("mini.indentscope")
      return {
        symbol = "│",
        options = {
          border = "both", -- scope bounded by the lines above and below
        },
        draw = {
          delay = 0,
          -- Grow the scope line out from the cursor; 200ms in total,
          -- whatever the scope size.
          animation = indentscope.gen_animation.quadratic({ easing = "out", duration = 200, unit = "total" }),
          priority = 2,
        },
        -- Display only: no text objects or motions.
        mappings = {
          object_scope = "",
          object_scope_with_border = "",
          goto_top = "",
          goto_bottom = "",
        },
      }
    end,
  },
}
