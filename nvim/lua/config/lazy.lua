-- Plugin manager: bootstrap and set up lazy.nvim.
-- Loaded from init.lua after the core config. Plugins, cache and state live in
-- stdpath("data") / stdpath("state"); only lazy-lock.json is kept in the repo.

local lazypath = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "lazy.nvim")

local function error_msg(lines)
  vim.api.nvim_echo({ { table.concat(lines, "\n"), "ErrorMsg" } }, true, { err = true })
end

-- Bootstrap: clone the stable branch on first run. On failure, report it and
-- skip plugins so the core config still works.
if not vim.uv.fs_stat(lazypath) then
  if vim.fn.executable("git") ~= 1 then
    error_msg({ "lazy.nvim: không tìm thấy git, bỏ qua cài đặt plugin." })
    return
  end
  local result = vim
    .system({
      "git",
      "clone",
      "--filter=blob:none",
      "--branch=stable",
      "https://github.com/folke/lazy.nvim.git",
      lazypath,
    }, { text = true })
    :wait()
  if result.code ~= 0 then
    vim.fn.delete(lazypath, "rf") -- drop a partial clone so the next start retries
    error_msg({ "lazy.nvim: cài đặt thất bại.", vim.trim(result.stderr or "") })
    return
  end
end
vim.opt.rtp:prepend(lazypath)

-- Leaders must be set before lazy.setup() so plugin keys use them.
-- mapleader is set in core/keymaps.lua; keep the native localleader ("\").
vim.g.maplocalleader = vim.g.maplocalleader or "\\"

-- Plugin groups under lua/plugins/<group>/. A group without spec files is
-- skipped: lazy.nvim errors on an import that matches no module.
local groups = { "ui", "navigation", "coding", "editor", "tools", "extras" }

local spec = {
  -- Let lazy.nvim manage itself so its version is pinned in lazy-lock.json.
  { "folke/lazy.nvim", branch = "stable" },
}
for _, group in ipairs(groups) do
  if #vim.api.nvim_get_runtime_file(("lua/plugins/%s/*.lua"):format(group), false) > 0 then
    table.insert(spec, { import = "plugins." .. group })
  end
end

require("lazy").setup({
  spec = spec,
  install = { missing = true }, -- install missing plugins on startup
  checker = { enabled = false }, -- update manually via :Lazy
  ui = { border = "rounded" },
  -- performance: keep lazy.nvim defaults (cache, rtp reset); built-in plugins stay enabled.
})
