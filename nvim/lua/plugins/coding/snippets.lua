-- Snippets: mở rộng cấu hình Blink trong completion.lua (lazy.nvim gộp opts),
-- không setup Blink lần hai. Engine là vim.snippet (preset "default").
--
-- Hai provider cùng dùng source snippets có sẵn của Blink:
--   snippets        : Friendly Snippets.
--   custom_snippets : snippets/ trong thư mục config (VS Code JSON + package.json).
-- Tách đôi để snippet tự viết thắng snippet mặc định khi trùng prefix: provider
-- Friendly bỏ những item có prefix đã được định nghĩa trong snippets/.

local custom_dir = vim.fs.joinpath(vim.fn.stdpath("config"), "snippets")

-- Filetype ảo cho Lua trong workspace Neovim: thấy thêm snippets Neovim
-- (snippets/nvim.json). Lua thông thường chỉ thấy snippets Lua chung.
local NVIM_LUA = "nvim-lua"

-- Ngôn ngữ dùng chung snippets của ngôn ngữ khác (cơ chế extended_filetypes).
local extended_filetypes = {
  [NVIM_LUA] = { "lua" },
  jsonc = { "json" },
}

-- Collection framework chưa được chọn (Friendly gộp sẵn vào JSX/TSX).
local excluded_collections = { "react%-native", "/next" }

local function keep_collection(_, file)
  for _, pattern in ipairs(excluded_collections) do
    if file:find(pattern) then
      return false
    end
  end
  return true
end

local function exists(path, type)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and (type == nil or stat.type == type)
end

-- Workspace Neovim: file nằm trong thư mục config, hoặc trong project có cấu
-- trúc plugin (lua/ cùng plugin/ hay init.lua). Kết quả lưu theo buffer.
local function is_nvim_workspace(buf)
  if vim.b[buf].nvim_workspace ~= nil then
    return vim.b[buf].nvim_workspace
  end
  local result = false
  local name = vim.api.nvim_buf_get_name(buf)
  if name ~= "" then
    local path = vim.uv.fs_realpath(name) or name
    local config = vim.uv.fs_realpath(vim.fn.stdpath("config"))
    if config and vim.fs.relpath(config, path) then
      result = true
    else
      local root = vim.fs.root(path, "lua")
      result = root ~= nil
        and (exists(vim.fs.joinpath(root, "plugin"), "directory") or exists(vim.fs.joinpath(root, "init.lua"), "file"))
    end
  end
  vim.b[buf].nvim_workspace = result
  return result
end

local function custom_filetype()
  local ft = vim.bo.filetype
  if ft == "lua" and is_nvim_workspace(vim.api.nvim_get_current_buf()) then
    return NVIM_LUA
  end
  return ft
end

-- Tập prefix của snippets tự viết theo filetype, đọc bằng registry của Blink.
local custom_prefixes = {}

local function prefixes_for(ft)
  if custom_prefixes[ft] then
    return custom_prefixes[ft]
  end
  local registry = require("blink.cmp.sources.snippets.default.registry").new({
    friendly_snippets = false,
    search_paths = { custom_dir },
    extended_filetypes = extended_filetypes,
  })
  local set = {}
  local snippets = vim.list_extend(registry:get_global_snippets(), registry:get_extended_snippets(ft))
  vim.list_extend(snippets, registry:get_snippets_for_ft(ft))
  for _, snippet in ipairs(snippets) do
    set[snippet.prefix] = true
  end
  custom_prefixes[ft] = set
  return set
end

-- Bỏ snippet Friendly trùng prefix với snippet tự viết, và bỏ item trùng hệt
-- nhau (cùng prefix, cùng nội dung) đến từ nhiều collection.
local function filter_friendly(ctx, items)
  local overridden = prefixes_for(custom_filetype())
  local seen = {}
  return vim.tbl_filter(function(item)
    if overridden[item.label] then
      return false
    end
    local key = item.label .. "\0" .. (item.insertText or "")
    if seen[key] then
      return false
    end
    seen[key] = true
    return true
  end, items)
end

local function reload()
  custom_prefixes = {}
  require("blink.cmp").reload("snippets")
  require("blink.cmp").reload("custom_snippets")
  vim.notify("Đã nạp lại snippets", vim.log.levels.INFO)
end

return {
  {
    "rafamadriz/friendly-snippets",
    lazy = true, -- chỉ cần có trên runtimepath khi Blink load, không có setup()
  },
  {
    "saghen/blink.cmp",
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
      snippets = { preset = "default" },
      sources = {
        default = { "custom_snippets" },
        providers = {
          snippets = {
            transform_items = filter_friendly,
            opts = {
              friendly_snippets = true,
              search_paths = {},
              extended_filetypes = extended_filetypes,
              filter_snippets = keep_collection,
            },
          },
          custom_snippets = {
            name = "Snippets",
            module = "blink.cmp.sources.snippets",
            score_offset = -1, -- ngang provider snippets (Blink cộng thêm -3 cho mọi snippet)
            opts = {
              friendly_snippets = false,
              search_paths = { custom_dir },
              extended_filetypes = extended_filetypes,
              get_filetype = custom_filetype,
            },
          },
        },
      },
    },
    init = function()
      vim.api.nvim_create_user_command("SnippetsReload", reload, { desc = "Nạp lại snippets" })
    end,
  },
}
