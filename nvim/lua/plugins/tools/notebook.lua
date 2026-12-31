-- Jupyter Notebook: jupytext.nvim mở/lưu .ipynb dưới dạng Python với cell `# %%`,
-- molten-nvim chạy cell bằng Jupyter kernel và hiện output dưới cell. File .py có
-- `# %%` cũng chạy được từng cell.
--
-- Kernel: venv của project (cần `ipykernel` trong venv), không có thì dùng môi
-- trường riêng của Neovim ở stdpath("data")/jupyter/env (tự tạo khi cài plugin,
-- cập nhật bằng :Lazy build molten-nvim). Tạo notebook mới: :NotebookNew <tên>.
-- Biểu đồ mở bằng ứng dụng xem ảnh của hệ điều hành (<leader>mp).

local function nb()
  return require("util.notebook")
end

local function is_notebook(buf)
  return vim.api.nvim_buf_get_name(buf):find("%.ipynb$") ~= nil
end

local function goto_cell(cell)
  vim.api.nvim_win_set_cursor(0, { math.max(math.min(cell.first, cell.stop), 1), 0 })
end

local function run_cell()
  local cells = nb().cells()
  nb().run({ cells[nb().current(cells)] })
end

local function run_cell_and_next()
  local cells = nb().cells()
  local index = nb().current(cells)
  nb().run({ cells[index] })
  if index and cells[index + 1] then
    goto_cell(cells[index + 1])
  end
end

local function run_visual()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  nb().run({ { code = true, first = math.min(first, last), last = math.max(first, last) } })
end

local function run_all()
  nb().run(nb().cells())
end

local function run_above()
  local cells = nb().cells()
  nb().run(vim.list_slice(cells, 1, nb().current(cells) or 0))
end

local function jump(step)
  return function()
    local cells = nb().cells()
    local target = cells[(nb().current(cells) or 0) + step]
    if target then
      goto_cell(target)
    end
  end
end

local function add_cell(marker)
  return function()
    local cells = nb().cells()
    local cell = cells[nb().current(cells)]
    local row = cell and cell.stop or vim.api.nvim_buf_line_count(0)
    local lines = { marker, "", "" }
    if (vim.fn.getline(row)):find("%S") then
      table.insert(lines, 1, "")
    end
    vim.api.nvim_buf_set_lines(0, row, row, false, lines)
    vim.api.nvim_win_set_cursor(0, { row + #lines - 1, 0 })
    vim.cmd.startinsert()
  end
end

-- jupytext.nvim đặt file .py trung gian cạnh notebook (đọc nhầm và ghi đè file
-- .py trùng tên), coi lệnh lỗi như đã lưu, và lỗi với notebook thiếu kernelspec.
-- Thay ba hàm phụ trợ của nó để tránh các lỗi này.
local function patch_jupytext()
  local utils = require("jupytext.utils")
  local temp_dir = vim.fs.dirname(vim.fn.tempname()) -- riêng cho phiên này, tự xóa khi thoát

  utils.get_jupytext_file = function(filename, extension)
    local path = vim.fn.resolve(vim.fs.abspath(filename))
    return vim.fs.joinpath(temp_dir, vim.fn.sha256(path):sub(1, 16) .. "." .. extension)
  end

  local original = utils.get_ipynb_metadata
  utils.get_ipynb_metadata = function(filename)
    local ok, metadata = pcall(original, filename)
    if ok and metadata.language and metadata.extension then
      return metadata
    end
    local file =
      assert(io.open(filename, "r"), "Không đọc được " .. filename .. " (tạo mới bằng :NotebookNew)")
    local content = file:read("a")
    file:close()
    local notebook = vim.json.decode(content, { luanil = { object = true } })
    local language = vim.tbl_get(notebook, "metadata", "language_info", "name") or "python"
    local extension = ({ python = "py", julia = "jl", R = "r", r = "r", bash = "sh" })[language]
    return { language = language, extension = assert(extension, "Notebook chưa hỗ trợ ngôn ngữ " .. language) }
  end

  require("jupytext.commands").run_jupytext_command = function(input, options)
    local host = assert(nb().host_python(), "Thiếu môi trường Jupyter, chạy :Lazy build molten-nvim")
    -- Tham số đã được plugin shellescape; bỏ đi vì không chạy qua shell.
    local function unquote(value)
      return vim.fn.shellescape("x") == "'x'" and value:gsub("^'(.*)'$", "%1"):gsub("'\\''", "'")
        or (value:gsub('^"(.*)"$', "%1"))
    end
    local cmd = { host, "-m", "jupytext", (unquote(input)) }
    -- "auto" cần language_info trong notebook: thay bằng đuôi file đích.
    local extension = vim.fn.fnamemodify(unquote(options["--output"]), ":e")
    for name, value in pairs(options) do
      value = unquote(value):gsub("^auto:", extension .. ":")
      cmd[#cmd + 1] = value == "" and name or (name .. "=" .. value)
    end
    local result = vim.system(cmd, { text = true }):wait()
    if result.code ~= 0 then
      error("jupytext lỗi: " .. vim.trim(result.stderr or ""), 0) -- buffer vẫn là "chưa lưu"
    end
  end
end

local function has_output(buf)
  local ns = vim.api.nvim_get_namespaces()["molten-extmarks"]
  return ns and #vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { limit = 1 }) > 0
end

return {
  {
    "GCBallesteros/jupytext.nvim",
    lazy = false, -- phải đăng ký BufReadCmd trước khi mở notebook đầu tiên
    config = function()
      local group = vim.api.nvim_create_augroup("plugins_notebook", { clear = true })
      local write_group = vim.api.nvim_create_augroup("plugins_notebook_write", { clear = true })
      -- Chạy trước BufReadCmd của jupytext.nvim. BufReadCmd thay cho BufReadPre/
      -- Post nên tự phát hai sự kiện này để LSP, lint... được load.
      vim.api.nvim_create_autocmd("BufReadCmd", {
        group = group,
        pattern = "*.ipynb",
        desc = "Chuẩn bị buffer notebook",
        callback = function(args)
          vim.api.nvim_clear_autocmds({ group = "jupytext-nvim", buf = args.buf }) -- :e đọc lại
          vim.api.nvim_clear_autocmds({ group = write_group, buf = args.buf })
          -- Tương tự khi lưu: BufWriteCmd của jupytext.nvim không phát BufWritePre
          -- (save pipeline: format). Đăng ký trước nên chạy trước.
          vim.api.nvim_create_autocmd("BufWriteCmd", {
            group = write_group,
            buf = args.buf,
            desc = "Phát BufWritePre cho notebook",
            callback = function()
              vim.api.nvim_exec_autocmds("BufWritePre", { buf = args.buf, modeline = false })
            end,
          })
          vim.api.nvim_exec_autocmds("BufReadPre", { buf = args.buf, modeline = false })
        end,
      })
      patch_jupytext()
      require("jupytext").setup({ style = "hydrogen" })
      vim.api.nvim_create_autocmd("BufReadCmd", {
        group = group,
        pattern = "*.ipynb",
        desc = "Hoàn tất mở notebook",
        callback = function(args)
          vim.bo[args.buf].modified = false
          -- Bỏ qua header của jupytext; :edit đặt lại cursor sau BufReadCmd nên phải chờ.
          vim.schedule(function()
            if vim.api.nvim_get_current_buf() == args.buf and vim.api.nvim_win_get_cursor(0)[1] == 1 then
              local cell = nb().cells()[1]
              if cell then
                goto_cell(cell)
              end
            end
          end)
          vim.api.nvim_exec_autocmds("BufReadPost", { buf = args.buf, modeline = false })
        end,
      })
      vim.api.nvim_create_user_command("NotebookNew", function(args)
        nb().create(args.args)
      end, { nargs = 1, complete = "file", desc = "Tạo và mở notebook mới" })
    end,
  },
  {
    "benlubas/molten-nvim",
    version = "^1.0.0",
    lazy = false, -- remote plugin: chỉ khai báo lệnh, Python chạy khi dùng lần đầu
    build = {
      function()
        require("util.notebook").install()
      end,
      ":UpdateRemotePlugins",
    },
    init = function()
      vim.g.python3_host_prog = nb().host_python()
      vim.env.JUPYTER_PATH = nb().kernel_path
        .. (vim.env.JUPYTER_PATH and (vim.fn.has("win32") == 1 and ";" or ":") .. vim.env.JUPYTER_PATH or "")

      vim.g.molten_auto_open_output = false
      vim.g.molten_virt_text_output = true -- output nằm ngay dưới cell
      vim.g.molten_virt_text_max_lines = 20
      vim.g.molten_wrap_output = true
      vim.g.molten_output_win_border = "rounded"
      vim.g.molten_output_win_max_height = 30
      vim.g.molten_enter_output_behavior = "open_and_enter"
      vim.g.molten_image_provider = "none"

      local group = vim.api.nvim_create_augroup("plugins_molten", { clear = true })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "MoltenInitPost",
        desc = "Hiện output có sẵn trong notebook",
        callback = function()
          if is_notebook(0) then
            vim.cmd("MoltenImportOutput")
          end
        end,
      })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "MoltenKernelReady",
        desc = "Chạy các cell đang chờ kernel",
        callback = function()
          -- Ngoài autocmd của Molten, tránh gọi lồng vào remote plugin.
          vim.schedule(nb().on_kernel_ready)
        end,
      })
      vim.api.nvim_create_autocmd("BufWritePost", {
        group = group,
        pattern = "*.ipynb",
        desc = "Lưu output của cell vào notebook",
        callback = function(args)
          if args.buf == vim.api.nvim_get_current_buf() and has_output(args.buf) and nb().has_kernel() then
            vim.cmd("MoltenExportOutput!")
          end
        end,
      })
    end,
    keys = {
      { "<leader>mc", run_cell, desc = "Chạy cell hiện tại" },
      { "<leader>mc", run_visual, mode = "x", desc = "Chạy các dòng đang chọn" },
      { "<leader>mn", run_cell_and_next, desc = "Chạy cell và sang cell sau" },
      { "<leader>ma", run_all, desc = "Chạy tất cả cell" },
      { "<leader>mu", run_above, desc = "Chạy từ đầu đến cell hiện tại" },
      { "<leader>mj", jump(1), desc = "Tới cell sau" },
      { "<leader>mk", jump(-1), desc = "Về cell trước" },
      { "<leader>mb", add_cell("# %%"), desc = "Thêm cell code bên dưới" },
      { "<leader>mt", add_cell("# %% [markdown]"), desc = "Thêm cell Markdown bên dưới" },
      { "<leader>mo", "<Cmd>noautocmd MoltenEnterOutput<CR>", desc = "Mở output của cell" },
      { "<leader>mp", "<Cmd>MoltenImagePopup<CR>", desc = "Mở biểu đồ bằng trình xem ảnh" },
      { "<leader>md", "<Cmd>MoltenDelete<CR>", desc = "Xóa output của cell" },
      {
        "<leader>mi",
        function()
          nb().start_kernel()
        end,
        desc = "Bật kernel của project",
      },
      { "<leader>mK", "<Cmd>MoltenInit<CR>", desc = "Chọn kernel khác" },
      { "<leader>mx", "<Cmd>MoltenInterrupt<CR>", desc = "Dừng cell đang chạy" },
      {
        "<leader>mR",
        function()
          nb().restart_kernel()
        end,
        desc = "Khởi động lại kernel, xóa output",
      },
    },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>m", group = "Notebook", mode = { "n", "x" } } } },
  },
}
