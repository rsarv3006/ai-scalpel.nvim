# ai-scalpel.nvim

A precise, surgeon-like Neovim plugin for AI-assisted code generation. Not a dumb autocomplete, not a full agentic loop — a controlled diff/preview workflow where you describe what you want and accept or reject the result.

## Quickstart

1. **Install** the plugin and `plenary.nvim` via your package manager
2. **Configure** with your API endpoint:

```lua
require("ai-scalpel").setup({
  api = {
    base_url = "http://localhost:11434/v1",
    model = "qwen2.5-coder",
  },
})
```

3. **Write a comment** describing what you want:

```python
def fetch_user_data(user_id):
    # Fetch user from database by ID, return a dict with name, email, and created_at.
    # Handle the case where user doesn't exist by raising UserNotFoundError.
    # Use the existing db.get_connection() from db.py (already marked as relevant).
    pass
```

4. **Run** `:ScalpelGenerate` — the comment is picked up automatically, code streams into a preview panel
5. **Accept** with `<leader>sa` or **reject** with `<leader>sr`

That's it. Write comment → generate → accept/reject.

## Philosophy

```
scalpel /ˈskalpəl/ — a small, sharp knife used in surgery.
```

Most AI coding tools are either:
- **Too dumb**: single-line completions that can't see the bigger picture
- **Too aggressive**: full agentic flows that rewrite your codebase without asking

ai-scalpel sits in between. You write a function stub, describe what it should do and what it connects to, review a diff, and accept or reject. You stay in control.

## Goals

- **OpenAI-compatible backend**: Works with Ollama, llama.cpp, OpenAI, or any OpenAI-compatible API
- **Diff/preview workflow**: Generated code shown as a diff you can accept or reject
- **Rich context**: Current file + LSP diagnostics + treesitter symbols + manually marked relevant files
- **Non-blocking with streaming**: LLM calls run async with streaming tokens so you see output as it's generated
- **Minimal dependencies**: Uses Neovim's built-in LSP and treesitter APIs, plenary.nvim for async/curl
- **Out-of-the-way input**: Description captured from existing comments (docstrings) when available, popup only when needed

## Requirements

- Neovim 0.10+ (LSP and treesitter built-in)
- An OpenAI-compatible API endpoint (Ollama, llama.cpp, OpenAI, etc.)
- Treesitter parsers installed for your languages (via nvim-treesitter)

## Dependencies

| Dependency | Purpose |
|------------|---------|
| plenary.nvim | Async HTTP client (curl wrapper), job control |
| nvim-treesitter | Treesitter parsers (user must install parsers for their languages) |

Neovim's built-in LSP and treesitter APIs are used directly — no other external tools.

## Input Workflow

When you run `:ScalpelGenerate`:

1. **Comment detection**: If the cursor is on or adjacent to a comment/docstring, that text is used as the description
2. **Fallback popup**: If no comment is found, a small popup prompts for the description
3. **Context assembly**: Current file, LSP diagnostics, treesitter symbols, and marked relevant files are collected
4. **Streaming generation**: The LLM response streams in real-time into a diff preview buffer
5. **Accept or reject**: Review the diff, accept to apply, reject to discard

This keeps you in the flow — write a docstring describing what you want, hit the command, done.

## Error Handling

| Scenario | Behavior |
|----------|----------|
| API unreachable | Non-blocking notification with retry suggestion |
| Invalid API key | Notification with link to config |
| Rate limit / 429 | Notification with backoff time, response preserved |
| Timeout | Notification, partial response shown if available |
| Empty response | Notification suggesting prompt/context adjustment |
| Treesitter parser missing | Graceful fallback — context collected without TS symbols |

All errors are non-blocking — you can keep editing while errors are displayed.

## Security & Privacy

- **API key**: Supports config value, environment variable (`SCALPEL_API_KEY`), or external credential helper. Env var takes precedence over config.
- **Code transmission**: Code from your files is sent to the configured API endpoint. Only the current file, marked relevant files, and context metadata are transmitted.
- **No telemetry**: No data is collected or sent anywhere except the configured API endpoint.
- **Local-first**: Designed to work with local models (Ollama, llama.cpp) so code never leaves your machine.

## Undo Safety

Accepting a diff is wrapped in a single undo block (`vim.u` / `vim.cmd.undojoin`). One `u` undoes the entire generated change, not line by line.

## System Prompt Customization

The system prompt can be overridden in config. Default prompt instructs the model to:
- Generate idiomatic code for the detected language
- Respect existing code style and conventions
- Use types/signatures from the context provided
- Only generate the function body or function as requested, not surrounding boilerplate

```lua
require("ai-scalpel").setup({
  prompt = {
    system = "Your custom system prompt here",
  },
})
```

## Installation

### lazy.nvim

```lua
{
  "ai-scalpel.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  config = function()
    require("ai-scalpel").setup({
      api = {
        base_url = "http://localhost:11434/v1",
        model = "qwen2.5-coder",
      },
    })
  end,
}
```

### packer.nvim

```lua
use({
  "ai-scalpel.nvim",
  requires = { "nvim-lua/plenary.nvim" },
  config = function()
    require("ai-scalpel").setup({})
  end,
})
```

## Local Development

No need to push to GitHub during development. Point your plugin manager at the local directory:

**lazy.nvim:**
```lua
{
  dir = "/path/to/ai-scalpel.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  config = function()
    require("ai-scalpel").setup({
      api = {
        base_url = "http://localhost:11434/v1",
        model = "qwen2.5-coder",
      },
    })
  end,
}
```

**packer.nvim:**
```lua
use({
  "/path/to/ai-scalpel.nvim",
  requires = { "nvim-lua/plenary.nvim" },
  config = function()
    require("ai-scalpel").setup({})
  end,
})
```

Then `:Lazy sync` (or `:PackerSync`), restart Neovim, and you're testing against your local files. Edit a Lua file, `:source` it, test again. No git push needed until you're happy.

## Architecture

```
┌─────────────────────────────────────────────────┐
│                   User Input                     │
│  (function stub + description + target hooks)    │
└───────────────────────┬─────────────────────────┘
                        │
┌───────────────────────▼─────────────────────────┐
│               Context Collector                  │
│  ┌──────────┐ ┌──────────┐ ┌──────────────────┐ │
│  │ Current  │ │ LSP      │ │ Treesitter       │ │
│  │ File     │ │ Diags    │ │ Symbols          │ │
│  └──────────┘ └──────────┘ └──────────────────┘ │
│  ┌──────────────────────────────────────────┐   │
│  │ Marked Relevant Files (session-based)    │   │
│  └──────────────────────────────────────────┘   │
└───────────────────────┬─────────────────────────┘
                        │
┌───────────────────────▼─────────────────────────┐
│              Prompt Builder                      │
│  (system prompt + context + user description)    │
└───────────────────────┬─────────────────────────┘
                        │
┌───────────────────────▼─────────────────────────┐
│            OpenAI-compatible API                 │
│  (async, non-blocking, configurable endpoint)    │
└───────────────────────┬─────────────────────────┘
                        │
┌───────────────────────▼─────────────────────────┐
│              Diff Preview                        │
│  (accept / reject / edit before accept)          │
└─────────────────────────────────────────────────┘
```

## Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| LLM backend | OpenAI-compatible | Works with Ollama, llama.cpp, OpenAI, vLLM, etc. |
| Treesitter | Built-in nvim-treesitter | No external dependency, already ships with Neovim |
| Async model | Non-blocking (plenary + libuv) | Keep editing while LLM generates |
| Streaming | SSE streaming | See output as it's generated, faster feedback |
| Context scope | Current file + LSP diags + marked files | Focused, not project-wide spray |
| Relevant files | Session-based | No dotfile clutter, fresh context per session |
| Diff format | Inline preview buffer | Familiar nvim diff experience |
| Config | Lua table | Standard Neovim plugin pattern |
| Input method | Comment-first, popup fallback | Out of the way, stays in flow |
| Error handling | Non-blocking notifications | Never interrupt editing |
| API key | Config → env var → credential helper | Security-conscious defaults |
| Undo | Single undo block per accept | One `u` undoes entire change |
| System prompt | Customizable with sensible default | Flexibility without requiring config |

## Planned Commands

| Command | Description |
|---------|-------------|
| `:ScalpelGenerate` | Generate code from function stub + description prompt |
| `:ScalpelMarkRelevant` | Mark current file as relevant context for next generation |
| `:ScalpelUnmarkRelevant` | Remove current file from relevant context |
| `:ScalpelListRelevant` | Show currently marked relevant files |
| `:ScalpelAccept` | Accept the generated diff |
| `:ScalpelReject` | Reject the generated diff |

## Planned Configuration

```lua
require("ai-scalpel").setup({
  api = {
    base_url = "http://localhost:11434/v1", -- Ollama default
    api_key = "ollama",                     -- or env: SCALPEL_API_KEY
    model = "qwen2.5-coder",                -- model to use
    timeout = 60,                           -- seconds
    streaming = true,                       -- enable SSE streaming
  },
  context = {
    max_file_lines = 500,                   -- truncate long files
    include_diagnostics = true,             -- include LSP diagnostics
    include_treesitter = true,              -- include TS symbols
  },
  prompt = {
    system = nil,                           -- nil = use default, string = custom
  },
  diff = {
    layout = "vertical",                    -- vertical | horizontal
    keymaps = {
      accept = "<leader>sa",
      reject = "<leader>sr",
    },
  },
})
```

## Status

Implementation complete. Ready for testing.
