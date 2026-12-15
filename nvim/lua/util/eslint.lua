-- ESLint Fix All qua ESLint Language Server (thuộc Linting module).
-- Dùng chung bởi <leader>cE (plugins/coding/linting.lua) và save pipeline
-- (plugins/coding/formatting.lua). Không gọi ESLint CLI, không dùng eslint_d.
--
-- Trạng thái Fix on Save theo session: vim.g.eslint_fix_on_save = false tắt
-- toàn cục, vim.b.eslint_fix_on_save = false tắt riêng buffer.

local M = {}

M.timeout_ms = 1000

local FIX_KIND = "source.fixAll.eslint"
local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")

---@param buf integer
---@return vim.lsp.Client?
function M.client(buf)
  return vim.lsp.get_clients({ bufnr = buf, name = "eslint" })[1]
end

-- Chỉ gửi codeAction `source.fixAll.eslint` tới client ESLint (không phải
-- `source.fixAll` chung) rồi áp dụng edit đồng bộ, trong giới hạn timeout.
---@param buf integer
---@param timeout_ms? integer
---@return boolean ok, string? err
function M.fix(buf, timeout_ms)
  local client = M.client(buf)
  if not client then
    return false, "Không có ESLint Language Server cho buffer này"
  end
  timeout_ms = timeout_ms or M.timeout_ms
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local last = vim.api.nvim_buf_line_count(buf)
  local params = {
    textDocument = vim.lsp.util.make_text_document_params(buf),
    range = { start = { line = 0, character = 0 }, ["end"] = { line = last, character = 0 } },
    context = { only = { FIX_KIND }, diagnostics = {}, triggerKind = 1 },
  }

  local response, err = client:request_sync("textDocument/codeAction", params, timeout_ms, buf)
  if not response then
    return false, ("ESLint fix: %s"):format(err == "timeout" and "quá thời gian chờ" or tostring(err))
  end
  if response.err then
    return false, ("ESLint fix: %s"):format(response.err.message)
  end
  -- Buffer đổi trong lúc chờ: bỏ kết quả cũ, không ghi đè nội dung mới.
  if vim.api.nvim_buf_get_changedtick(buf) ~= tick then
    return false, "ESLint fix: buffer đã thay đổi, bỏ qua kết quả"
  end

  for _, action in ipairs(response.result or {}) do
    if action.kind and vim.startswith(action.kind, FIX_KIND) then
      if not action.edit and not action.command then
        local resolved = client:request_sync("codeAction/resolve", action, timeout_ms, buf)
        action = resolved and resolved.result or action
      end
      if action.edit then
        vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
      end
      if action.command then
        local command = type(action.command) == "table" and action.command or action
        client:request_sync("workspace/executeCommand", command, timeout_ms, buf)
      end
      return true
    end
  end
  return true -- không có gì để sửa
end

-- Fix on Save có được phép cho buffer không (trạng thái + điều kiện an toàn).
---@param buf integer
---@return boolean
function M.should_fix_on_save(buf)
  if vim.g.eslint_fix_on_save == false or vim.b[buf].eslint_fix_on_save == false then
    return false
  end
  local bo = vim.bo[buf]
  if bo.buftype ~= "" or not bo.modifiable or bo.readonly or bo.binary then
    return false
  end
  local exclusions = require("config.exclusions")
  if vim.list_contains(exclusions.filetypes, bo.filetype) then
    return false
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or exclusions.is_excluded_path(name) then
    return false
  end
  if vim.b[buf].large_file then
    return false
  end
  -- Edit của ESLint có thể làm lệch cursor phụ / placeholder snippet.
  if #vim.api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, { limit = 1 }) > 0 then
    return false
  end
  if buf == vim.api.nvim_get_current_buf() and vim.snippet.active() then
    return false
  end
  return M.client(buf) ~= nil
end

-- Lỗi Fix on Save: chỉ báo một lần cho mỗi nội dung lỗi trong mỗi buffer.
local reported = {}

-- Bước ESLint của save pipeline. Không bao giờ chặn việc lưu file.
---@param buf integer
function M.fix_on_save(buf)
  if not M.should_fix_on_save(buf) then
    return
  end
  local ok, err = M.fix(buf)
  if ok then
    reported[buf] = nil
  elseif err and reported[buf] ~= err then
    reported[buf] = err
    vim.notify(err, vim.log.levels.WARN)
  end
end

return M
