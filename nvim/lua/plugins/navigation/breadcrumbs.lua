-- Breadcrumb: dropbar.nvim trên winbar native của mỗi editor window.
-- Nguồn: path + (LSP, fallback Treesitter) cho code, path + heading cho markdown,
-- chỉ path cho file không có LSP/Treesitter.
-- Dropbar tự lazy-load (setup ở FileType đầu tiên), không thêm event nào khác.

-- Filetype tiện ích không bao giờ có breadcrumb (phần lớn đã bị loại vì buftype).
local excluded_ft = {
  ["neo-tree"] = true,
  Outline = true,
  fzf = true,
  qf = true,
  help = true,
  lazy = true,
  mason = true,
  notify = true,
}

local labels = "asdfghjklqwertyuiopzxcvbnm" -- giống flash
local winbar_expr = "%{%v:lua.dropbar()%}"

-- Chỉ file thật: có tên, buftype rỗng, cửa sổ thường (không float), < 1MB.
local function enable(buf, win)
  if vim.g.breadcrumbs_disabled then
    return false
  end
  if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then
    return false
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if
    name == ""
    or vim.bo[buf].buftype ~= ""
    or excluded_ft[vim.bo[buf].filetype]
    or vim.fn.win_gettype(win) ~= ""
    or vim.wo[win].winbar ~= "" -- winbar đã do thứ khác (hoặc chính dropbar) đặt
  then
    return false
  end
  -- File lớn (cùng ngưỡng với Treesitter): không gắn breadcrumb.
  local stat = vim.uv.fs_stat(name)
  return not (stat and stat.size > 1024 * 1024) and vim.api.nvim_buf_line_count(buf) <= 20000
end

-- <leader>ub: bật/tắt breadcrumb cho mọi window.
local function toggle()
  vim.g.breadcrumbs_disabled = not vim.g.breadcrumbs_disabled
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.g.breadcrumbs_disabled then
      if vim.wo[win].winbar == winbar_expr then
        vim.wo[win][0].winbar = ""
      end
    else
      require("dropbar.utils.bar").attach(vim.api.nvim_win_get_buf(win), win)
    end
  end
  vim.notify("Breadcrumb: " .. (vim.g.breadcrumbs_disabled and "tắt" or "bật"))
end

local function current_menu()
  return require("dropbar.utils.menu").get_current()
end

-- Menu hiện tại và entry dưới con trỏ.
local function current_entry()
  local menu = current_menu()
  if not menu then
    return
  end
  return menu, menu.entries[vim.api.nvim_win_get_cursor(menu.win)[1]]
end

return {
  "Bekaboo/dropbar.nvim",
  lazy = false, -- dropbar tự trì hoãn setup tới FileType đầu tiên
  dependencies = { "nvim-mini/mini.icons" },
  keys = {
    {
      "<leader>;",
      function()
        require("dropbar.api").pick()
      end,
      desc = "Chọn thành phần breadcrumb",
    },
    {
      "[;",
      function()
        require("dropbar.api").goto_context_start()
      end,
      desc = "Về đầu context hiện tại",
    },
    {
      "];",
      function()
        require("dropbar.api").select_next_context()
      end,
      desc = "Chọn context tiếp theo",
    },
    { "<leader>ub", toggle, desc = "Bật/tắt breadcrumb" },
  },
  opts = function()
    local MiniIcons = require("mini.icons")

    -- Icon symbol kind: lấy từ mini.icons, kind nào mini.icons không có thì giữ
    -- icon mặc định của dropbar (vd. các node Treesitter như IfStatement).
    local symbols = vim.deepcopy(require("dropbar.configs").opts.icons.kinds.symbols)
    for kind in pairs(symbols) do
      local icon, _, is_default = MiniIcons.get("lsp", kind:lower())
      if not is_default then
        symbols[kind] = icon .. " "
      end
    end

    return {
      icons = {
        kinds = {
          symbols = symbols,
          dir_icon = function(path)
            local icon, hl = MiniIcons.get("directory", path)
            return icon .. " ", hl
          end,
          -- file_icon: giữ mặc định, dùng nvim-web-devicons do mini.icons mock.
        },
        ui = {
          bar = { separator = " › ", extends = "…" },
        },
      },
      bar = {
        enable = enable,
        truncate = true, -- rút gọn từ trái, giữ tên file và symbol gần con trỏ
        pick = { pivots = labels },
      },
      -- Khi thiếu chỗ, dropbar rút gọn các thành phần xa trước; min_widths[1] là
      -- độ rộng tối thiểu của thành phần cuối mỗi source (tên file, symbol gần nhất).
      sources = {
        path = { min_widths = { 20 } },
        lsp = { min_widths = { 16 } },
        treesitter = { min_widths = { 16 } },
        markdown = { min_widths = { 16 } },
      },
      symbol = {
        jump = {
          -- Căn giữa code sau khi nhảy.
          reorient = function(win)
            vim.api.nvim_win_call(win, function()
              vim.cmd("normal! zz")
            end)
          end,
        },
      },
      menu = {
        preview = true, -- preview + highlight phạm vi symbol, hủy thì khôi phục view
        scrollbar = { enable = true },
        win_configs = { border = "rounded" },
        keymaps = {
          ["i"] = false, -- không dùng fuzzy finder của dropbar
          -- h: đóng submenu, quay về menu cha.
          ["h"] = function()
            local menu = current_menu()
            if menu and menu.prev_menu then
              menu:close()
            end
          end,
          -- Mỗi entry gồm [mũi tên submenu, symbol]: l bấm mũi tên, <CR> bấm symbol.
          ["l"] = function()
            local menu, entry = current_entry()
            local indicator = entry and entry.components[1]
            if indicator and indicator.on_click then
              menu:click_on(indicator, nil, 1, "l")
            end
          end,
          -- <CR>: nhảy tới symbol/file (thư mục thì mở nội dung).
          ["<CR>"] = function()
            local menu, entry = current_entry()
            local symbol = entry and entry.components[#entry.components]
            if symbol then
              menu:click_on(symbol, nil, 1, "l")
            end
          end,
        },
      },
    }
  end,
}
