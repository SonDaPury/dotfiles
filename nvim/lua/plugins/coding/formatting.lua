-- Formatting: conform.nvim là engine duy nhất. Formatter khai báo trong
-- config/formatters.lua; Mason cài đặt (plugins/coding/mason.lua). Không có
-- formatter khả dụng thì Conform gọi LSP formatting native (lsp_format = "fallback").
--
-- Save pipeline (một BufWritePre duy nhất, module này điều phối):
--   1. ESLint Fix All (util/eslint.lua, thuộc Linting) nếu được bật
--   2. Format đồng bộ qua Conform nếu Format on Save được bật
--   3. Neovim ghi file; external linting chạy ở BufWritePost (linting.lua)
-- Mỗi bước có timeout riêng; lỗi của một bước không chặn bước sau hay việc lưu.

-- Format on Save: trạng thái theo session. vim.g.format_on_save = false tắt toàn
-- cục; vim.b.format_on_save = false tắt riêng buffer. Toàn cục ưu tiên cao nhất.
local TIMEOUT_MS = 1000

-- LSP không dùng để format (linter, Emmet...).
local lsp_no_format = {
  eslint = true,
  emmet_language_server = true,
  tailwindcss = true,
}

local function lsp_filter(client)
  return not lsp_no_format[client.name]
end

local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")

local function multicursor_active(buf)
  return #vim.api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, { limit = 1 }) > 0
end

local function snippet_active(buf)
  return buf == vim.api.nvim_get_current_buf() and vim.snippet.active()
end

-- Buffer sửa được, không phải buffer tiện ích.
local function formattable(buf)
  local bo = vim.bo[buf]
  return bo.buftype == ""
    and bo.modifiable
    and not bo.readonly
    and not bo.binary
    and not vim.list_contains(require("config.exclusions").filetypes, bo.filetype)
end

-- Điều kiện Format on Save; trả nil để bỏ qua (file vẫn được lưu bình thường).
local function format_on_save(buf)
  buf = buf == 0 and vim.api.nvim_get_current_buf() or buf
  if vim.g.format_on_save == false or vim.b[buf].format_on_save == false then
    return
  end
  if not formattable(buf) then
    return
  end
  -- File sinh tự động / phụ thuộc: không tự format (vẫn format tay được).
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or require("config.exclusions").is_excluded_path(name) then
    return
  end
  -- File lớn: cờ do treesitter.lua đặt (> 1 MiB hoặc > 20.000 dòng).
  if vim.b[buf].large_file then
    return
  end
  -- Format khi đang multi-cursor hoặc trong snippet session có thể làm lệch
  -- cursor phụ / placeholder: bỏ qua, chỉ lưu.
  if multicursor_active(buf) or snippet_active(buf) then
    return
  end
  return { timeout_ms = TIMEOUT_MS, lsp_format = "fallback", filter = lsp_filter }
end

-- Format tay (bất đồng bộ). Trong Visual mode Conform tự lấy vùng chọn.
local function format()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.bo[buf].modifiable or vim.bo[buf].readonly then
    vim.notify("Buffer không sửa được, bỏ qua format", vim.log.levels.WARN)
    return
  end
  if multicursor_active(buf) then
    vim.notify("Đang multi-cursor, bỏ qua format", vim.log.levels.WARN)
    return
  end
  local visual = vim.fn.mode():find("[vV\22]") ~= nil
  require("conform").format({ async = true, lsp_format = "fallback", filter = lsp_filter }, function(err)
    if err and err:find("No formatters available") then
      vim.notify(
        ("Không có formatter hoặc LSP hỗ trợ format%s cho `%s`"):format(
          visual and " vùng chọn" or "",
          vim.bo[buf].filetype
        ),
        vim.log.levels.WARN
      )
    end
  end)
end

local function notify_state(scope, enabled)
  vim.notify(("Format on save (%s): %s"):format(scope, enabled and "bật" or "tắt"), vim.log.levels.INFO)
end

local function toggle_global()
  local enabled = vim.g.format_on_save == false
  vim.g.format_on_save = enabled
  notify_state("toàn cục", enabled)
end

local function toggle_buffer()
  local enabled = vim.b.format_on_save == false
  vim.b.format_on_save = enabled
  if enabled and vim.g.format_on_save == false then
    vim.notify("Format on save (buffer): bật — nhưng đang tắt toàn cục", vim.log.levels.WARN)
    return
  end
  notify_state("buffer", enabled)
end

-- formatters_by_ft từ Registry: ứng viên theo priority, chỉ chạy ứng viên khả
-- dụng đầu tiên (stop_after_first); filetype trong M.sequential chạy nối tiếp.
local function formatters_by_ft()
  local registry = require("config.formatters")
  local candidates = {}
  for name, spec in pairs(registry.formatters) do
    if spec.enabled ~= false then
      for _, ft in ipairs(spec.filetypes or {}) do
        candidates[ft] = candidates[ft] or {}
        table.insert(candidates[ft], { name = name, priority = spec.priority or 50 })
      end
    end
  end
  local by_ft = {}
  for ft, list in pairs(candidates) do
    table.sort(list, function(a, b)
      if a.priority ~= b.priority then
        return a.priority < b.priority
      end
      return a.name < b.name
    end)
    by_ft[ft] = vim.tbl_map(function(item)
      return item.name
    end, list)
    by_ft[ft].stop_after_first = true
  end
  for ft, names in pairs(registry.sequential or {}) do
    by_ft[ft] = vim.deepcopy(names)
  end
  return by_ft
end

-- Save pipeline: ESLint fix rồi format, đồng bộ, trước khi ghi file.
local function save_pipeline(args)
  local buf = args.buf
  local ok, err = pcall(require("util.eslint").fix_on_save, buf)
  if not ok then
    vim.notify(("ESLint fix on save lỗi: %s"):format(err), vim.log.levels.WARN)
  end
  local opts = format_on_save(buf)
  if opts then
    -- Conform tự báo lỗi formatter/timeout; pcall để lỗi bất ngờ không chặn việc lưu.
    ok, err = pcall(require("conform").format, vim.tbl_extend("force", opts, { bufnr = buf, async = false }))
    if not ok then
      vim.notify(("Format on save lỗi: %s"):format(err), vim.log.levels.WARN)
    end
  end
end

local function formatter_options()
  local formatters = {}
  for name, spec in pairs(require("config.formatters").formatters) do
    if spec.enabled ~= false and spec.options then
      formatters[name] = spec.options
    end
  end
  return formatters
end

return {
  "stevearc/conform.nvim",
  -- Load khi pipeline require("conform") ở lần lưu đầu, hoặc qua keys/cmd.
  cmd = "ConformInfo",
  keys = {
    { "<leader>cf", format, mode = { "n", "x" }, desc = "Format buffer / vùng chọn" },
    { "<leader>uf", toggle_global, desc = "Bật/tắt format on save (toàn cục)" },
    { "<leader>uF", toggle_buffer, desc = "Bật/tắt format on save (buffer)" },
  },
  init = function()
    -- Một BufWritePre duy nhất cho cả ESLint fix và format. Đăng ký ở init (lúc
    -- khởi động) nên lần lưu đầu đã chạy; không dùng format_on_save của Conform.
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = vim.api.nvim_create_augroup("plugins_save_pipeline", { clear = true }),
      desc = "ESLint fix rồi format trước khi lưu",
      callback = save_pipeline,
    })
  end,
  opts = function()
    return {
      formatters_by_ft = formatters_by_ft(),
      formatters = formatter_options(),
      notify_on_error = true,
      -- Thiếu formatter: format tay tự thông báo ở trên; khi lưu thì im lặng.
      notify_no_formatters = false,
    }
  end,
}
