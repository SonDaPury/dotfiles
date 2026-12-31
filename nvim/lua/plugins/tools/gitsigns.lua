-- Git: gitsigns.nvim lo sign, thao tác hunk, blame và xem commit (dùng `git`
-- có sẵn, không plugin Git khác). LazyGit dùng bên ngoài; watch_gitdir (mặc
-- định bật) tự cập nhật khi repo đổi từ công cụ ngoài.
--
-- Xem commit dùng API chính thức của Gitsigns (chỉ đọc, không checkout,
-- không đụng index/working tree):
--   - show(): metadata + patch đầy đủ của commit.
--   - diff(sha, nil, { commit = true }): panel cây file đổi trong commit +
--     diff side-by-side, mở tab riêng. Phím trong panel (g? xem đủ): <CR> mở
--     file, ]f/[f file sau/trước, ]c/[c hunk, q đóng.
--   - blame(): blame cả file; <CR> mở menu, s/S xem commit, D diff commit.

-- File lớn (> 1 MiB) không attach; số dòng giới hạn bằng max_file_length.
local MAX_FILE_SIZE = 1024 * 1024

local function gs()
  return require("gitsigns")
end

-- SHA của dòng dưới cursor bằng `git blame` (đọc nội dung buffer qua
-- --contents nên đúng cả khi có thay đổi chưa lưu). nil nếu chưa commit.
local function line_commit()
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  local lnum = vim.api.nvim_win_get_cursor(0)[1]
  local result = vim
    .system({ "git", "blame", "--porcelain", "-L", lnum .. "," .. lnum, "--contents", "-", "--", file }, {
      cwd = vim.fs.dirname(file),
      stdin = vim.api.nvim_buf_get_lines(buf, 0, -1, false),
      text = true,
    })
    :wait(5000)
  local sha = result.code == 0 and result.stdout:match("^(%x+)") or nil
  if not sha or sha:match("^0+$") then
    vim.notify("Dòng hiện tại chưa thuộc commit nào", vim.log.levels.WARN)
    return nil
  end
  return sha
end

local function show_commit()
  local sha = line_commit()
  if sha then
    gs().show(sha, { open = "tabnew" }, function(err)
      -- Buffer gitsigns:// chỉ để xem: không hiện trên bufferline.
      if not err then
        vim.schedule(function()
          vim.bo.buflisted = false
        end)
      end
    end)
  end
end

local function commit_diff()
  local sha = line_commit()
  if sha then
    gs().diff(sha, nil, { commit = true })
  end
end

local function reset_buffer()
  if vim.fn.confirm("Reset toàn bộ thay đổi chưa stage của buffer?", "&Reset\n&Hủy", 2) == 1 then
    gs().reset_buffer()
  end
end

local function toggle_blame()
  local enabled = gs().toggle_current_line_blame()
  vim.notify(("Git blame dòng hiện tại: %s"):format(enabled and "bật" or "tắt"), vim.log.levels.INFO)
end

local function visual_range()
  return { vim.fn.line("."), vim.fn.line("v") }
end

-- Keymap buffer-local khi Gitsigns attach.
local function on_attach(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  -- Notebook hiện dưới dạng Python, luôn khác JSON trong git: hunk vô nghĩa.
  if name:find("%.ipynb$") then
    return false
  end
  local stat = vim.uv.fs_stat(name)
  if (stat and stat.size > MAX_FILE_SIZE) or vim.b[buf].large_file then
    return false
  end
  if vim.list_contains(require("config.exclusions").filetypes, vim.bo[buf].filetype) then
    return false
  end

  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buf = buf, desc = desc })
  end

  map("n", "]h", function()
    gs().nav_hunk("next")
  end, "Hunk tiếp theo")
  map("n", "[h", function()
    gs().nav_hunk("prev")
  end, "Hunk trước đó")

  -- stage_hunk trên hunk đã stage sẽ unstage (thay cho undo_stage_hunk đã deprecated).
  map("n", "<leader>ghs", gs().stage_hunk, "Stage / unstage hunk")
  map("x", "<leader>ghs", function()
    gs().stage_hunk(visual_range())
  end, "Stage / unstage vùng chọn")
  map("n", "<leader>ghr", gs().reset_hunk, "Reset hunk")
  map("x", "<leader>ghr", function()
    gs().reset_hunk(visual_range())
  end, "Reset vùng chọn")
  map("n", "<leader>ghp", gs().preview_hunk, "Preview hunk")
  map("n", "<leader>ghS", gs().stage_buffer, "Stage cả buffer")
  map("n", "<leader>ghR", reset_buffer, "Reset cả buffer (có xác nhận)")

  map("n", "<leader>ghb", function()
    gs().blame_line({ full = true })
  end, "Blame dòng hiện tại (chi tiết)")
  map("n", "<leader>ghB", gs().blame, "Blame cả file")
  map("n", "<leader>ghc", show_commit, "Xem commit của dòng hiện tại")
  map("n", "<leader>ghC", commit_diff, "Diff các file của commit dòng hiện tại")
  map("n", "<leader>ghd", gs().diffthis, "Diff với index")
  map("n", "<leader>ghD", function()
    gs().diffthis("~1")
  end, "Diff với commit trước")

  map({ "o", "x" }, "ih", gs().select_hunk, "Trong hunk")
end

return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    keys = {
      { "<leader>ug", toggle_blame, desc = "Bật/tắt git blame dòng hiện tại" },
    },
    opts = {
      signs_staged_enable = true,
      attach_to_untracked = true,
      watch_gitdir = { follow_files = true },
      numhl = false,
      linehl = false,
      word_diff = false,
      current_line_blame = true,
      current_line_blame_opts = { delay = 500, virt_text_pos = "eol" },
      -- Màu GitSignsCurrentLineBlame của colorscheme (chữ phụ).
      current_line_blame_formatter = " <author>, <author_time:%R> • <summary>",
      current_line_blame_formatter_nc = " Chưa commit",
      max_file_length = 20000,
      preview_config = { border = "rounded" },
      on_attach = on_attach,
    },
    config = function(_, opts)
      if vim.fn.executable("git") == 0 then
        vim.notify("Không tìm thấy `git`: Gitsigns không được bật", vim.log.levels.WARN)
        return
      end
      require("gitsigns").setup(opts)
    end,
  },
  {
    "folke/which-key.nvim",
    opts = {
      spec = {
        { "<leader>g", group = "Git", mode = { "n", "x" } },
        { "<leader>gh", group = "Git Hunk", mode = { "n", "x" } },
      },
    },
  },
}
