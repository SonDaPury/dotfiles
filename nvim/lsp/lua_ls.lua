-- lua_ls: chỉ bổ sung cấu hình Neovim cho workspace là Neovim config/plugin.
-- Lua project thông thường dùng nguyên cấu hình mặc định; project có
-- .luarc.json/.luarc.jsonc được tôn trọng hoàn toàn.

local function exists(path, type)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and (type == nil or stat.type == type)
end

-- Workspace chứa (hoặc nằm trong) thư mục config Neovim, hoặc có cấu trúc plugin
-- Neovim (lua/ cùng plugin/ hay init.lua).
local function is_nvim_workspace(root)
  root = vim.uv.fs_realpath(root) or root
  local config = vim.uv.fs_realpath(vim.fn.stdpath("config"))
  if config and (vim.fs.relpath(root, config) or vim.fs.relpath(config, root)) then
    return true
  end
  local function join(name)
    return vim.fs.joinpath(root, name)
  end
  return exists(join("lua"), "directory") and (exists(join("plugin"), "directory") or exists(join("init.lua"), "file"))
end

---@type vim.lsp.Config
return {
  on_init = function(client)
    local folder = client.workspace_folders and client.workspace_folders[1]
    if not folder then
      return -- single-file: giữ mặc định
    end
    local root = folder.name
    if exists(vim.fs.joinpath(root, ".luarc.json")) or exists(vim.fs.joinpath(root, ".luarc.jsonc")) then
      return
    end
    if not is_nvim_workspace(root) then
      return
    end

    -- Sửa tại chỗ: client gửi đúng bảng settings này lên server sau on_init.
    local settings = client.config.settings
    local lua = settings.Lua or {}
    local workspace = lua.workspace or {}
    -- Chỉ runtime của Neovim (đã gồm type cho vim.*, vim.uv); library có sẵn
    -- trong cấu hình (vd. after/lsp/lua_ls.lua) được giữ và nối thêm.
    local library = vim.list_extend({ vim.env.VIMRUNTIME }, workspace.library or {})

    settings.Lua = vim.tbl_deep_extend("force", lua, {
      runtime = {
        version = "LuaJIT",
        path = { "lua/?.lua", "lua/?/init.lua" },
      },
      workspace = {
        checkThirdParty = false,
        library = library,
      },
    })
  end,
}
