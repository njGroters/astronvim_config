-- ts_strip.lua
-- Strip TypeScript types from the current buffer (or a visual selection)
-- and copy the resulting JavaScript to the system clipboard.
--
-- Backends (auto-detected, in this order):
--   1. esbuild from the project's node_modules/.bin (walks upward from the file)
--   2. esbuild on your $PATH
--   3. Node's built-in `module.stripTypeScriptTypes` (Node >= 22.13, no deps)
--
-- Requires Neovim >= 0.10 (vim.system).

local M = {}

M.config = {
  -- "esbuild" | "node" | nil (nil = auto-detect)
  backend = nil,
  -- Comment out import/export syntax so the result pastes straight into a
  -- browser console (which doesn't accept ES module syntax).
  strip_modules = true,
  -- Command that receives the JS on stdin.
  clipboard_cmd = { "pbcopy" },
}

function M.setup(opts) M.config = vim.tbl_deep_extend("force", M.config, opts or {}) end

local NODE_SCRIPT = [[
const { stripTypeScriptTypes } = require("node:module");
let src = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (d) => (src += d));
process.stdin.on("end", () => {
  let out;
  try {
    // "transform" also handles enums, namespaces and parameter properties.
    try { out = stripTypeScriptTypes(src, { mode: "transform" }); }
    catch (e) {
      if (e && e.code === "ERR_INVALID_TYPESCRIPT_SYNTAX") throw e;
      out = stripTypeScriptTypes(src, { mode: "strip" });
    }
  } catch (e) {
    process.stderr.write(String((e && e.message) || e));
    process.exit(1);
  }
  process.stdout.write(out);
});
]]

local function notify(msg, level) vim.notify(msg, level or vim.log.levels.INFO, { title = "TS → JS" }) end

local function find_esbuild(start)
  local dirs = vim.fs.find("node_modules", { upward = true, type = "directory", path = start, limit = math.huge })
  for _, dir in ipairs(dirs) do
    local bin = dir .. "/.bin/esbuild"
    if vim.fn.executable(bin) == 1 then return bin end
  end
  if vim.fn.executable "esbuild" == 1 then return "esbuild" end
end

local function build_cmd(ft, start)
  local tsx = ft == "typescriptreact"
  local backend = M.config.backend

  if backend ~= "node" then
    local esbuild = find_esbuild(start)
    if esbuild then
      return { esbuild, "--loader=" .. (tsx and "tsx" or "ts"), "--target=esnext", "--log-level=error" }
    end
    if backend == "esbuild" then return nil, "esbuild not found (checked node_modules/.bin and $PATH)" end
  end

  if tsx then return nil, "TSX needs esbuild (npm i -D esbuild, or install it globally)" end
  if vim.fn.executable "node" == 0 then return nil, "Neither esbuild nor node was found" end
  return { "node", "--no-warnings", "-e", NODE_SCRIPT }
end

-- Turn ES module syntax into something a browser console will accept.
local function strip_modules(code)
  local s = "\n" .. code
  local function comment(indent, stmt) return indent .. "// " .. (stmt:gsub("%s*\n%s*", " ")) end

  -- import "./side-effect";
  s = s:gsub("(\n[ \t]*)(import[ \t]*[\"'][^\"'\n]*[\"'][ \t]*;?)", comment)
  -- import x, { a, b } from "./mod";   (multi-line OK)
  s = s:gsub("(\n[ \t]*)(import[%s{*][^;]-from[ \t]*[\"'][^\"'\n]*[\"'][ \t]*;?)", comment)
  -- export * from "./mod";  /  export * as ns from "./mod";
  s = s:gsub("(\n[ \t]*)(export[ \t]*%*[^;\n]-from[ \t]*[\"'][^\"'\n]*[\"'][ \t]*;?)", comment)
  -- export { a, b };  /  export { a } from "./mod";
  s = s:gsub("(\n[ \t]*)(export[ \t]*{[^}]*}[^;\n]*;?)", comment)
  -- export default function foo / async function foo / class Foo  -> keep the name
  for _, kw in ipairs { "async%s+function[%s%*]+", "function[%s%*]+", "class%s+" } do
    s = s:gsub("(\n[ \t]*)export[ \t]+default[ \t]+(" .. kw .. "[%a_$])", "%1%2")
  end
  -- export default <anything else>  -> var _default = ...
  s = s:gsub("(\n[ \t]*)export[ \t]+default[ \t]+", "%1var _default = ")
  -- export const / let / var / function / class / async function
  s = s:gsub("(\n[ \t]*)export[ \t]+", "%1")

  return s:sub(2)
end

local function copy_to_clipboard(js)
  local ok, err = pcall(vim.system, M.config.clipboard_cmd, { stdin = js }, function(res)
    vim.schedule(function()
      if res.code == 0 then
        local _, n = js:gsub("\n", "")
        notify(("Copied %d lines of JS to the clipboard"):format(n))
      else
        notify("Clipboard command failed: " .. (res.stderr or ""), vim.log.levels.ERROR)
      end
    end)
  end)
  if not ok then notify("Could not run " .. M.config.clipboard_cmd[1] .. ": " .. err, vim.log.levels.ERROR) end
end

--- Strip types and copy. opts = { line1 = n, line2 = n } for a range; whole buffer otherwise.
function M.copy(opts)
  opts = opts or {}
  local buf = vim.api.nvim_get_current_buf()
  local ft = vim.bo[buf].filetype
  if ft ~= "typescript" and ft ~= "typescriptreact" then
    return notify("Not a TypeScript buffer (filetype: " .. ft .. ")", vim.log.levels.WARN)
  end

  -- Read the buffer, not the file on disk, so unsaved edits are included.
  local lines = vim.api.nvim_buf_get_lines(buf, (opts.line1 or 1) - 1, opts.line2 or -1, false)
  local src = table.concat(lines, "\n") .. "\n"

  local name = vim.api.nvim_buf_get_name(buf)
  local start = name ~= "" and vim.fs.dirname(name) or vim.uv.cwd()
  local cmd, err = build_cmd(ft, start)
  if not cmd then return notify(err, vim.log.levels.ERROR) end

  vim.system(cmd, { stdin = src, text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        return notify("Type-strip failed:\n" .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
      end
      local js = res.stdout or ""
      if M.config.strip_modules then js = strip_modules(js) end
      copy_to_clipboard(js)
    end)
  end)
end

--- For visual-mode mappings: copy only the selected lines.
function M.copy_selection()
  local s, e = vim.fn.line "v", vim.fn.line "."
  if s > e then
    s, e = e, s
  end
  vim.api.nvim_feedkeys(vim.keycode "<Esc>", "nx", false)
  M.copy { line1 = s, line2 = e }
end

M._strip_modules = strip_modules -- exposed for testing

return M
