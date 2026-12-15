-- vtsls: TypeScript/JavaScript (JSX, TSX, React, Node). Root, monorepo,
-- tsconfig/jsconfig và import aliases do server tự xử lý theo project.

local lang = {
  updateImportsOnFileMove = { enabled = "always" },
  suggest = { completeFunctionCalls = true },
  preferences = { importModuleSpecifier = "shortest" },
  -- Hiện khi bật bằng <leader>uh (core/lsp.lua), mặc định tắt.
  inlayHints = {
    parameterNames = { enabled = "literals" },
    parameterTypes = { enabled = true },
    variableTypes = { enabled = false },
    propertyDeclarationTypes = { enabled = true },
    functionLikeReturnTypes = { enabled = true },
    enumMemberValues = { enabled = true },
  },
}

---@type vim.lsp.Config
return {
  settings = {
    vtsls = {
      autoUseWorkspaceTsdk = true, -- ưu tiên TypeScript của project
      enableMoveToFileCodeAction = true,
      experimental = { completion = { enableServerSideFuzzyMatch = true } },
    },
    typescript = lang,
    javascript = lang,
  },
  on_attach = function(_, buf)
    vim.keymap.set("n", "<leader>co", function()
      vim.lsp.buf.code_action({
        apply = true,
        context = { only = { "source.organizeImports" }, diagnostics = {} },
      })
    end, { buf = buf, desc = "Sắp xếp imports" })
  end,
}
