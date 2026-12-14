-- Entry point: điều phối quá trình khởi tạo config.

require("core.options")
require("core.diagnostics")
require("core.lsp")
require("core.keymaps")
require("core.autocmds")

-- Plugin manager, after the core config.
require("config.lazy")
