-- html: bật linked editing (sửa thẻ mở thì thẻ đóng đổi theo).

---@type vim.lsp.Config
return {
  on_attach = function(client)
    vim.lsp.linked_editing_range.enable(true, { client_id = client.id })
  end,
}
