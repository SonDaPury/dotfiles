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

-- Enclosing function -------------------------------------------------------------
-- [m / ]m: nhảy tới đầu/cuối function đang chứa con trỏ (thay [m ]m native).
-- Phạm vi function lấy từ capture @function.outer của query textobjects, nên
-- tự hỗ trợ mọi ngôn ngữ có query đó (kể cả ngôn ngữ nhúng như JS trong HTML).

-- So sánh vị trí (row, col) 0-based.
local function before(a, b)
  return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
end

-- Range Treesitter có end exclusive: đổi sang vị trí ký tự cuối cùng.
local function last_char(buf, erow, ecol)
  if ecol > 0 then
    return { erow, ecol - 1 }
  end
  local prev = math.max(erow - 1, 0)
  local line = vim.api.nvim_buf_get_lines(buf, prev, prev + 1, false)[1] or ""
  return { prev, math.max(#line - 1, 0) }
end

-- Các range @function.outer chứa vị trí `pos`, dạng { start = {r, c}, stop = {r, c} }.
local function enclosing_functions(buf, pos)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    return {}
  end
  parser:parse({ pos[1], pos[1] + 1 })
  local ltree = parser:language_for_range({ pos[1], pos[2], pos[1], pos[2] })
  local query = vim.treesitter.query.get(ltree:lang(), "textobjects")
  if not query then
    return {}
  end

  local result = {}
  for _, tree in ipairs(ltree:trees()) do
    -- Chỉ match giao với dòng con trỏ: function bao quanh luôn chứa dòng này.
    for _, match, metadata in query:iter_matches(tree:root(), buf, pos[1], pos[1] + 1) do
      for id, nodes in pairs(match) do
        if query.captures[id] == "function.outer" then
          local srow, scol, erow, ecol
          local range = metadata[id] and metadata[id].range
          if range then
            srow, scol, erow, ecol = range[1], range[2], range[3], range[4]
          else
            srow, scol = nodes[1]:range()
            local _, _, last_row, last_col = nodes[#nodes]:range()
            erow, ecol = last_row, last_col
          end
          -- Chứa con trỏ: start <= pos < end (end exclusive).
          if not before(pos, { srow, scol }) and before(pos, { erow, ecol }) then
            table.insert(result, { start = { srow, scol }, stop = last_char(buf, erow, ecol) })
          end
        end
      end
    end
  end
  return result
end

---@param edge "start"|"stop"
local function goto_enclosing(edge)
  return function()
    local buf = vim.api.nvim_get_current_buf()
    if vim.bo[buf].buftype ~= "" or vim.b[buf].large_file then
      return
    end
    local cursor = vim.api.nvim_win_get_cursor(0)
    local pos = { cursor[1] - 1, cursor[2] }
    local origin = pos

    for _ = 1, vim.v.count1 do
      -- Function nhỏ nhất bao quanh có biên khác vị trí hiện tại; đang ở biên
      -- thì function đó bị loại và function cha được chọn.
      local best
      for _, fn in ipairs(enclosing_functions(buf, pos)) do
        local target = fn[edge]
        local moves = edge == "start" and before(target, pos) or before(pos, target)
        if moves and (not best or before(best, target) == (edge == "start")) then
          best = target
        end
      end
      if not best then
        break -- hết function cha: dừng ở function ngoài cùng
      end
      pos = best
    end

    if pos == origin then
      return
    end
    vim.cmd("normal! m'") -- một entry jumplist cho cả lần nhảy (kể cả có count)
    vim.api.nvim_win_set_cursor(0, { pos[1] + 1, pos[2] })
    vim.cmd("normal! zv") -- chỉ mở fold cần thiết để thấy vị trí đích
  end
end

return {
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    branch = "main",
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    init = function()
      -- ftplugin native (python, ruby, gdscript, eiffel) tự map [m/]m dạng
      -- buffer-local, che mất keymap global: chỉ xóa hai keymap Normal đó.
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("plugins_ts_enclosing", { clear = true }),
        desc = "Dùng [m/]m Treesitter thay keymap của ftplugin",
        callback = function(args)
          for _, lhs in ipairs({ "[m", "]m" }) do
            if vim.fn.maparg(lhs, "n", false, true).buffer == 1 then
              vim.keymap.del("n", lhs, { buf = args.buf })
            end
          end
        end,
      })
    end,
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
      { "[m", goto_enclosing("start"), desc = "Đầu function đang chứa con trỏ" },
      { "]m", goto_enclosing("stop"), desc = "Cuối function đang chứa con trỏ" },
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
