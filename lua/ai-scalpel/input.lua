local M = {}

local comment_patterns = {
  python = { "^%s*#%s*(.*)", "^%s*\"\"\"(.*)\"\"\"", "^%s*'''(.*)'''" },
  lua = { "^%s*%-%-%s*(.*)", "^%s*%-%-%[%[(.*)%]%]" },
  javascript = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/", "^%s*%*(.*)" },
  typescript = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/", "^%s*%*(.*)" },
  go = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  rust = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  c = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  cpp = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  ruby = { "^%s*#%s*(.*)", "^%s*=begin(.*)=end" },
  java = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  zig = { "^%s*//%s*(.*)" },
  swift = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  kotlin = { "^%s*//%s*(.*)", "^%s*/%*(.*)%*/" },
  haskell = { "^%s*%-%-%s*(.*)", "^%s*%{-(.*)-%}" },
  elixir = { "^%s*#%s*(.*)" },
  shell = { "^%s*#%s*(.*)" },
  bash = { "^%s*#%s*(.*)" },
  yaml = { "^%s*#%s*(.*)" },
  toml = { "^%s*#%s*(.*)" },
}

function M.get_comment_at_cursor(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufnr })
  local cursor = vim.api.nvim_win_get_cursor(0)
  local row = cursor[1] - 1

  local patterns = comment_patterns[filetype]
  if not patterns then
    return nil
  end

  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  local comment_lines = {}

  for i = row, math.max(0, row - 10), -1 do
    local line = lines[i + 1]
    if not line then break end

    local matched = false
    for _, pat in ipairs(patterns) do
      local text = line:match(pat)
      if text then
        table.insert(comment_lines, 1, (text:gsub("^%s*(.-)%s*$", "%1")))
        matched = true
        break
      end
    end

    if not matched then
      break
    end
  end

  if #comment_lines == 0 then
    return nil
  end

  return table.concat(comment_lines, "\n")
end

function M.prompt_user(callback)
  local opts = {
    prompt = "Scalpel: Describe what you want to generate: ",
    default = "",
    highlight = function()
      return vim.fn.str2float("1")
    end,
  }

  vim.ui.input(opts, function(input)
    if input and input ~= "" then
      callback(input)
    end
  end)
end

function M.get_description(callback)
  local comment = M.get_comment_at_cursor()
  if comment and comment ~= "" then
    callback(comment)
    return
  end

  M.prompt_user(callback)
end

return M
