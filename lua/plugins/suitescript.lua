return {
  {
    "AstroNvim/astrolsp",
    ---@type AstroLSPOpts
    opts = {
      mappings = {
        n = {
          -- this mapping will only be set in buffers with an LSP attached
          ["<Leader>s"] = {
            desc = "󰪶 SuiteScript",
          },
          ["<Leader>sw"] = {
            function() vim.cmd "noautocmd w" end,
            desc = "Write without side effects",
          },
          ["<Leader>sl"] = {
            function()
              local Terminal = require("toggleterm.terminal").Terminal
              local file = vim.fn.expand "%:p"
              local filename = vim.fn.expand "%:t"
              local escaped_file = vim.fn.shellescape(file)

              vim.notify("Linting " .. filename .. "...", vim.log.levels.INFO)

              local eslint = Terminal:new {
                cmd = "pnpm dlx eslint " .. escaped_file .. " --fix",
                direction = "float",
                close_on_exit = false,
                on_exit = function(term, _, exit_code, _)
                  if exit_code == 0 then
                    vim.notify("Lint passed: " .. filename, vim.log.levels.INFO)
                    term:close()
                  else
                    vim.notify("Lint failed: " .. filename, vim.log.levels.ERROR)
                    -- leave it open so you can read the errors
                  end
                end,
              }
              eslint:toggle()
            end,
            desc = "Run ESLint on current file",
          },
          ["<Leader>su"] = {
            function() vim.cmd 'TermExec direction=float cmd="pnpm ns:upload %:t"' end,
            desc = "Upload the current file to the NetSuite file cabinet",
          },
          ["<Leader>si"] = {
            function() vim.cmd 'TermExec direction=float cmd="pnpm ns:import %:t"' end,
            desc = "Import the current file from the NetSuite file cabinet",
          },
        },
      },
    },
  },
}
