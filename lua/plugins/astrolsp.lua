---@diagnostic disable: missing-fields
-- AstroLSP allows you to customize the features in AstroNvim's LSP configuration engine
-- Configuration documentation can be found with `:h astrolsp`

return {
  "AstroNvim/astrolsp",
  ---@type AstroLSPOpts
  opts = {
    config = {
      vtsls = {
        settings = {
          typescript = {
            format = {
              enable = false,
            },
            tsserver = {
              maxTsServerMemory = 8192,
              nodePath = "node",
            },
          },
        },
      },
      taplo = {
        settings = {
          --  Workaround for nonsense of being nonfunctional outside git directories
          -- (https://github.com/helix-editor/helix/issues/3897#issuecomment-2361674437)
          root_dir = { ".git", "*.toml" },
        },
      },
    },
    mappings = {
      n = {
        -- this mapping will only be set in buffers with an LSP attached
        ["<Leader>lp"] = {
          function() vim.cmd "lsp restart" end,
          desc = "Restart LSP",
        },
      },
    },
  },
}
