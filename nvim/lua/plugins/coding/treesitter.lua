-- Treesitter: nvim-treesitter (nhánh main) chỉ cài parser và queries; highlight,
-- fold, indent được bật bằng API native qua autocmd FileType dưới đây.
-- Parser cài vào stdpath("data")/site (mặc định của plugin), biên dịch tại máy
-- (cần `tree-sitter` CLI, C compiler, curl, tar), không commit vào repo.
--
-- Lệnh: :TSInstall, :TSUpdate, :TSUninstall, :TSLog, :checkhealth nvim-treesitter.
-- Kiểm tra: :Inspect, :InspectTree, :EditQuery, :checkhealth vim.treesitter.
-- Thêm ngôn ngữ: thêm tên parser vào `parsers`; filetype khác tên parser thì
-- dùng vim.treesitter.language.register(). Query mở rộng: after/queries/<lang>/.

-- Parser mặc định (Godot/GDScript để nhóm Extras quản lý).
local parsers = {
  -- Web
  "javascript", "typescript", "tsx", "html", "css", "scss", "jsdoc",
  -- Dữ liệu & cấu hình (jsonc dùng parser json: nhánh main không còn parser jsonc)
  "json", "yaml", "xml", "toml",
  -- Ngôn ngữ lập trình
  "lua", "luadoc", "c", "cpp", "python",
  -- Phát triển Neovim
  "vim", "vimdoc", "query", "regex", "luap",
  -- Tài liệu
  "markdown", "markdown_inline", "comment",
  -- Công cụ
  "bash", "dockerfile", "cmake", "gitignore", "gitcommit", "git_config",
  "git_rebase", "gitattributes", "diff",
}

-- File lớn: không tự bật highlight/fold/indent Treesitter (dùng native).
local large_file = { size = 1024 * 1024, lines = 20000 }

-- Ngôn ngữ dùng indent native thay vì indent Treesitter.
local indent_disabled = {
  python = true, -- indent native của Python ổn định hơn
  yaml = true,
  markdown = true,
}

-- Filetype tiện ích (phần lớn đã bị loại vì buftype ~= "").
local excluded_ft = {
  ["neo-tree"] = true,
  Outline = true,
  mason = true,
  lazy = true,
  notify = true,
  qf = true,
  which_key = true,
  fzf = true,
}

local fold_expr = "v:lua.vim.treesitter.foldexpr()"
local indent_expr = "v:lua.require'nvim-treesitter'.indentexpr()"

local function is_large(buf)
  local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(buf))
  return (stat and stat.size > large_file.size) or vim.api.nvim_buf_line_count(buf) > large_file.lines
end

-- Đặt fold Treesitter cho window đang hiện buffer, hoặc khôi phục giá trị
-- global nếu window vừa chuyển sang buffer không dùng Treesitter.
local function apply_fold(win, buf)
  if vim.b[buf].ts_folds then
    vim.wo[win][0].foldmethod = "expr"
    vim.wo[win][0].foldexpr = fold_expr
  elseif vim.wo[win].foldexpr == fold_expr then
    vim.wo[win][0].foldmethod = vim.go.foldmethod
    vim.wo[win][0].foldexpr = vim.go.foldexpr
  end
end

-- Bật các tính năng Treesitter cho buffer nếu có parser và query tương ứng.
local function attach(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return
  end
  local ft = vim.bo[buf].filetype
  local lang = vim.treesitter.language.get_lang(ft)
  if excluded_ft[ft] or not lang or not vim.treesitter.language.add(lang) then
    return -- chưa có parser: giữ syntax/indent native
  end
  if is_large(buf) then
    vim.b[buf].large_file = true -- plugin khác (dropbar...) có thể đọc cờ này
    -- Một số ftplugin native (vd. lua, markdown) tự bật highlight: tắt lại,
    -- dùng syntax regex. Bật thủ công bằng <leader>uT nếu cần.
    if vim.treesitter.highlighter.active[buf] then
      vim.treesitter.stop(buf)
    end
    return
  end

  local query = vim.treesitter.query.get
  if query(lang, "highlights") and not vim.treesitter.highlighter.active[buf] then
    pcall(vim.treesitter.start, buf, lang)
  end
  if query(lang, "folds") then
    vim.b[buf].ts_folds = true
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      apply_fold(win, buf)
    end
  end
  if query(lang, "indents") and not indent_disabled[lang] then
    vim.bo[buf].indentexpr = indent_expr
  end
end

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false, -- nhánh main không hỗ trợ lazy-load
  build = ":TSUpdate", -- cập nhật parser khi plugin cập nhật
  config = function()
    local group = vim.api.nvim_create_augroup("plugins_treesitter", { clear = true })
    vim.api.nvim_create_autocmd("FileType", {
      group = group,
      desc = "Bật Treesitter cho buffer",
      callback = function(args)
        attach(args.buf)
      end,
    })
    vim.api.nvim_create_autocmd("BufWinEnter", {
      group = group,
      desc = "Đồng bộ fold Treesitter theo buffer trong window",
      callback = function(args)
        apply_fold(vim.api.nvim_get_current_win(), args.buf)
      end,
    })

    -- Buffer đã mở trước khi plugin load (file đầu tiên).
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) then
        attach(buf)
      end
    end

    -- Cài parser còn thiếu (bất đồng bộ, parser lỗi không chặn parser khác).
    local installed = require("nvim-treesitter").get_installed("parsers")
    local missing = vim.tbl_filter(function(lang)
      return not vim.list_contains(installed, lang)
    end, parsers)
    if #missing == 0 then
      return
    end
    if vim.fn.executable("tree-sitter") ~= 1 then
      vim.notify(
        "Thiếu `tree-sitter` CLI, không thể cài parser Treesitter (xem :checkhealth nvim-treesitter).",
        vim.log.levels.WARN,
        { title = "Treesitter" }
      )
      return
    end
    require("nvim-treesitter").install(missing, { summary = true }):await(vim.schedule_wrap(function()
      -- Bật Treesitter cho các buffer đang mở mà không cần khởi động lại.
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) then
          attach(buf)
        end
      end
    end))
  end,
}
