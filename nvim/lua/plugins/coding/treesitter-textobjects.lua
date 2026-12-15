-- Text objects, di chuyển và swap theo cấu trúc cú pháp (nhánh main).
-- Chỉ hoạt động với ngôn ngữ có query textobjects; không có thì không làm gì.
-- Không ghi đè text object native (iw, i", i(, ib/ab, iB/aB, it...): code block
-- dùng ak/ik. Không dùng ]c/[c (diff native) và ]d/[d (diagnostic native).

local function select(query)
  return function()
    require("nvim-treesitter-textobjects.select").select_textobject(query, "textobjects")
  end
end

local function move(method, query)
  return function()
    require("nvim-treesitter-textobjects.move")[method](query, "textobjects")
  end
end

local function swap(method, query)
  return function()
    require("nvim-treesitter-textobjects.swap")[method](query)
  end
end

local xo, nxo = { "x", "o" }, { "n", "x", "o" }

return {
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    -- Load ở lần bấm phím đầu tiên; lazy.nvim phát lại phím sau khi load.
    keys = {
      -- Text objects (Visual, Operator-pending)
      { "af", select("@function.outer"), mode = xo, desc = "Quanh function" },
      { "if", select("@function.inner"), mode = xo, desc = "Trong function" },
      { "ac", select("@class.outer"), mode = xo, desc = "Quanh class" },
      { "ic", select("@class.inner"), mode = xo, desc = "Trong class" },
      { "aa", select("@parameter.outer"), mode = xo, desc = "Quanh argument" },
      { "ia", select("@parameter.inner"), mode = xo, desc = "Trong argument" },
      { "ak", select("@block.outer"), mode = xo, desc = "Quanh code block" },
      { "ik", select("@block.inner"), mode = xo, desc = "Trong code block" },
      { "ai", select("@conditional.outer"), mode = xo, desc = "Quanh điều kiện" },
      { "ii", select("@conditional.inner"), mode = xo, desc = "Trong điều kiện" },
      { "al", select("@loop.outer"), mode = xo, desc = "Quanh vòng lặp" },
      { "il", select("@loop.inner"), mode = xo, desc = "Trong vòng lặp" },

      -- Di chuyển (Normal, Visual, Operator-pending), có ghi vào jumplist.
      -- ]t/[t/]T/[T và ]a/[a thay phím native tag/arglist (:tnext, :next vẫn dùng được).
      { "]f", move("goto_next_start", "@function.outer"), mode = nxo, desc = "Đầu function tiếp theo" },
      { "[f", move("goto_previous_start", "@function.outer"), mode = nxo, desc = "Đầu function trước đó" },
      { "]F", move("goto_next_end", "@function.outer"), mode = nxo, desc = "Cuối function tiếp theo" },
      { "[F", move("goto_previous_end", "@function.outer"), mode = nxo, desc = "Cuối function trước đó" },
      { "]t", move("goto_next_start", "@class.outer"), mode = nxo, desc = "Đầu class tiếp theo" },
      { "[t", move("goto_previous_start", "@class.outer"), mode = nxo, desc = "Đầu class trước đó" },
      { "]T", move("goto_next_end", "@class.outer"), mode = nxo, desc = "Cuối class tiếp theo" },
      { "[T", move("goto_previous_end", "@class.outer"), mode = nxo, desc = "Cuối class trước đó" },
      { "]a", move("goto_next_start", "@parameter.inner"), mode = nxo, desc = "Argument tiếp theo" },
      { "[a", move("goto_previous_start", "@parameter.inner"), mode = nxo, desc = "Argument trước đó" },

      -- Swap (Normal)
      { "<leader>csa", swap("swap_next", "@parameter.inner"), desc = "Swap với argument sau" },
      { "<leader>csA", swap("swap_previous", "@parameter.inner"), desc = "Swap với argument trước" },
      { "<leader>csf", swap("swap_next", "@function.outer"), desc = "Swap với function sau" },
      { "<leader>csF", swap("swap_previous", "@function.outer"), desc = "Swap với function trước" },
    },
    opts = {
      select = {
        lookahead = true, -- con trỏ ngoài object: chọn object tiếp theo trên dòng
        include_surrounding_whitespace = false,
        -- Mặc định characterwise; function/class ngoài chọn theo dòng.
        selection_modes = {
          ["@function.outer"] = "V",
          ["@class.outer"] = "V",
        },
      },
      move = { set_jumps = true },
    },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>cs", group = "Swap" } } },
  },
}
