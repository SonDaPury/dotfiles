-- Colorscheme: registry variant, picker (fzf-lua) có live preview, lưu và
-- khôi phục lựa chọn. Plugin colorscheme khai báo ở plugins/ui/colorscheme.lua.
--
-- Mỗi variant là một mục riêng, id duy nhất (vd. "catppuccin-mocha"). Variant
-- chọn bằng tên colorscheme riêng hoặc qua biến g:/option của plugin (pre).
-- Thêm colorscheme: thêm plugin vào M.plugins (setup chung) và các variant
-- vào M.variants; thêm spec lazy.nvim tương ứng ở plugins/ui/colorscheme.lua.
--
-- Lựa chọn lưu ở stdpath("state")/colorscheme.json (ngoài dotfiles), chỉ ghi
-- khi xác nhận (Enter) và apply thành công.

local M = {}

M.default_id = "solarized-osaka"
M.state_file = vim.fs.joinpath(vim.fn.stdpath("state"), "colorscheme.json")

-- Nền trong suốt chỉ bật cho Solarized Osaka; các colorscheme khác dùng nền
-- của chính nó.

---@class ColorschemePlugin
---@field name string Tên plugin trong lazy.nvim
---@field setup? fun() Cấu hình chung, chạy một lần trước lần apply đầu tiên

---@type table<string, ColorschemePlugin>
M.plugins = {
  solarized = {
    name = "solarized-osaka.nvim",
    setup = function()
      require("solarized-osaka").setup({ transparent = true })
    end,
  },
  tokyonight = {
    name = "tokyonight.nvim",
    setup = function()
      require("tokyonight").setup({ transparent = false })
    end,
  },
  catppuccin = {
    name = "catppuccin",
    setup = function()
      require("catppuccin").setup({ transparent_background = false })
    end,
  },
  kanagawa = {
    name = "kanagawa.nvim",
    setup = function()
      require("kanagawa").setup({ transparent = false })
    end,
  },
  nightfox = {
    name = "nightfox.nvim",
    setup = function()
      require("nightfox").setup({ options = { transparent = false } })
    end,
  },
  everforest = {
    name = "everforest",
    setup = function()
      vim.g.everforest_transparent_background = 0
    end,
  },
  vague = {
    name = "vague.nvim",
    setup = function()
      require("vague").setup({ transparent = false })
    end,
  },
  gruvbox_material = {
    name = "gruvbox-material",
    setup = function()
      vim.g.gruvbox_material_transparent_background = 0
    end,
  },
  rose_pine = {
    name = "rose-pine",
    setup = function()
      require("rose-pine").setup({ styles = { transparency = false } })
    end,
  },
  onedarkpro = {
    name = "onedarkpro.nvim",
    setup = function()
      require("onedarkpro").setup({ options = { transparency = false } })
    end,
  },
  nightfly = {
    name = "nightfly",
    setup = function()
      vim.g.nightflyTransparent = false
    end,
  },
  vscode = {
    name = "vscode.nvim",
    setup = function()
      require("vscode").setup({ transparent = false })
    end,
  },
  nordic = {
    name = "nordic.nvim",
    setup = function()
      require("nordic").setup({ transparent = { bg = false, float = false } })
    end,
  },
  eldritch = {
    name = "eldritch.nvim",
    setup = function()
      require("eldritch").setup({ transparent = false })
    end,
  },
  dracula = {
    name = "dracula.nvim",
  },
  zenbones = {
    name = "zenbones.nvim",
    setup = function()
      -- Mỗi flavor đọc biến cấu hình theo tiền tố tên của nó.
      for _, flavor in ipairs({
        "zenbones",
        "zenwritten",
        "neobones",
        "vimbones",
        "rosebones",
        "forestbones",
        "nordbones",
        "tokyobones",
        "seoulbones",
        "duckbones",
        "zenburned",
        "kanagawabones",
      }) do
        vim.g[flavor .. "_transparent_background"] = false
      end
    end,
  },
}

---@class ColorschemeVariant
---@field id string
---@field name string Tên colorscheme hiển thị
---@field variant string Tên variant hiển thị
---@field plugin string Khóa trong M.plugins
---@field colorscheme string Tên dùng cho :colorscheme
---@field background "dark"|"light"
---@field pre? fun() Đặt biến/option riêng của variant trước khi apply

---@type ColorschemeVariant[]
M.variants = {}

local function add(plugin, name, list)
  for _, v in ipairs(list) do
    v.plugin, v.name = plugin, name
    table.insert(M.variants, v)
  end
end

add("solarized", "Solarized Osaka", {
  { id = "solarized-osaka", variant = "Dark", colorscheme = "solarized-osaka", background = "dark" },
  { id = "solarized-osaka-vivid", variant = "Vivid", colorscheme = "solarized-osaka-vivid", background = "dark" },
  { id = "solarized-osaka-light", variant = "Light", colorscheme = "solarized-osaka-light", background = "light" },
})

add("tokyonight", "Tokyo Night", {
  { id = "tokyonight-night", variant = "Night", colorscheme = "tokyonight-night", background = "dark" },
  { id = "tokyonight-storm", variant = "Storm", colorscheme = "tokyonight-storm", background = "dark" },
  { id = "tokyonight-moon", variant = "Moon", colorscheme = "tokyonight-moon", background = "dark" },
  { id = "tokyonight-day", variant = "Day", colorscheme = "tokyonight-day", background = "light" },
})

add("catppuccin", "Catppuccin", {
  { id = "catppuccin-latte", variant = "Latte", colorscheme = "catppuccin-latte", background = "light" },
  { id = "catppuccin-frappe", variant = "Frappé", colorscheme = "catppuccin-frappe", background = "dark" },
  { id = "catppuccin-macchiato", variant = "Macchiato", colorscheme = "catppuccin-macchiato", background = "dark" },
  { id = "catppuccin-mocha", variant = "Mocha", colorscheme = "catppuccin-mocha", background = "dark" },
})

add("kanagawa", "Kanagawa", {
  { id = "kanagawa-wave", variant = "Wave", colorscheme = "kanagawa-wave", background = "dark" },
  { id = "kanagawa-dragon", variant = "Dragon", colorscheme = "kanagawa-dragon", background = "dark" },
  { id = "kanagawa-lotus", variant = "Lotus", colorscheme = "kanagawa-lotus", background = "light" },
})

add("nightfox", "Nightfox", {
  { id = "nightfox", variant = "Nightfox", colorscheme = "nightfox", background = "dark" },
  { id = "dayfox", variant = "Dayfox", colorscheme = "dayfox", background = "light" },
  { id = "dawnfox", variant = "Dawnfox", colorscheme = "dawnfox", background = "light" },
  { id = "duskfox", variant = "Duskfox", colorscheme = "duskfox", background = "dark" },
  { id = "nordfox", variant = "Nordfox", colorscheme = "nordfox", background = "dark" },
  { id = "terafox", variant = "Terafox", colorscheme = "terafox", background = "dark" },
  { id = "carbonfox", variant = "Carbonfox", colorscheme = "carbonfox", background = "dark" },
})

-- Everforest / Gruvbox Material: variant qua background + g:*_background
-- (độ tương phản); Gruvbox Material thêm palette g:*_foreground.
local contrasts = { { "hard", "Hard" }, { "medium", "Medium" }, { "soft", "Soft" } }
local backgrounds = { { "dark", "Dark" }, { "light", "Light" } }

local everforest = {}
for _, bg in ipairs(backgrounds) do
  for _, c in ipairs(contrasts) do
    table.insert(everforest, {
      id = ("everforest-%s-%s"):format(bg[1], c[1]),
      variant = ("%s %s"):format(bg[2], c[2]),
      colorscheme = "everforest",
      background = bg[1],
      pre = function()
        vim.g.everforest_background = c[1]
      end,
    })
  end
end
add("everforest", "Everforest", everforest)

local gruvbox = {}
for _, bg in ipairs(backgrounds) do
  for _, c in ipairs(contrasts) do
    for _, palette in ipairs({ { "material", "Material" }, { "mix", "Mix" }, { "original", "Original" } }) do
      table.insert(gruvbox, {
        id = ("gruvbox-material-%s-%s-%s"):format(bg[1], c[1], palette[1]),
        variant = ("%s %s %s"):format(bg[2], c[2], palette[2]),
        colorscheme = "gruvbox-material",
        background = bg[1],
        pre = function()
          vim.g.gruvbox_material_background = c[1]
          vim.g.gruvbox_material_foreground = palette[1]
        end,
      })
    end
  end
end
add("gruvbox_material", "Gruvbox Material", gruvbox)

add("vague", "Vague", {
  { id = "vague", variant = "Vague", colorscheme = "vague", background = "dark" },
})

add("rose_pine", "Rosé Pine", {
  { id = "rose-pine-main", variant = "Main", colorscheme = "rose-pine-main", background = "dark" },
  { id = "rose-pine-moon", variant = "Moon", colorscheme = "rose-pine-moon", background = "dark" },
  { id = "rose-pine-dawn", variant = "Dawn", colorscheme = "rose-pine-dawn", background = "light" },
})

add("onedarkpro", "OneDark Pro", {
  { id = "onedark", variant = "One Dark", colorscheme = "onedark", background = "dark" },
  { id = "onedark-vivid", variant = "One Dark Vivid", colorscheme = "onedark_vivid", background = "dark" },
  { id = "onedark-dark", variant = "One Dark Dark", colorscheme = "onedark_dark", background = "dark" },
  { id = "onelight", variant = "One Light", colorscheme = "onelight", background = "light" },
  { id = "vaporwave", variant = "Vaporwave", colorscheme = "vaporwave", background = "dark" },
})

add("nightfly", "Nightfly", {
  { id = "nightfly", variant = "Nightfly", colorscheme = "nightfly", background = "dark" },
})

-- vscode.nvim chọn Dark/Light theo 'background'.
add("vscode", "VS Code", {
  { id = "vscode-dark", variant = "Dark", colorscheme = "vscode", background = "dark" },
  { id = "vscode-light", variant = "Light", colorscheme = "vscode", background = "light" },
})

add("nordic", "Nordic", {
  { id = "nordic", variant = "Nordic", colorscheme = "nordic", background = "dark" },
})

add("eldritch", "Eldritch", {
  { id = "eldritch", variant = "Default", colorscheme = "eldritch", background = "dark" },
  { id = "eldritch-dark", variant = "Dark", colorscheme = "eldritch-dark", background = "dark" },
  { id = "eldritch-minimal", variant = "Minimal", colorscheme = "eldritch-minimal", background = "dark" },
})

add("dracula", "Dracula", {
  { id = "dracula", variant = "Default", colorscheme = "dracula", background = "dark" },
  { id = "dracula-soft", variant = "Soft", colorscheme = "dracula-soft", background = "dark" },
})

-- Zenbones: mỗi flavor là một colorscheme; flavor có cả hai nền thì tách
-- Dark/Light (theo palette của plugin). Bỏ randombones (ngẫu nhiên).
local zenbones = {}
for _, f in ipairs({
  { "zenbones", "Zenbones", { "dark", "light" } },
  { "zenwritten", "Zenwritten", { "dark", "light" } },
  { "neobones", "Neobones", { "dark", "light" } },
  { "vimbones", "Vimbones", { "light" } },
  { "rosebones", "Rosebones", { "dark", "light" } },
  { "forestbones", "Forestbones", { "dark", "light" } },
  { "nordbones", "Nordbones", { "dark" } },
  { "tokyobones", "Tokyobones", { "dark", "light" } },
  { "seoulbones", "Seoulbones", { "dark", "light" } },
  { "duckbones", "Duckbones", { "dark" } },
  { "zenburned", "Zenburned", { "dark" } },
  { "kanagawabones", "Kanagawabones", { "dark" } },
}) do
  for _, bg in ipairs(f[3]) do
    table.insert(zenbones, {
      id = #f[3] > 1 and ("%s-%s"):format(f[1], bg) or f[1],
      variant = #f[3] > 1 and ("%s %s"):format(f[2], bg == "dark" and "Dark" or "Light") or f[2],
      colorscheme = f[1],
      background = bg,
    })
  end
end
add("zenbones", "Zenbones", zenbones)

---@type table<string, ColorschemeVariant>
local by_id = {}
for _, v in ipairs(M.variants) do
  assert(not by_id[v.id], "Trùng id colorscheme: " .. v.id)
  by_id[v.id] = v
end

---@param id string?
---@return ColorschemeVariant?
function M.get(id)
  return id and by_id[id] or nil
end

---@param v ColorschemeVariant
function M.label(v)
  return ("%s — %s"):format(v.name, v.variant)
end

-- Persistence -------------------------------------------------------------

---@return string? id đã lưu (không kiểm tra hợp lệ)
function M.read_saved()
  local ok, lines = pcall(vim.fn.readfile, M.state_file)
  if not ok or #lines == 0 then
    return nil
  end
  local decoded_ok, data = pcall(vim.json.decode, table.concat(lines, "\n"))
  if decoded_ok and type(data) == "table" and type(data.id) == "string" then
    return data.id
  end
  return nil
end

-- Ghi vào file tạm rồi rename để không làm hỏng file khi bị gián đoạn.
---@param v ColorschemeVariant
---@return boolean ok, string? err
local function save(v)
  local data = vim.json.encode({
    version = 1,
    id = v.id,
    colorscheme = v.colorscheme,
    background = v.background,
  })
  local dir = vim.fs.dirname(M.state_file)
  vim.fn.mkdir(dir, "p")
  local tmp = M.state_file .. ".tmp"
  local ok, err = pcall(vim.fn.writefile, { data }, tmp)
  if not ok or err ~= 0 then
    return false, "không ghi được file tạm"
  end
  local renamed, rename_err = vim.uv.fs_rename(tmp, M.state_file)
  if not renamed then
    pcall(vim.uv.fs_unlink, tmp)
    return false, rename_err
  end
  return true
end

-- Variant sẽ dùng khi khởi động: đã lưu nếu hợp lệ, không thì mặc định.
---@return ColorschemeVariant
function M.startup_variant()
  return M.get(M.read_saved()) or by_id[M.default_id]
end

-- Apply -------------------------------------------------------------------

---@type string? id đang dùng
M.current = nil

local setup_done = {}

---@param v ColorschemeVariant
---@return boolean ok, string? err
local function load(v)
  local plugin = M.plugins[v.plugin]
  local ok, err = pcall(require("lazy").load, { plugins = { plugin.name } })
  if not ok then
    return false, err
  end
  if plugin.setup and not setup_done[v.plugin] then
    ok, err = pcall(plugin.setup)
    if not ok then
      return false, err
    end
    setup_done[v.plugin] = true
  end
  return true
end

---@param v ColorschemeVariant
---@return boolean ok, string? err
function M.apply(v)
  local ok, err = load(v)
  if not ok then
    return false, err
  end
  if v.pre then
    v.pre()
  end
  -- Bỏ colors_name trước khi đổi 'background', nếu không Neovim sẽ nạp lại
  -- colorscheme cũ.
  vim.g.colors_name = nil
  vim.o.background = v.background
  -- Xóa highlight của colorscheme trước: một số colorscheme chỉ tự clear khi
  -- g:colors_name tồn tại, nên tránh sót nhóm highlight của variant cũ.
  vim.cmd.highlight("clear")
  ok, err = pcall(vim.cmd.colorscheme, v.colorscheme)
  if not ok then
    return false, err
  end
  M.current = v.id
  return true
end

-- Khởi động: apply variant đã lưu; lỗi thì về mặc định, rồi tới native.
function M.restore()
  local v = M.startup_variant()
  local ok, err = M.apply(v)
  if ok then
    return
  end
  local fallback = by_id[M.default_id]
  if v ~= fallback and M.apply(fallback) then
    vim.notify(
      ("Không áp dụng được colorscheme `%s`, dùng mặc định: %s"):format(v.id, err),
      vim.log.levels.WARN
    )
    return
  end
  pcall(vim.cmd.colorscheme, "default")
  vim.notify(("Không áp dụng được colorscheme: %s"):format(err), vim.log.levels.WARN)
end

-- Picker ------------------------------------------------------------------

function M.pick()
  local fzf = require("fzf-lua")
  local original = M.get(M.current) or M.startup_variant()

  local sorted = vim.deepcopy(M.variants)
  table.sort(sorted, function(a, b)
    return M.label(a):lower() < M.label(b):lower()
  end)

  local items, by_label, current_pos = {}, {}, 1
  for i, v in ipairs(sorted) do
    local label = M.label(v)
    by_label[label] = v
    if v.id == original.id then
      current_pos = i
      -- Đánh dấu variant đang dùng (fzf hiển thị màu ANSI, trả về text gốc).
      label = "\27[32m" .. label .. "  ●\27[0m"
    end
    items[i] = label
  end

  local function variant_of(line)
    if not line then
      return nil
    end
    line = line:gsub("\27%[[%d;]*m", ""):gsub("%s+●$", "")
    return by_label[line]
  end

  local previewing = original.id
  local confirmed = false
  -- Lần preview đầu chạy cho mục đầu danh sách, trước khi pos() focus vào
  -- variant hiện tại: bỏ qua để không nháy sang colorscheme khác.
  local first_preview = true

  fzf.fzf_exec(items, {
    prompt = "Colorscheme> ",
    winopts = {
      title = " Colorscheme ",
      height = 0.45,
      width = 0.4,
      row = 0.15,
      border = "rounded",
      backdrop = false, -- không làm tối editor để thấy live preview
      preview = { hidden = true },
      on_close = function()
        -- Đóng mà không xác nhận: khôi phục variant ban đầu.
        if not confirmed and previewing ~= original.id then
          M.apply(original)
        end
      end,
    },
    fzf_opts = {
      -- Preview ẩn (cỡ 0) nhưng vẫn chạy để live preview khi di chuyển.
      ["--preview-window"] = "nohidden:right:0",
      ["--no-multi"] = true,
    },
    -- Focus vào variant đang dùng khi danh sách load xong (gộp với các phím
    -- chung của fzf-lua, gồm Ctrl-j/Ctrl-k).
    keymap = { fzf = { load = ("pos(%d)"):format(current_pos) } },
    -- Live preview: chạy trong Neovim mỗi khi selection đổi.
    preview = function(selected)
      local v = variant_of(selected and selected[1])
      if first_preview then
        first_preview = false
        if current_pos ~= 1 then
          return ""
        end
      end
      if v and v.id ~= previewing then
        if M.apply(v) then
          previewing = v.id
        end
      end
      return ""
    end,
    actions = {
      ["default"] = function(selected)
        local v = variant_of(selected and selected[1])
        if not v then
          return
        end
        confirmed = true
        local ok, err = M.apply(v)
        if not ok then
          M.apply(original)
          vim.notify(("Không áp dụng được `%s`: %s"):format(M.label(v), err), vim.log.levels.ERROR)
          return
        end
        local saved, save_err = save(v)
        if saved then
          vim.notify(("Colorscheme: %s"):format(M.label(v)), vim.log.levels.INFO)
        else
          vim.notify(
            ("Đã áp dụng %s nhưng không lưu được: %s"):format(M.label(v), save_err),
            vim.log.levels.WARN
          )
        end
      end,
    },
  })
end

return M
