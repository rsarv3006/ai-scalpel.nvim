local M = {}

local curl = require("plenary.curl")

local active_job = nil

function M._build_headers(api_key)
  local headers = {
    ["Content-Type"] = "application/json",
  }
  if api_key then
    headers["Authorization"] = "Bearer " .. api_key
  end
  return headers
end

function M._build_body(model, messages, streaming)
  local body = {
    model = model,
    messages = messages,
    temperature = 0.2,
    max_tokens = 4096,
  }
  if streaming then
    body.stream = true
  end
  return vim.json.encode(body)
end

function M._build_body_with_messages(model, messages, streaming)
  return M._build_body(model, messages, streaming)
end

function M.complete(opts, on_chunk, on_complete, on_error)
  local config = require("ai-scalpel.config").get()
  local api_key = require("ai-scalpel.config").resolve_api_key()

  local base_url = config.api.base_url:gsub("/+$", "")
  local url = base_url .. "/chat/completions"
  local streaming = config.api.streaming and on_chunk ~= nil

  local messages = {
    { role = "system", content = opts.system },
    { role = "user", content = opts.user },
  }

  local body = M._build_body(config.api.model, messages, streaming)
  local headers = M._build_headers(api_key)

  M._do_request(url, body, headers, streaming, on_chunk, on_complete, on_error)
end

function M.complete_with_body(body, on_chunk, on_complete, on_error)
  local config = require("ai-scalpel.config").get()
  local api_key = require("ai-scalpel.config").resolve_api_key()

  local base_url = config.api.base_url:gsub("/+$", "")
  local url = base_url .. "/chat/completions"
  local streaming = config.api.streaming and on_chunk ~= nil
  local headers = M._build_headers(api_key)

  M._do_request(url, body, headers, streaming, on_chunk, on_complete, on_error)
end

function M._do_request(url, body, headers, streaming, on_chunk, on_complete, on_error)
  local config = require("ai-scalpel.config").get()

  local header_args = {}
  for k, v in pairs(headers) do
    table.insert(header_args, "-H")
    table.insert(header_args, k .. ": " .. v)
  end

  if streaming then
    local accumulated = ""
    local completed = false
    local aborted = false

    active_job = curl.post(url, {
      body = body,
      headers = headers,
      stream = function(err, data, _)
        if aborted then
          return
        end

        if err then
          if not completed then
            completed = true
            active_job = nil
            on_error(err)
          end
          return
        end

        if not data or data == "" then
          return
        end

        for line in data:gmatch("[^\r\n]+") do
          if line:match("^data: ") then
            local payload = line:gsub("^data: ", "")
            if payload == "[DONE]" then
              if not completed then
                completed = true
                active_job = nil
                on_complete(accumulated)
              end
              return
            end

            local ok, parsed = pcall(vim.json.decode, payload)
            if ok and parsed and parsed.choices and parsed.choices[1] then
              local delta = parsed.choices[1].delta
              if delta and delta.content and delta.content ~= vim.NIL then
                local text = tostring(delta.content)
                accumulated = accumulated .. text
                on_chunk(text)
              end
            end
          end
        end
      end,
      timeout = config.api.timeout * 1000,
    })

    return active_job
  else
    local result = curl.post(url, {
      body = body,
      headers = headers,
      timeout = config.api.timeout * 1000,
    })

    if result.status >= 400 then
      on_error("API error: " .. result.status .. " " .. (result.body or ""))
      return
    end

    local ok, parsed = pcall(vim.json.decode, result.body)
    if not ok then
      on_error("Failed to parse API response: " .. tostring(result.body))
      return
    end

    if parsed.choices and parsed.choices[1] and parsed.choices[1].message then
      local content = parsed.choices[1].message.content
      on_complete(content)
    else
      on_error("Unexpected API response format")
    end
  end
end

function M.abort()
  if active_job then
    if active_job.shutdown then
      active_job:shutdown()
    end
    active_job = nil
    return true
  end
  return false
end

function M.is_active()
  return active_job ~= nil
end

return M
