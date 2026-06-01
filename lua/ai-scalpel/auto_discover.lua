local M = {}

function M.discover(bufnr, max_files)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  max_files = max_files or 5

  local filepath = vim.api.nvim_buf_get_name(bufnr)
  if filepath == "" then
    return {}
  end

  local clients = vim.lsp.get_clients({ bufnr = bufnr })
  if #clients == 0 then
    return {}
  end

  local related_files = {}
  local seen = { [filepath] = true }

  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok or not parser then
    return {}
  end

  local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufnr })
  local query = require("ai-scalpel.context")._get_symbol_query(filetype)
  if not query then
    return {}
  end

  local root = parser:parse()[1]:root()
  local found_nodes = {}

  for id, node in query:iter_captures(root, bufnr, 0, -1) do
    local name = query.captures[id]
    if name == "function" or name == "class" or name == "method" or name == "type" or name == "struct" or name == "enum" or name == "trait" or name == "impl" or name == "interface" then
      table.insert(found_nodes, node)
    end
  end

  for _, client in ipairs(clients) do
    if #related_files >= max_files then
      break
    end

    for _, node in ipairs(found_nodes) do
      if #related_files >= max_files then
        break
      end

      local row, col, _, _ = node:range()
      local params = {
        textDocument = vim.lsp.util.make_text_document_params(bufnr),
        position = { line = row, character = col },
      }

      local result = client.request_sync("textDocument/definition", params, 1000, bufnr)
      if result and result.result then
        local locations = vim.islist(result.result) and result.result or { result.result }
        for _, loc in ipairs(locations) do
          local uri = loc.uri or loc.targetUri
          if uri then
            local path = vim.uri_to_fname(uri)
            if path ~= filepath and not seen[path] and vim.fn.filereadable(path) == 1 then
              seen[path] = true
              table.insert(related_files, path)
              if #related_files >= max_files then
                break
              end
            end
          end
        end
      end
    end
  end

  return related_files
end

return M
