-- AstroNvim spec: registers the mappings and command for lua/ts_strip.lua
---@type LazySpec
return {
  "AstroNvim/astrocore",
  ---@type AstroCoreOpts
  opts = {
    commands = {
      TsStripCopy = {
        function(args)
          local ts_strip = require "ts_strip"
          if args.range > 0 then
            ts_strip.copy { line1 = args.line1, line2 = args.line2 }
          else
            ts_strip.copy()
          end
        end,
        range = true,
        desc = "Strip TS types and copy JS to clipboard",
      },
    },
    mappings = {
      n = {
        ["<Leader>lj"] = { function() require("ts_strip").copy() end, desc = "Copy buffer as JS" },
      },
      x = {
        ["<Leader>lj"] = { function() require("ts_strip").copy_selection() end, desc = "Copy selection as JS" },
      },
    },
  },
}
