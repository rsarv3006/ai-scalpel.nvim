local M = {}

local state = {
  active = false,
  source_bufnr = nil,
  preview_bufnr = nil,
  preview_winid = nil,
  source_winid = nil,
  generated_content = "",
  insert_line = nil,
  insert_start_line = nil,
  insert_end_line = nil,
  original_lines = nil,
  conversation_history = nil,
  system_prompt = nil,
  versions = {},
  current_version_idx = 0,
  filetype = nil,
}

function M.is_active()
  return state.active
end

function M.open_preview(content, filetype, opts)
  opts = opts or {}
  M.close_preview()

  state.generated_content = content
  state.source_bufnr = vim.api.nvim_get_current_buf()
  state.source_winid = vim.api.nvim_get_current_win()
  state.insert_line = vim.api.nvim_win_get_cursor(0)[1]
  state.filetype = filetype or "diff"

  if opts.preserve_insert_range then
    state.insert_start_line = opts.insert_start_line
    state.insert_end_line = opts.insert_end_line
  else
    state.insert_start_line = nil
    state.insert_end_line = nil
  end

  state.versions = {}
  state.current_version_idx = 0

  if content and content ~= "" then
    table.insert(state.versions, { content = content, label = "v1" })
  end

  M._create_preview_buffer()
  M._setup_keymaps()
  M._update_preview_title()
  vim.notify("Scalpel: Generated code ready. Accept or reject.", vim.log.levels.INFO)
end

function M._create_preview_buffer()
  local config = require("ai-scalpel.config").get()
  local layout = config.diff.layout

  local source_width = vim.api.nvim_win_get_width(state.source_winid)
  local preview_width = math.floor(source_width / 2)

  local lines = vim.split(state.generated_content, "\n", { plain = true })

  state.preview_bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(state.preview_bufnr, "[Scalpel Preview]")
  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", true)
  vim.api.nvim_buf_set_option(state.preview_bufnr, "filetype", state.filetype)
  vim.api.nvim_buf_set_option(state.preview_bufnr, "bufhidden", "wipe")
  vim.api.nvim_buf_set_lines(state.preview_bufnr, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", false)

  if layout == "horizontal" then
    vim.cmd("belowright split")
  else
    vim.cmd("belowright vsplit")
  end

  state.preview_winid = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(state.preview_winid, state.preview_bufnr)

  if layout == "horizontal" then
    vim.api.nvim_win_set_height(state.preview_winid, math.max(#lines, 10))
  else
    vim.api.nvim_win_set_width(state.preview_winid, math.max(preview_width, 40))
  end

  vim.api.nvim_set_current_win(state.source_winid)
  state.active = true
end

function M.prepare_for_refinement()
  if state.preview_bufnr and vim.api.nvim_buf_is_valid(state.preview_bufnr) then
    vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", true)
    vim.api.nvim_buf_set_lines(state.preview_bufnr, 0, -1, false, {})
    vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", false)
  end
  state.generated_content = ""
end

function M._setup_keymaps()
  local config = require("ai-scalpel.config").get()
  local accept_key = config.diff.keymaps.accept
  local reject_key = config.diff.keymaps.reject

  for _, bufnr in ipairs({ state.source_bufnr, state.preview_bufnr }) do
    vim.keymap.set("n", accept_key, function()
      M.accept()
    end, { buffer = bufnr, desc = "Scalpel: Accept generated code" })

    vim.keymap.set("n", reject_key, function()
      M.reject()
    end, { buffer = bufnr, desc = "Scalpel: Reject generated code" })
  end

  vim.keymap.set("n", "[v", function()
    M.prev_version()
  end, { buffer = state.source_bufnr, desc = "Scalpel: Previous version" })

  vim.keymap.set("n", "]v", function()
    M.next_version()
  end, { buffer = state.source_bufnr, desc = "Scalpel: Next version" })

  vim.keymap.set("n", "[v", function()
    M.prev_version()
  end, { buffer = state.preview_bufnr, desc = "Scalpel: Previous version" })

  vim.keymap.set("n", "]v", function()
    M.next_version()
  end, { buffer = state.preview_bufnr, desc = "Scalpel: Next version" })
end

function M._update_preview_title()
  if not state.preview_bufnr or not vim.api.nvim_buf_is_valid(state.preview_bufnr) then
    return
  end
  local ver = state.versions[state.current_version_idx]
  local label = ver and ver.label or "?"
  local total = #state.versions
  vim.api.nvim_buf_set_name(state.preview_bufnr, string.format("[Scalpel %s/%s]", label, total))
end

function M._show_version(idx)
  if idx < 1 or idx > #state.versions then
    return
  end
  state.current_version_idx = idx
  local ver = state.versions[idx]
  state.generated_content = ver.content

  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", true)
  local lines = vim.split(ver.content, "\n", { plain = true })
  vim.api.nvim_buf_set_lines(state.preview_bufnr, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", false)

  M._update_preview_title()
  vim.notify(string.format("Scalpel: Showing %s (%d/%d)", ver.label, idx, #state.versions), vim.log.levels.INFO)
end

function M.prev_version()
  if not state.active then return end
  if state.current_version_idx > 1 then
    M._show_version(state.current_version_idx - 1)
  else
    vim.notify("Scalpel: Already at first version", vim.log.levels.INFO)
  end
end

function M.next_version()
  if not state.active then return end
  if state.current_version_idx < #state.versions then
    M._show_version(state.current_version_idx + 1)
  else
    vim.notify("Scalpel: Already at latest version", vim.log.levels.INFO)
  end
end

function M.add_version(content, label)
  if not content or content == "" then
    return
  end
  local ver_label = label or ("v" .. (#state.versions + 1))
  table.insert(state.versions, { content = content, label = ver_label })
  state.current_version_idx = #state.versions
  state.generated_content = content

  if state.preview_bufnr and vim.api.nvim_buf_is_valid(state.preview_bufnr) then
    vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", true)
    local lines = vim.split(content, "\n", { plain = true })
    vim.api.nvim_buf_set_lines(state.preview_bufnr, 0, -1, false, lines)
    vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", false)
    M._update_preview_title()
  end
end

function M._clear_keymaps()
  local config = require("ai-scalpel.config").get()
  local accept_key = config.diff.keymaps.accept
  local reject_key = config.diff.keymaps.reject

  for _, bufnr in ipairs({ state.source_bufnr, state.preview_bufnr }) do
    if vim.api.nvim_buf_is_valid(bufnr) then
      pcall(vim.keymap.del, "n", accept_key, { buffer = bufnr })
      pcall(vim.keymap.del, "n", reject_key, { buffer = bufnr })
      pcall(vim.keymap.del, "n", "[v", { buffer = bufnr })
      pcall(vim.keymap.del, "n", "]v", { buffer = bufnr })
    end
  end
end

function M.close_preview()
  if state.preview_winid and vim.api.nvim_win_is_valid(state.preview_winid) then
    vim.api.nvim_win_close(state.preview_winid, true)
  end
  if state.preview_bufnr and vim.api.nvim_buf_is_valid(state.preview_bufnr) then
    vim.api.nvim_buf_delete(state.preview_bufnr, { force = true })
  end

  M._clear_keymaps()

  state.active = false
  state.preview_bufnr = nil
  state.preview_winid = nil
  state.versions = {}
  state.current_version_idx = 0
end

function M.start_conversation(system_prompt, initial_prompt)
  state.conversation_history = {
    { role = "system", content = system_prompt },
    { role = "user", content = initial_prompt },
  }
  state.system_prompt = system_prompt
end

function M.continue_conversation(user_message)
  if not state.conversation_history then
    return nil
  end

  table.insert(state.conversation_history, { role = "user", content = user_message })
  return state.conversation_history
end

function M.get_conversation_history()
  return state.conversation_history
end

function M.get_insert_range()
  return state.insert_start_line, state.insert_end_line
end

function M.append_assistant_response(content)
  if state.conversation_history then
    table.insert(state.conversation_history, { role = "assistant", content = content })
  end
end

function M.accept()
  if not state.active then
    vim.notify("Scalpel: No active generation to accept.", vim.log.levels.WARN)
    return
  end

  local bufnr = state.source_bufnr
  if not vim.api.nvim_buf_is_valid(bufnr) then
    M.close_preview()
    return
  end

  local insert_line = state.insert_line or 1
  local new_lines = vim.split(state.generated_content, "\n", { plain = true })

  local was_modifiable = vim.api.nvim_buf_get_option(bufnr, "modifiable")
  vim.api.nvim_buf_set_option(bufnr, "modifiable", true)

  vim.cmd("undojoin")

  if state.insert_start_line and state.insert_end_line then
    vim.api.nvim_buf_set_lines(bufnr, state.insert_start_line, state.insert_end_line, false, new_lines)
  else
    vim.api.nvim_buf_set_lines(bufnr, insert_line, insert_line, false, new_lines)
  end

  state.insert_start_line = insert_line
  state.insert_end_line = insert_line + #new_lines

  vim.api.nvim_buf_set_option(bufnr, "modifiable", was_modifiable)

  M.close_preview()
  vim.notify("Scalpel: Code applied.", vim.log.levels.INFO)
end

function M.reject()
  if not state.active then
    vim.notify("Scalpel: No active generation to reject.", vim.log.levels.WARN)
    return
  end

  M.close_preview()
  vim.notify("Scalpel: Generation rejected.", vim.log.levels.INFO)
end

function M.update_preview(chunk)
  if not state.active or not state.preview_bufnr then
    return
  end

  state.generated_content = state.generated_content .. chunk

  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", true)
  local lines = vim.split(state.generated_content, "\n", { plain = true })
  vim.api.nvim_buf_set_lines(state.preview_bufnr, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(state.preview_bufnr, "modifiable", false)

  if state.preview_winid and vim.api.nvim_win_is_valid(state.preview_winid) then
    vim.api.nvim_win_set_cursor(state.preview_winid, { #lines, 0 })
  end
end

return M
