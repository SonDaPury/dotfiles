-- Nhận diện filetype bổ sung (native vim.filetype.add).

vim.filetype.add({
  -- Notebook: giữ filetype do jupytext đặt (python...), mặc định là json.
  extension = {
    ipynb = function(_, buf)
      local ft = buf and vim.bo[buf].filetype or ""
      return ft ~= "" and ft or "json"
    end,
  },
  -- Docker Compose và Docker Bake: filetype ghép để docker_language_server
  -- nhận ra, vẫn giữ syntax/LSP của yaml (yamlls) và hcl.
  filename = {
    ["compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["docker-compose.yml"] = "yaml.docker-compose",
    ["docker-bake.hcl"] = "hcl.docker-bake",
  },
  pattern = {
    -- Biến thể: compose.prod.yaml, docker-compose.override.yml, docker-bake.dev.hcl
    [".*/compose%.[^/]+%.ya?ml"] = "yaml.docker-compose",
    [".*/docker%-compose%.[^/]+%.ya?ml"] = "yaml.docker-compose",
    [".*/docker%-bake%.[^/]+%.hcl"] = "hcl.docker-bake",
  },
})
