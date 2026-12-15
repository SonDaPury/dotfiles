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
    -- Formatter/linter đọc từ config/formatters.lua và config/linters.lua; module
    -- khác (Debugging...) thêm tên package Mason vào đây:
    --   { "mason-org/mason.nvim", opts = { ensure_installed = { "codelldb" } } }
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
      -- Tools = ensure_installed của các module + formatter/linter trong
      -- config/formatters.lua và config/linters.lua (enabled ~= false, mason ~=
      -- false). Khử trùng theo tên package (vd. ruff, taplo dùng chung).
      local tools, seen = {}, {}
      local function add(name)
        if not seen[name] then
          seen[name] = true
          tools[#tools + 1] = name
        end
      end
      for _, name in ipairs(opts.ensure_installed or {}) do
        add(name)
      end
      for _, specs in ipairs({ require("config.formatters").formatters, require("config.linters").linters }) do
        local names = vim.tbl_keys(specs)
        table.sort(names)
        for _, name in ipairs(names) do
          local spec = specs[name]
          if spec.enabled ~= false and spec.mason ~= false then
            add(spec.mason_package or name)
          end
        end
      end
      opts.ensure_installed = nil
      require("mason").setup(opts)
      -- Như mason-lspconfig: không tự cài khi chạy headless (script, CI).
      if #tools == 0 or #vim.api.nvim_list_uis() == 0 then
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
            pkg:install({}, function(success, err)
              if not success then
                vim.schedule(function()
                  vim.notify(
                    ("Cài `%s` thất bại: %s"):format(name, tostring(err)),
                    vim.log.levels.ERROR,
                    { title = "Mason" }
                  )
                end)
              end
            end)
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
