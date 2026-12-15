-- LSP core: tính năng dùng chung khi client attach/detach theo buffer.
-- Không cài đặt, cấu hình hay enable language server nào ở đây: việc đó do
-- các module tích hợp (vim.lsp.config/vim.lsp.enable, nvim-lspconfig, mason...).
-- Diagnostics được cấu hình trong core/diagnostics.lua.
--
-- Mặc định native được giữ nguyên: semantic tokens, gr* (gra, grn, grr...),
-- <C-s> signature help, omnifunc, tagfunc, formatexpr.
-- Inlay hints và code lens mặc định tắt (native), bật theo buffer bằng keymap.

local M = {}

local float_opts = { border = "rounded" }

local function notify(msg)
  vim.notify(msg, vim.log.levels.INFO, { title = "LSP" })
end

-- Capabilities ---------------------------------------------------------------
-- Client tự dùng native capabilities (vim.lsp.protocol.make_client_capabilities()).
-- Completion plugin gọi hàm này để mở rộng trước khi server khởi động; giá trị
-- được deep-merge vào cấu hình "*", cấu hình riêng của từng server vẫn được ưu tiên.

---@param capabilities lsp.ClientCapabilities
function M.extend_capabilities(capabilities)
  vim.lsp.config("*", { capabilities = capabilities })
end

-- Toggles ------------------------------------------------------------------------

local function toggle_inlay_hints()
  local enabled = not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  vim.lsp.inlay_hint.enable(enabled, { bufnr = 0 })
  notify(enabled and "Đã bật inlay hints" or "Đã tắt inlay hints")
end

local function toggle_codelens()
  local enabled = not vim.lsp.codelens.is_enabled({ bufnr = 0 })
  vim.lsp.codelens.enable(enabled, { bufnr = 0 })
  notify(enabled and "Đã bật code lens" or "Đã tắt code lens")
end

-- Keymaps ------------------------------------------------------------------------
-- Chỉ đăng ký khi có client trong buffer hỗ trợ `method`. Plugin (picker,
-- formatter...) có thể thay `rhs` trong bảng này trước khi client attach.

---@class core.lsp.Key
---@field [1] string|string[] mode
---@field [2] string lhs
---@field [3] function rhs
---@field method string LSP method cần được hỗ trợ
---@field desc string
---@field nowait? boolean

---@type core.lsp.Key[]
M.keys = {
  { "n", "gd", vim.lsp.buf.definition, method = "textDocument/definition", desc = "Đi đến định nghĩa" },
  { "n", "gD", vim.lsp.buf.declaration, method = "textDocument/declaration", desc = "Đi đến khai báo" },
  -- nowait: không chờ các keymap native gra/gri/grn/grr/grt/grx.
  { "n", "gr", vim.lsp.buf.references, method = "textDocument/references", desc = "Liệt kê tham chiếu", nowait = true },
  { "n", "gi", vim.lsp.buf.implementation, method = "textDocument/implementation", desc = "Đi đến implementation" },
  { "n", "gy", vim.lsp.buf.type_definition, method = "textDocument/typeDefinition", desc = "Đi đến định nghĩa kiểu" },
  -- K được khai báo lại vì K native bị bỏ qua khi ftplugin đổi 'keywordprg' (vd. python).
  {
    "n",
    "K",
    function()
      vim.lsp.buf.hover(float_opts)
    end,
    method = "textDocument/hover",
    desc = "Xem tài liệu (hover)",
  },
  {
    "n",
    "gK",
    function()
      vim.lsp.buf.signature_help(float_opts)
    end,
    method = "textDocument/signatureHelp",
    desc = "Xem chữ ký hàm",
  },
  {
    "i",
    "<C-k>",
    function()
      vim.lsp.buf.signature_help(float_opts)
    end,
    method = "textDocument/signatureHelp",
    desc = "Xem chữ ký hàm",
  },
  { "n", "<leader>cr", vim.lsp.buf.rename, method = "textDocument/rename", desc = "Đổi tên symbol" },
  { { "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, method = "textDocument/codeAction", desc = "Code action" },
  {
    "n",
    "<leader>cc",
    function()
      vim.lsp.codelens.run()
    end,
    method = "textDocument/codeLens",
    desc = "Chạy code lens",
  },
  { "n", "<leader>uh", toggle_inlay_hints, method = "textDocument/inlayHint", desc = "Bật/tắt inlay hints" },
  { "n", "<leader>uc", toggle_codelens, method = "textDocument/codeLens", desc = "Bật/tắt code lens" },
}

-- Còn client nào (ngoài `exclude_id`) trong buffer hỗ trợ `method` không.
local function supported(buf, method, exclude_id)
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf, method = method })) do
    if client.id ~= exclude_id then
      return true
    end
  end
  return false
end

local function each_mode(key, fn)
  local modes = type(key[1]) == "table" and key[1] or { key[1] }
  for _, mode in ipairs(modes) do
    fn(mode)
  end
end

local function set_keys(buf)
  for _, key in ipairs(M.keys) do
    if supported(buf, key.method) then
      vim.keymap.set(key[1], key[2], key[3], { buf = buf, desc = key.desc, nowait = key.nowait })
    end
  end
end

local function del_keys(buf, exclude_id)
  for _, key in ipairs(M.keys) do
    if not supported(buf, key.method, exclude_id) then
      each_mode(key, function(mode)
        -- Chỉ xóa keymap do module này tạo (plugin có thể đã thay thế).
        local m = vim.fn.maparg(key[2], mode, false, true)
        if m.buffer == 1 and m.desc == key.desc then
          vim.keymap.del(mode, key[2], { buf = buf })
        end
      end)
    end
  end
end

-- Document highlight ---------------------------------------------------------
-- Một augroup chung, autocmd gắn theo buffer; xóa theo buffer khi detach.

local highlight_group = vim.api.nvim_create_augroup("core_lsp_document_highlight", { clear = true })

-- Như vim.lsp.buf.document_highlight nhưng không hiện lỗi: đây là request tự
-- động lúc CursorHold, lỗi tạm thời của server (vd. tsserver cũ báo "Could not
-- find source file") chỉ ghi vào LSP log. Bỏ kết quả nếu con trỏ đã đi chỗ khác.
local function document_highlight()
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(win)
  local method = "textDocument/documentHighlight"
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf, method = method })) do
    local params = vim.lsp.util.make_position_params(win, client.offset_encoding)
    client:request(method, params, function(err, result)
      if err then
        vim.lsp.log.debug("documentHighlight", client.name, err.message)
        return
      end
      if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_win_is_valid(win) then
        return
      end
      local now = vim.api.nvim_win_get_cursor(win)
      if vim.api.nvim_win_get_buf(win) ~= buf or now[1] ~= cursor[1] or now[2] ~= cursor[2] then
        return
      end
      vim.lsp.util.buf_highlight_references(buf, result or {}, client.offset_encoding)
    end, buf)
  end
end

local function enable_document_highlight(buf)
  if #vim.api.nvim_get_autocmds({ group = highlight_group, buf = buf }) > 0 then
    return
  end
  vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
    group = highlight_group,
    buf = buf,
    desc = "Highlight tham chiếu của symbol dưới con trỏ",
    callback = document_highlight,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
    group = highlight_group,
    buf = buf,
    desc = "Xóa highlight tham chiếu khi di chuyển con trỏ",
    callback = vim.lsp.buf.clear_references,
  })
end

local function disable_document_highlight(buf)
  vim.api.nvim_clear_autocmds({ group = highlight_group, buf = buf })
  vim.api.nvim_buf_call(buf, vim.lsp.buf.clear_references)
end

-- Lifecycle ------------------------------------------------------------------------

local function setup_buffer(buf)
  set_keys(buf)
  if supported(buf, "textDocument/documentHighlight") then
    enable_document_highlight(buf)
  end
end

local group = vim.api.nvim_create_augroup("core_lsp", { clear = true })

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  desc = "Thiết lập tính năng LSP cho buffer",
  callback = function(args)
    setup_buffer(args.buf)
  end,
})

vim.api.nvim_create_autocmd("LspDetach", {
  group = group,
  desc = "Dọn dẹp tính năng LSP không còn client hỗ trợ",
  callback = function(args)
    local buf, client_id = args.buf, args.data.client_id
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    -- LspDetach chạy trước khi client rời buffer: loại client đó khi kiểm tra.
    del_keys(buf, client_id)
    if not supported(buf, "textDocument/documentHighlight", client_id) then
      disable_document_highlight(buf)
    end
  end,
})

-- Reload config: thiết lập lại cho các buffer đang có client.
for _, client in ipairs(vim.lsp.get_clients()) do
  for buf in pairs(client.attached_buffers) do
    setup_buffer(buf)
  end
end

return M
