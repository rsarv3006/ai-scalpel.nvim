local M = {}

M.default_system_prompt = [[You are an expert code generation assistant. You write clean, idiomatic code that follows the conventions and style of the existing codebase.

Rules:
- Generate only the code requested (function body, function signature + body, etc.), not surrounding boilerplate
- Respect the existing code style, naming conventions, and patterns visible in the context
- Use types, interfaces, and signatures from the provided context
- Handle errors appropriately for the language
- Include brief comments only where the logic is non-obvious
- Do not include markdown code fences in your response
- If the context shows imports/dependencies, use them rather than redefining]]

function M.build(ctx, description, relevant_contents, system_override)
  local system = system_override or M.default_system_prompt

  local parts = {}

  table.insert(parts, "## Current File")
  table.insert(parts, string.format("Path: %s", ctx.current_file.path))
  table.insert(parts, string.format("Language: %s", ctx.current_file.filetype))
  table.insert(parts, "")
  table.insert(parts, ctx.current_file.content)

  if ctx.diagnostics and #ctx.diagnostics > 0 then
    table.insert(parts, "")
    table.insert(parts, "## LSP Diagnostics")
    for _, d in ipairs(ctx.diagnostics) do
      table.insert(parts, string.format("Line %d, Col %d [%s]: %s", d.line, d.col, d.severity, d.message))
    end
  end

  if ctx.symbols and #ctx.symbols > 0 then
    table.insert(parts, "")
    table.insert(parts, "## Symbols in Current File")
    for _, s in ipairs(ctx.symbols) do
      table.insert(parts, string.format("Line %d: [%s] %s", s.line, s.kind, s.text))
    end
  end

  if relevant_contents and next(relevant_contents) then
    table.insert(parts, "")
    table.insert(parts, "## Relevant Files")
    for path, content in pairs(relevant_contents) do
      table.insert(parts, "")
      table.insert(parts, string.format("### %s", path))
      table.insert(parts, content)
    end
  end

  local user_prompt = string.format(
    "Here is the code context.\n\n%s\n\nRequest: %s\n\nGenerate the code to fulfill this request. Return only the code, no explanation.",
    table.concat(parts, "\n"),
    description
  )

  return {
    system = system,
    user = user_prompt,
  }
end

return M
