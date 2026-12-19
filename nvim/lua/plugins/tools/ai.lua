-- AI agents: sidekick.nvim chạy các CLI agent (Claude Code, Codex, Antigravity...)
-- trong terminal bên phải Neovim và gửi file/vùng chọn/diagnostics sang agent.
-- Mỗi CLI tự cài và tự đăng nhập; plugin không giữ API key.
-- File do agent sửa được tự reload (cli.watch + 'autoread').

-- Chỉ các agent đã cài. Khi chưa phiên nào mở thì hỏi chọn agent (chỉ có một
-- thì dùng luôn); đã mở một phiên thì dùng phiên đó.
local installed = { installed = true }

---@param fn string hàm trong sidekick.cli
---@param opts? table
local function cli(fn, opts)
  return function()
    -- Sidekick ghi thêm vào opts/filter nên mỗi lần gọi dùng một bản sao.
    require("sidekick.cli")[fn](vim.tbl_extend("force", { filter = vim.deepcopy(installed) }, opts or {}))
  end
end

local function agent(name)
  return function()
    require("sidekick.cli").toggle({ name = name, focus = true })
  end
end

return {
  {
    "folke/sidekick.nvim",
    cmd = "Sidekick",
    keys = {
      { "<leader>aa", cli("toggle"), desc = "Bật/tắt cửa sổ AI agent" },
      { "<leader>ac", agent("claude"), desc = "Bật/tắt Claude Code" },
      { "<leader>ax", agent("codex"), desc = "Bật/tắt Codex" },
      { "<leader>ag", agent("agy"), desc = "Bật/tắt Antigravity" },
      { "<leader>as", cli("select"), desc = "Chọn AI agent đã cài" },
      { "<leader>ad", cli("close"), desc = "Đóng phiên AI agent" },
      { "<leader>af", cli("send", { msg = "{file}" }), desc = "Gửi file hiện tại cho AI agent" },
      { "<leader>at", cli("send", { msg = "{this}" }), mode = { "n", "x" }, desc = "Gửi vị trí/vùng chọn cho AI agent" },
      { "<leader>av", cli("send", { msg = "{selection}" }), mode = "x", desc = "Gửi nội dung vùng chọn cho AI agent" },
      {
        "<leader>ap",
        function()
          require("sidekick.cli").prompt()
        end,
        mode = { "n", "x" },
        desc = "Chọn prompt mẫu gửi AI agent",
      },
    },
    opts = {
      -- Next Edit Suggestions cần Copilot LSP: không dùng.
      nes = { enabled = false },
      copilot = { status = { enabled = false } },
      cli = {
        picker = "fzf-lua",
        tools = {
          -- Antigravity CLI (thay Gemini CLI), sidekick chưa có sẵn.
          agy = {
            cmd = { "agy" },
            is_proc = "\\<agy\\>",
            url = "https://antigravity.google/product/antigravity-cli",
            continue = { "--continue" },
          },
        },
      },
    },
  },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>a", group = "AI", mode = { "n", "x" } } } },
  },
}
