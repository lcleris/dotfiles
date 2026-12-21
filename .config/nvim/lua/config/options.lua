-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- TypeScript server: `tsc`, TypeScript 7's built-in LSP (`tsc --lsp`, formerly
-- the `tsgo` preview). LazyVim's `lang.typescript` extra enables only the server
-- named here and disables every other one, vtsls included.
vim.g.lazyvim_ts_lsp = "tsc"
-- Linting/fixes are handled by oxc (oxlint); biome/eslint are disabled.
