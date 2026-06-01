local M = {}

local relevant_files = {}

function M.add(filepath)
  local abs = vim.fn.fnamemodify(filepath, ":p")
  relevant_files[abs] = true
end

function M.remove(filepath)
  local abs = vim.fn.fnamemodify(filepath, ":p")
  relevant_files[abs] = nil
end

function M.is_marked(filepath)
  local abs = vim.fn.fnamemodify(filepath, ":p")
  return relevant_files[abs] == true
end

function M.list()
  local result = {}
  for path, _ in pairs(relevant_files) do
    table.insert(result, path)
  end
  table.sort(result)
  return result
end

function M.clear()
  relevant_files = {}
end

function M.get_contents(max_lines)
  local contents = {}
  for path, _ in pairs(relevant_files) do
    local ok, lines = pcall(vim.fn.readfile, path)
    if ok and lines then
      local truncated = lines
      if max_lines and #lines > max_lines then
        truncated = {}
        for i = 1, max_lines do
          table.insert(truncated, lines[i])
        end
        table.insert(truncated, "... (truncated, " .. #lines .. " total lines)")
      end
      contents[path] = table.concat(truncated, "\n")
    end
  end
  return contents
end

return M
