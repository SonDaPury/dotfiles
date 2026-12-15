-- Surround: mini.surround thêm / xóa / thay / tìm / highlight cặp bao quanh.
-- Prefix gs (giữ nguyên s, S, ss, sv của core). Dấu bao có sẵn của plugin:
-- ( ) [ ] { } < >, dấu nháy, t (tag HTML/XML), f (gọi hàm), ? (tự nhập);
-- ký tự khác dùng chính nó làm cặp. Dấu mở ( [ { < thêm khoảng trắng bên
-- trong, dấu đóng thì không. Dùng text object native/Treesitter có sẵn.
-- Phân công: mini.pairs ghép cặp khi gõ, Auto Tag đóng/đổi tên tag tự động.
-- Dot repeat (.) dùng được cho add/delete/replace.

-- Mapping do plugin tạo (kể cả biến thể hậu tố l = trước, n = sau) có desc
-- tiếng Anh; đổi sang tiếng Việt bằng mapset, giữ nguyên rhs của plugin.
local descs = {
  ["Add surrounding"] = "Thêm surround",
  ["Add surrounding to selection"] = "Thêm surround cho vùng chọn",
  ["Delete surrounding"] = "Xóa surround",
  ["Delete previous surrounding"] = "Xóa surround phía trước",
  ["Delete next surrounding"] = "Xóa surround phía sau",
  ["Replace surrounding"] = "Thay surround",
  ["Replace previous surrounding"] = "Thay surround phía trước",
  ["Replace next surrounding"] = "Thay surround phía sau",
  ["Find right surrounding"] = "Tìm dấu đóng surround (phải)",
  ["Find previous right surrounding"] = "Tìm dấu đóng surround phía trước",
  ["Find next right surrounding"] = "Tìm dấu đóng surround phía sau",
  ["Find left surrounding"] = "Tìm dấu mở surround (trái)",
  ["Find previous left surrounding"] = "Tìm dấu mở surround phía trước",
  ["Find next left surrounding"] = "Tìm dấu mở surround phía sau",
  ["Highlight surrounding"] = "Highlight surround",
  ["Highlight previous surrounding"] = "Highlight surround phía trước",
  ["Highlight next surrounding"] = "Highlight surround phía sau",
}

local function localize_descs()
  for _, mode in ipairs({ "n", "x", "o" }) do
    for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
      local desc = map.lhs:sub(1, 2) == "gs" and descs[map.desc]
      if desc then
        map.desc = desc
        vim.fn.mapset(mode, false, map)
      end
    end
  end
end

return {
  {
    "nvim-mini/mini.surround",
    -- Lazy-load theo phím; lazy.nvim phát lại phím sau khi plugin tạo mapping.
    keys = {
      { "gsa", mode = { "n", "x" }, desc = "Thêm surround" },
      { "gsd", desc = "Xóa surround" },
      { "gsr", desc = "Thay surround" },
      { "gsf", mode = { "n", "x", "o" }, desc = "Tìm dấu đóng surround (phải)" },
      { "gsF", mode = { "n", "x", "o" }, desc = "Tìm dấu mở surround (trái)" },
      { "gsh", desc = "Highlight surround" },
    },
    opts = {
      mappings = {
        add = "gsa",
        delete = "gsd",
        find = "gsf",
        find_left = "gsF",
        highlight = "gsh",
        replace = "gsr",
        suffix_last = "l",
        suffix_next = "n",
      },
      search_method = "cover",
      n_lines = 20,
      highlight_duration = 300,
      -- Visual theo dòng/khối: bao quanh theo đúng kiểu vùng chọn.
      respect_selection_type = true,
    },
    config = function(_, opts)
      require("mini.surround").setup(opts)
      localize_descs()
    end,
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "gs", group = "Surround", mode = { "n", "x" } } } },
  },
}
