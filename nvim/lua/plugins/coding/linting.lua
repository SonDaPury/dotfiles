-- Linting: nvim-lint cho external linters (khai báo trong config/linters.lua),
-- bổ trợ cho diagnostics của LSP. Kết quả hiển thị qua vim.diagnostic với cấu
-- hình của core/diagnostics.lua. ESLint dùng Language Server (util/eslint.lua).
--
-- Automatic Linting: vim.g.auto_lint = false tắt toàn cục, vim.b.auto_lint =
-- false tắt riêng buffer. ESLint Fix on Save: vim.g/b.eslint_fix_on_save.

local DEBOUNCE_MS = 300

-- Timer debounce theo buffer (InsertLeave).
local timers = {}

local function stop_timer(buf)
  local timer = timers[buf]
  if timer then
    timer:stop()
    timer:close()
    timers[buf] = nil
  end
end

local function lint_context(buf)
  local filename = vim.api.nvim_buf_get_name(buf)
  return { buf = buf, filename = filename, dirname = vim.fs.dirname(filename) }
end

-- Lệnh thực thi của linter (cmd có thể là hàm, vd. tìm trong node_modules).
local function resolve_cmd(linter)
  local cmd = linter.cmd
  if type(cmd) == "function" then
    local ok, value = pcall(cmd)
    cmd = ok and value or nil
  end
  return cmd
end

-- Linter của registry áp dụng cho buffer: bật, đúng filetype, thỏa condition.
-- Trả về danh sách tên chạy được và danh sách tên thiếu executable.
local function linters_for(buf)
  local lint = require("lint")
  local ft = vim.bo[buf].filetype
  local ctx = lint_context(buf)
  local runnable, missing = {}, {}
  for name, spec in pairs(require("config.linters").linters) do
    if spec.enabled ~= false and vim.list_contains(spec.filetypes or {}, ft) then
      local ok, pass = true, true
      if spec.condition then
        ok, pass = pcall(spec.condition, ctx)
      end
      if ok and pass then
        local linter = lint.linters[name]
        if type(linter) == "function" then
          linter = linter()
        end
        local cmd = linter and resolve_cmd(linter)
        if cmd and vim.fn.executable(cmd) == 1 then
          table.insert(runnable, name)
        else
          table.insert(missing, name)
        end
      end
    end
  end
  table.sort(runnable)
  return runnable, missing
end

-- Buffer phù hợp để lint tự động.
local function auto_lintable(buf)
  if vim.g.auto_lint == false or vim.b[buf].auto_lint == false then
    return false
  end
  local bo = vim.bo[buf]
  if bo.buftype ~= "" or bo.binary then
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
  return not vim.b[buf].large_file
end

-- Chạy linter bất đồng bộ trên buffer hiện tại (nvim-lint chỉ lint buffer
-- hiện tại). cwd = thư mục của file để linter tự tìm config của project.
---@param names string[]
---@param unsaved boolean buffer có thay đổi chưa lưu: chỉ chạy linter đọc stdin
local function run(buf, names, unsaved)
  if #names == 0 or buf ~= vim.api.nvim_get_current_buf() then
    return
  end
  local name = vim.api.nvim_buf_get_name(buf)
  require("lint").try_lint(names, {
    cwd = name ~= "" and vim.fs.dirname(name) or nil,
    filter = unsaved and "stdin" or nil,
  })
end

local function auto_lint(buf, unsaved)
  if not vim.api.nvim_buf_is_valid(buf) or not auto_lintable(buf) then
    return
  end
  run(buf, (linters_for(buf)), unsaved)
end

local function lint_debounced(buf)
  stop_timer(buf)
  local timer = vim.uv.new_timer()
  timers[buf] = timer
  timer:start(
    DEBOUNCE_MS,
    0,
    vim.schedule_wrap(function()
      stop_timer(buf)
      auto_lint(buf, vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].modified)
    end)
  )
end

-- Xóa diagnostics của external linters (không đụng tới LSP hay plugin khác).
local function clear_lint_diagnostics(buf)
  local lint = require("lint")
  for name in pairs(require("config.linters").linters) do
    local ns = lint.get_namespace(name)
    if ns then
      vim.diagnostic.reset(ns, buf)
    end
  end
end

-- Lint thủ công: chạy cả khi Automatic Linting tắt, không sửa hay lưu file.
local function lint_manual()
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  local runnable, missing = linters_for(buf)
  if #runnable > 0 then
    run(buf, runnable, vim.bo[buf].modified)
  end
  if #missing > 0 then
    vim.notify(("Linter chưa cài: %s"):format(table.concat(missing, ", ")), vim.log.levels.WARN)
  elseif #runnable == 0 then
    local has_lsp = #vim.lsp.get_clients({ bufnr = buf }) > 0
    vim.notify(
      has_lsp and ("`%s` không có external linter, chỉ dùng diagnostics của LSP"):format(ft)
        or ("Không có linter cho `%s`"):format(ft),
      vim.log.levels.INFO
    )
  end
end

local function eslint_fix_manual()
  local buf = vim.api.nvim_get_current_buf()
  if not vim.bo[buf].modifiable or vim.bo[buf].readonly then
    vim.notify("Buffer không sửa được, bỏ qua ESLint fix", vim.log.levels.WARN)
    return
  end
  if
    #vim.api.nvim_buf_get_extmarks(buf, vim.api.nvim_create_namespace("nvim.multicursor"), 0, -1, { limit = 1 }) > 0
  then
    vim.notify("Đang multi-cursor, bỏ qua ESLint fix", vim.log.levels.WARN)
    return
  end
  local ok, err = require("util.eslint").fix(buf)
  if not ok then
    vim.notify(err, vim.log.levels.WARN)
  end
end

local function notify_state(what, scope, enabled)
  vim.notify(("%s (%s): %s"):format(what, scope, enabled and "bật" or "tắt"), vim.log.levels.INFO)
end

local function toggle_auto_lint_global()
  local enabled = vim.g.auto_lint == false
  vim.g.auto_lint = enabled
  if enabled then
    auto_lint(vim.api.nvim_get_current_buf(), vim.bo.modified)
  else
    for buf, _ in pairs(timers) do
      stop_timer(buf)
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) then
        clear_lint_diagnostics(buf)
      end
    end
  end
  notify_state("Auto lint", "toàn cục", enabled)
end

local function toggle_auto_lint_buffer()
  local buf = vim.api.nvim_get_current_buf()
  local enabled = vim.b.auto_lint == false
  vim.b.auto_lint = enabled
  if enabled then
    auto_lint(buf, vim.bo.modified)
  else
    stop_timer(buf)
    clear_lint_diagnostics(buf)
  end
  if enabled and vim.g.auto_lint == false then
    vim.notify("Auto lint (buffer): bật — nhưng đang tắt toàn cục", vim.log.levels.WARN)
    return
  end
  notify_state("Auto lint", "buffer", enabled)
end

local function toggle_eslint_global()
  local enabled = vim.g.eslint_fix_on_save == false
  vim.g.eslint_fix_on_save = enabled
  notify_state("ESLint fix on save", "toàn cục", enabled)
end

local function toggle_eslint_buffer()
  local enabled = vim.b.eslint_fix_on_save == false
  vim.b.eslint_fix_on_save = enabled
  if enabled and vim.g.eslint_fix_on_save == false then
    vim.notify("ESLint fix on save (buffer): bật — nhưng đang tắt toàn cục", vim.log.levels.WARN)
    return
  end
  notify_state("ESLint fix on save", "buffer", enabled)
end

return {
  "mfussenegger/nvim-lint",
  -- BufReadPost: lazy.nvim phát lại event sau khi load nên file đầu tiên được lint.
  event = { "BufReadPost", "BufNewFile" },
  keys = {
    { "<leader>cL", lint_manual, desc = "Lint buffer hiện tại" },
    { "<leader>cE", eslint_fix_manual, desc = "ESLint fix all" },
    { "<leader>ul", toggle_auto_lint_global, desc = "Bật/tắt auto lint (toàn cục)" },
    { "<leader>uL", toggle_auto_lint_buffer, desc = "Bật/tắt auto lint (buffer)" },
    { "<leader>ue", toggle_eslint_global, desc = "Bật/tắt ESLint fix on save (toàn cục)" },
    { "<leader>uE", toggle_eslint_buffer, desc = "Bật/tắt ESLint fix on save (buffer)" },
  },
  config = function()
    local lint = require("lint")
    -- Linter của registry: ghi đè trường theo options, hoặc định nghĩa mới
    -- (linter không có sẵn trong nvim-lint, vd. taplo).
    for name, spec in pairs(require("config.linters").linters) do
      if spec.enabled ~= false and spec.options then
        local base = lint.linters[name]
        if type(base) == "function" then
          base = base()
        end
        lint.linters[name] = vim.tbl_extend("force", base or {}, spec.options)
      end
    end

    local group = vim.api.nvim_create_augroup("plugins_lint", { clear = true })
    vim.api.nvim_create_autocmd("BufReadPost", {
      group = group,
      desc = "Lint sau khi mở file",
      callback = function(args)
        -- schedule: khi lazy.nvim phát lại event lúc vừa load plugin, filetype
        -- của buffer đầu tiên chưa được nhận diện.
        vim.schedule(function()
          auto_lint(args.buf, false)
        end)
      end,
    })
    vim.api.nvim_create_autocmd("BufWritePost", {
      group = group,
      desc = "Lint sau khi lưu file",
      callback = function(args)
        stop_timer(args.buf) -- gộp với InsertLeave vừa xảy ra
        auto_lint(args.buf, false)
      end,
    })
    vim.api.nvim_create_autocmd("InsertLeave", {
      group = group,
      desc = "Lint (debounce) sau khi thoát Insert mode",
      callback = function(args)
        if auto_lintable(args.buf) then
          lint_debounced(args.buf)
        end
      end,
    })
    vim.api.nvim_create_autocmd("BufWipeout", {
      group = group,
      desc = "Hủy lint đang chờ của buffer bị đóng",
      callback = function(args)
        stop_timer(args.buf)
      end,
    })
  end,
}
