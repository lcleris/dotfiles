-- Latency-oriented LSP tuning. The TS server (`tsc`) is picked in
-- `config/options.lua`; `plugins/tsc.lua` holds its code-action keymaps.
return {
  "neovim/nvim-lspconfig",
  opts = {
    -- Every `textDocument/didChange` otherwise triggers a `textDocument/inlayHint`
    -- refresh for the visible range, on top of diagnostics. `<leader>uh`
    -- toggles them back on per buffer.
    inlay_hints = { enabled = false },

    servers = {
      oxlint = {
        settings = {
          -- Shrink tsgolint's footprint in the editing loop.
          --
          -- A project whose oxlint config enables type-aware linting (ours sets
          -- both `typeAware` and `typeCheck`) makes the oxlint LSP spawn
          -- tsgolint, which builds its own type-checked TS program on top of
          -- tsc's ~1.5GB. With `typeCheck` it is largely re-deriving type
          -- errors tsc already reports.
          --
          -- MEASURED on vertuo-front (2597 TS files), peak RSS of the tsgolint
          -- processes belonging to one nvim, sampled while opening a buffer:
          --   without this setting : 2270 / 2044 MB
          --   with this setting    : 1312 / 1275 / 1284 MB
          -- So this saves ~870MB per nvim instance but does NOT eliminate
          -- tsgolint: oxlint still reads typeAware/typeCheck from the project's
          -- own oxlint.config.ts. The docs' claim that editor settings take
          -- precedence over project config holds only partially on this path.
          -- Fully removing tsgolint needs `typeCheck: true` dropped from the
          -- shared oxlint.config.ts, which is a team/CI decision.
          --
          -- `--threads` is not an alternative: tsgolint shares one type checker
          -- across workers, so capping it 10 -> 2 only moved peak 4.2GB -> 3.8GB.
          typeAware = false,
        },
      },
    },
  },
}
