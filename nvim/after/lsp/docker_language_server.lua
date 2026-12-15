-- docker_language_server: chỉ Compose và Bake. Dockerfile do dockerls đảm nhận
-- (completion/hover instruction, lint không cần Docker daemon), tránh hai
-- server cùng lint Dockerfile.

---@type vim.lsp.Config
return {
  filetypes = { "yaml.docker-compose", "hcl.docker-bake" },
}
