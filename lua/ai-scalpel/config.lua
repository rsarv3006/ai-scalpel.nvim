local M = {}

M.defaults = {
  api = {
    base_url = "http://localhost:11434/v1",
    api_key = nil,
    model = "qwen2.5-coder",
    timeout = 60,
    streaming = true,
  },
  context = {
    max_file_lines = 500,
    include_diagnostics = true,
    include_treesitter = true,
    auto_discover = true,
    max_discovered = 5,
  },
  prompt = {
    system = nil,
  },
  diff = {
    layout = "vertical",
    keymaps = {
      accept = "<leader>sa",
      reject = "<leader>sr",
    },
  },
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
end

function M.get()
  return M.options
end

function M.resolve_api_key()
  local cfg_key = M.options.api.api_key
  local env_key = vim.env.SCALPEL_API_KEY
  if env_key and env_key ~= "" then
    return env_key
  end
  if cfg_key and cfg_key ~= "" then
    return cfg_key
  end
  return nil
end

return M
