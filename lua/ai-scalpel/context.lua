local M = {}

function M.get_current_file(max_lines)
  local bufnr = vim.api.nvim_get_current_buf()
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)

  if max_lines and #lines > max_lines then
    local truncated = {}
    for i = 1, max_lines do
      table.insert(truncated, lines[i])
    end
    table.insert(truncated, "... (truncated, " .. #lines .. " total lines)")
    lines = truncated
  end

  local filepath = vim.api.nvim_buf_get_name(bufnr)
  local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufnr })

  return {
    path = filepath,
    filetype = filetype,
    lines = lines,
    content = table.concat(lines, "\n"),
  }
end

function M.get_diagnostics(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local diags = vim.diagnostic.get(bufnr)

  if #diags == 0 then
    return nil
  end

  local result = {}
  for _, d in ipairs(diags) do
    table.insert(result, {
      line = d.lnum + 1,
      col = d.col + 1,
      severity = vim.diagnostic.severity[d.severity],
      message = d.message,
      source = d.source,
    })
  end

  return result
end

function M.format_diagnostics(diagnostics)
  if not diagnostics or #diagnostics == 0 then
    return ""
  end

  local lines = { "LSP Diagnostics:" }
  for _, d in ipairs(diagnostics) do
    table.insert(lines, string.format("  Line %d, Col %d [%s]: %s", d.line, d.col, d.severity, d.message))
  end
  return table.concat(lines, "\n")
end

function M.get_treesitter_symbols(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()

  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok or not parser then
    return nil
  end

  local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufnr })
  local query = M._get_symbol_query(filetype)
  if not query then
    return nil
  end

  local root = parser:parse()[1]:root()
  local symbols = {}

  for id, node in query:iter_captures(root, bufnr, 0, -1) do
    local name = query.captures[id]
    local text = vim.treesitter.get_node_text(node, bufnr)
    local start_row, _, _, _ = node:range()

    table.insert(symbols, {
      kind = name,
      text = text,
      line = start_row + 1,
    })
  end

  return symbols
end

function M._get_symbol_query(filetype)
  local lang_queries = {
    python = "(function_definition name: (_) @function) (class_definition name: (_) @class)",
    lua = "(function_declaration name: (_) @function) (function_definition name: (_) @function)",
    javascript = "(function_declaration name: (_) @function) (arrow_function) (class_declaration name: (_) @class) (method_definition name: (_) @method)",
    typescript = "(function_declaration name: (_) @function) (arrow_function) (class_declaration name: (_) @class) (method_definition name: (_) @method) (interface_declaration name: (_) @interface) (type_alias_declaration name: (_) @type)",
    go = "(function_declaration name: (_) @function) (method_declaration name: (_) @method) (type_declaration name: (_) @type)",
    rust = "(function_item name: (_) @function) (struct_item name: (_) @struct) (enum_item name: (_) @enum) (impl_item) @impl (trait_item name: (_) @trait)",
    c = "(function_declarator declarator: (_) @function)",
    cpp = "(function_declarator declarator: (_) @function) (class_specifier name: (_) @class)",
    ruby = "(method name: (_) @method) (class name: (_) @class)",
    java = "(method_declaration name: (_) @method) (class_declaration name: (_) @class) (interface_declaration name: (_) @interface)",
  }

  local query_str = lang_queries[filetype]
  if not query_str then
    return nil
  end

  local ok, lang = pcall(vim.treesitter.language.get_lang, filetype)
  if not ok then
    lang = filetype
  end

  local parse_ok, query = pcall(vim.treesitter.query.parse, lang or filetype, query_str)
  if not parse_ok then
    return nil
  end

  return query
end

function M.format_treesitter_symbols(symbols)
  if not symbols or #symbols == 0 then
    return ""
  end

  local lines = { "Symbols in current file:" }
  for _, s in ipairs(symbols) do
    table.insert(lines, string.format("  Line %d: [%s] %s", s.line, s.kind, s.text))
  end
  return table.concat(lines, "\n")
end

function M.collect(opts)
  opts = opts or {}
  local max_lines = opts.max_file_lines or 500
  local include_diagnostics = opts.include_diagnostics ~= false
  local include_treesitter = opts.include_treesitter ~= false
  local auto_discover = opts.auto_discover or false
  local max_discovered = opts.max_discovered or 5

  local ctx = {}

  ctx.current_file = M.get_current_file(max_lines)

  if include_diagnostics then
    ctx.diagnostics = M.get_diagnostics()
  end

  if include_treesitter then
    ctx.symbols = M.get_treesitter_symbols()
  end

  if auto_discover then
    ctx.auto_discovered = require("ai-scalpel.auto_discover").discover(nil, max_discovered)
  else
    ctx.auto_discovered = {}
  end

  return ctx
end

return M
