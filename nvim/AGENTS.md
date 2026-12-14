# Agent rules (Claude Code, Codex)

Neovim 0.13 config. Rules for any agent editing this directory.

## Keymaps

### Where to put keymaps

- **Native Neovim features** (keymaps that work without any plugin) go in `lua/core/keymaps.lua`.
- **Plugin features** go in that plugin's own config file under `lua/plugins/**` (e.g. the `keys` field of its plugin spec, or its `setup`/`on_attach`). Never put them in `lua/core/keymaps.lua`.
- If a keymap's behaviour depends on a plugin being loaded, it is a plugin keymap.

### Descriptions are required

- Every keymap must have a full `desc` describing what it does, e.g. `{ desc = "Lưu file" }`.
- `desc` must be specific and accurate: no empty, placeholder, or copy-pasted descriptions (e.g. not `"Delete without cut"` on a split mapping).
- Write `desc` in Vietnamese, short and specific: `"Chia cửa sổ ngang"`, `"Xóa highlight tìm kiếm"`.
- Applies to `vim.keymap.set`, plugin spec `keys` entries, and buffer-local keymaps (e.g. LSP `on_attach`).
