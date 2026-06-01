local M = {}

function M.setup(opts)
  require("ai-scalpel.config").setup(opts)
end

function M.generate()
  local config = require("ai-scalpel.config").get()
  local input = require("ai-scalpel.input")
  local ctx_mod = require("ai-scalpel.context")
  local prompt_mod = require("ai-scalpel.prompt")
  local api = require("ai-scalpel.api")
  local diff = require("ai-scalpel.diff")
  local relevant = require("ai-scalpel.relevant")

  if diff.is_active() then
    vim.notify("Scalpel: A generation is already in progress. Accept or reject it first.", vim.log.levels.WARN)
    return
  end

  vim.notify("Scalpel: Collecting context...", vim.log.levels.INFO)

  local ctx = ctx_mod.collect({
    max_file_lines = config.context.max_file_lines,
    include_diagnostics = config.context.include_diagnostics,
    include_treesitter = config.context.include_treesitter,
    auto_discover = config.context.auto_discover,
    max_discovered = config.context.max_discovered,
  })

  local relevant_contents = relevant.get_contents(config.context.max_file_lines)

  if ctx.auto_discovered and #ctx.auto_discovered > 0 then
    vim.notify("Scalpel: Auto-discovered " .. #ctx.auto_discovered .. " related file(s)", vim.log.levels.INFO)
    for _, path in ipairs(ctx.auto_discovered) do
      if not relevant_contents[path] then
        local f = io.open(path, "r")
        if f then
          local content = f:read("*all")
          f:close()
          local lines = vim.split(content, "\n")
          if #lines > config.context.max_file_lines then
            content = table.concat(vim.list_slice(lines, 1, config.context.max_file_lines), "\n") .. "\n... (truncated)"
          end
          relevant_contents[path] = content
        end
      end
    end
  end

  input.get_description(function(description)
    vim.notify("Scalpel: Generating code...", vim.log.levels.INFO)

    local prompt = prompt_mod.build(ctx, description, relevant_contents, config.prompt.system)

    vim.notify(string.format("Scalpel: Context - diagnostics: %s, symbols: %s, relevant: %s",
      ctx.diagnostics and #ctx.diagnostics or 0,
      ctx.symbols and #ctx.symbols or 0,
      vim.tbl_count(relevant_contents or {})), vim.log.levels.INFO)

    diff.start_conversation(config.prompt.system, prompt.user)

    local filetype = ctx.current_file.filetype
    local streaming = config.api.streaming

    if streaming then
      diff.open_preview("", filetype)

      api.complete(prompt,
        function(chunk)
          vim.schedule(function()
            diff.update_preview(chunk)
          end)
        end,
        function(content)
          vim.schedule(function()
            diff.append_assistant_response(content)
            diff.add_version(content, "v1")
            vim.notify("Scalpel: Generation complete. Use :ScalpelContinue to refine.", vim.log.levels.INFO)
          end)
        end,
        function(err)
          vim.schedule(function()
            diff.close_preview()
            vim.notify("Scalpel: API error: " .. tostring(err), vim.log.levels.ERROR)
          end)
        end
      )
    else
      api.complete(prompt,
        nil,
        function(content)
          vim.schedule(function()
            diff.open_preview(content, filetype)
            diff.append_assistant_response(content)
            vim.notify("Scalpel: Generation complete. Use :ScalpelContinue to refine.", vim.log.levels.INFO)
          end)
        end,
        function(err)
          vim.schedule(function()
            vim.notify("Scalpel: API error: " .. tostring(err), vim.log.levels.ERROR)
          end)
        end
      )
    end
  end)
end

function M.mark_relevant()
  local relevant = require("ai-scalpel.relevant")
  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == "" then
    vim.notify("Scalpel: Buffer has no file path.", vim.log.levels.WARN)
    return
  end
  relevant.add(filepath)
  vim.notify("Scalpel: Marked as relevant: " .. filepath, vim.log.levels.INFO)
end

function M.unmark_relevant()
  local relevant = require("ai-scalpel.relevant")
  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == "" then
    vim.notify("Scalpel: Buffer has no file path.", vim.log.levels.WARN)
    return
  end
  relevant.remove(filepath)
  vim.notify("Scalpel: Unmarked: " .. filepath, vim.log.levels.INFO)
end

function M.list_relevant()
  local relevant = require("ai-scalpel.relevant")
  local files = relevant.list()

  if #files == 0 then
    vim.notify("Scalpel: No relevant files marked.", vim.log.levels.INFO)
    return
  end

  local lines = { "Scalpel: Relevant Files" }
  for _, f in ipairs(files) do
    table.insert(lines, "  " .. f)
  end

  vim.api.nvim_echo(
    vim.tbl_map(function(l) return { l } end, lines),
    false,
    {}
  )
end

function M.accept()
  require("ai-scalpel.diff").accept()
end

function M.reject()
  require("ai-scalpel.diff").reject()
end

function M.abort()
  local api = require("ai-scalpel.api")
  local diff = require("ai-scalpel.diff")

  if api.abort() then
    diff.close_preview()
    vim.notify("Scalpel: Generation aborted.", vim.log.levels.INFO)
  else
    vim.notify("Scalpel: No active generation to abort.", vim.log.levels.WARN)
  end
end

function M.continue()
  local diff = require("ai-scalpel.diff")
  local config = require("ai-scalpel.config").get()
  local api = require("ai-scalpel.api")

  if not diff.get_conversation_history() then
    vim.notify("Scalpel: No conversation to continue. Run :Scalpel first.", vim.log.levels.WARN)
    return
  end

  vim.notify("Scalpel: Collecting context...", vim.log.levels.INFO)

  local ctx = require("ai-scalpel.context").collect({
    max_file_lines = config.context.max_file_lines,
    include_diagnostics = config.context.include_diagnostics,
    include_treesitter = config.context.include_treesitter,
    auto_discover = config.context.auto_discover,
    max_discovered = config.context.max_discovered,
  })

  local relevant_contents = require("ai-scalpel.relevant").get_contents(config.context.max_file_lines)

  if ctx.auto_discovered and #ctx.auto_discovered > 0 then
    vim.notify("Scalpel: Auto-discovered " .. #ctx.auto_discovered .. " related file(s)", vim.log.levels.INFO)
    for _, path in ipairs(ctx.auto_discovered) do
      if not relevant_contents[path] then
        local f = io.open(path, "r")
        if f then
          local content = f:read("*all")
          f:close()
          local lines = vim.split(content, "\n")
          if #lines > config.context.max_file_lines then
            content = table.concat(vim.list_slice(lines, 1, config.context.max_file_lines), "\n") .. "\n... (truncated)"
          end
          relevant_contents[path] = content
        end
      end
    end
  end

  vim.ui.input({ prompt = "Scalpel: Refinement prompt: " }, function(description)
    if not description or description == "" then
      vim.notify("Scalpel: Refinement cancelled.", vim.log.levels.INFO)
      return
    end

    vim.notify("Scalpel: Generating refinement...", vim.log.levels.INFO)

    local prompt = require("ai-scalpel.prompt").build(ctx, description, relevant_contents, config.prompt.system)

    vim.notify(string.format("Scalpel: Context - diagnostics: %s, symbols: %s, relevant: %s",
      ctx.diagnostics and #ctx.diagnostics or 0,
      ctx.symbols and #ctx.symbols or 0,
      vim.tbl_count(relevant_contents or {})), vim.log.levels.INFO)

    local filetype = ctx.current_file.filetype
    local streaming = config.api.streaming

    local insert_start, insert_end = diff.get_insert_range()
    diff.open_preview("", filetype, {
      preserve_insert_range = true,
      insert_start_line = insert_start,
      insert_end_line = insert_end,
    })
    diff.prepare_for_refinement()
    diff.start_conversation(config.prompt.system, prompt.user)

    local messages = {
      { role = "system", content = prompt.system },
      { role = "user", content = prompt.user },
    }
    local body = api._build_body_with_messages(config.api.model, messages, streaming and true)

    api.complete_with_body(body,
      function(chunk)
        vim.schedule(function()
          diff.update_preview(chunk)
        end)
      end,
      function(content)
        vim.schedule(function()
          diff.append_assistant_response(content)
          diff.add_version(content)
          vim.notify("Scalpel: Refinement complete.", vim.log.levels.INFO)
        end)
      end,
      function(err)
        vim.schedule(function()
          vim.notify("Scalpel: API error: " .. tostring(err), vim.log.levels.ERROR)
        end)
      end
    )
  end)
end

return M
