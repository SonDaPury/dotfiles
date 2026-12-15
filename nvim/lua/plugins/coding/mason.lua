-- Mason: cài đặt LSP servers và development tools vào stdpath("data")/mason.
-- Mason tự thêm thư mục bin của nó vào PATH của Neovim (không đụng PATH hệ thống).
-- Không tự cập nhật hay gỡ package; cài/cập nhật/gỡ thủ công trong :Mason.

return {
  {
    "mason-org/mason.nvim",
    cmd = { "Mason", "MasonInstall", "MasonUninstall", "MasonUpdate", "MasonLog" },
    keys = {
      { "<leader>cm", "<Cmd>Mason<CR>", desc = "Mở Mason" },
    },
    -- Development tools (formatter, linter, debug adapter) KHÔNG phải LSP server.
    -- Module Formatting/Linting/Debugging thêm tên package Mason vào đây:
    --   { "mason-org/mason.nvim", opts = { ensure_installed = { "stylua" } } }
    opts_extend = { "ensure_installed" },
    opts = {
      ensure_installed = {},
      ui = {
        border = "rounded",
        icons = {
          package_installed = "✓",
          package_pending = "➜",
          package_uninstalled = "✗",
        },
      },
    },
    config = function(_, opts)
      local tools = opts.ensure_installed or {}
      opts.ensure_installed = nil
      require("mason").setup(opts)
      if #tools == 0 then
        return
      end

      -- Cài tools còn thiếu; lỗi của một package không chặn package khác.
      local registry = require("mason-registry")
      registry.refresh(function()
        for _, name in ipairs(tools) do
          local ok, pkg = pcall(registry.get_package, name)
          if not ok then
            vim.notify(("Mason không có package `%s`"):format(name), vim.log.levels.WARN, { title = "Mason" })
          elseif not pkg:is_installed() and not pkg:is_installing() then
            pkg:install()
          end
        end
      end)
    end,
  },
  {
    -- Ánh xạ tên server LSP ↔ package Mason, cài server còn thiếu.
    "mason-org/mason-lspconfig.nvim",
    lazy = true, -- load cùng nvim-lspconfig
    dependencies = { "mason-org/mason.nvim" },
    opts = function()
      -- Chỉ cài server có enabled ~= false và mason ~= false trong Registry.
      -- Tên không có trong Mason được mason-lspconfig báo lỗi rõ ràng.
      local ensure_installed = {}
      for name, spec in pairs(require("config.servers")) do
        if spec.enabled ~= false and spec.mason ~= false then
          table.insert(ensure_installed, name)
        end
      end
      table.sort(ensure_installed)
      return {
        ensure_installed = ensure_installed,
        automatic_enable = false, -- việc kích hoạt thuộc về plugins/coding/lsp.lua
      }
    end,
  },
}
