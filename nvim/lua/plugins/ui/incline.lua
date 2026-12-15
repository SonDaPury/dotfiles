-- Floating filename label pinned to the top-right corner of every window.
-- Colors come from the colorscheme's InclineNormal / InclineNormalNC groups
-- (focused / unfocused window); icons from mini.icons.

return {
  "b0o/incline.nvim",
  event = "VeryLazy",
  dependencies = { "nvim-mini/mini.icons" },
  opts = {
    window = {
      margin = { vertical = 0, horizontal = 1 },
    },
    hide = {
      cursorline = true, -- move out of the way when the cursor is on the top line
    },
    render = function(props)
      local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(props.buf), ":t")
      if name == "" then
        name = "[No Name]"
      end
      local icon = require("mini.icons").get("file", name)
      local modified = vim.bo[props.buf].modified and " ●" or ""
      return { icon, " ", name, modified }
    end,
  },
}
