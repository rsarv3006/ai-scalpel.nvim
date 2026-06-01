vim.api.nvim_create_user_command("ScalpelGenerate", function()
  require("ai-scalpel").generate()
end, { desc = "Generate code from function stub + description" })

vim.api.nvim_create_user_command("ScalpelMarkRelevant", function()
  require("ai-scalpel").mark_relevant()
end, { desc = "Mark current file as relevant context" })

vim.api.nvim_create_user_command("ScalpelUnmarkRelevant", function()
  require("ai-scalpel").unmark_relevant()
end, { desc = "Remove current file from relevant context" })

vim.api.nvim_create_user_command("ScalpelListRelevant", function()
  require("ai-scalpel").list_relevant()
end, { desc = "Show currently marked relevant files" })

vim.api.nvim_create_user_command("ScalpelAccept", function()
  require("ai-scalpel").accept()
end, { desc = "Accept the generated diff" })

vim.api.nvim_create_user_command("ScalpelReject", function()
  require("ai-scalpel").reject()
end, { desc = "Reject the generated diff" })

vim.api.nvim_create_user_command("ScalpelAbort", function()
  require("ai-scalpel").abort()
end, { desc = "Abort the current generation in progress" })

vim.api.nvim_create_user_command("ScalpelContinue", function()
  require("ai-scalpel").continue()
end, { desc = "Continue the conversation with a refinement prompt" })
