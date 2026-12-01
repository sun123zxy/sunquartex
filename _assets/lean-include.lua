-- Modified from https://github.com/gleachkr/lean.lua
-- and https://github.com/mcanouil/quarto-external/

local lpeg = require("lpeg")

local doc_prefix = (lpeg.P("-") * -lpeg.P("/")) + lpeg.P("!")
local commentstart = lpeg.P("/-")
local commentend = lpeg.P("-/")
local newline = lpeg.P("\r\n") + lpeg.S("\r\n")
local line_comment = lpeg.P("--") * (1 - newline) ^ 0
local char_lit = lpeg.P("'") * (lpeg.P("\\") * lpeg.P(1) + lpeg.P('"')) * lpeg.P("'")
local string_lit = lpeg.P('"') * (lpeg.P("\\") * lpeg.P(1) + (1 - lpeg.S('"\\'))) ^ 0 * lpeg.P('"')

local function handle_comment(_prefix, raw)
    return table.unpack(quarto.utils.string_to_blocks(raw))
end

local function handle_code(raw)
    if raw:find("^[%s%c]+$") then return -1 end

    -- If the block ends with "-/\n" or -/  \n", we strip that whitespace
    --
    -- Whitespace is otherwise preserved
    --
    raw = raw:match("^[ \t]*\n(.*)$") or raw

    -- Strip leading and trailing empty lines (including lines with only spaces/tabs)
    raw = raw:gsub("^[ \t]*\n", ""):gsub("\n[ \t]*$", "")

    return pandoc.CodeBlock(raw, {class = "lean"})
end

local theGrammar = {
    "output",
    output = lpeg.Ct((lpeg.V "comment" + lpeg.V "block") ^ 0) * -1,
    nested_comment = commentstart * lpeg.V "comment_body" * commentend,
    comment_body = (lpeg.V "nested_comment" + (1 - commentstart - commentend)) ^ 0,
    comment_match = commentstart * (doc_prefix ^ -1) * lpeg.V "comment_body" * commentend,
    comment = commentstart * lpeg.C(doc_prefix ^ -1) * lpeg.C(lpeg.V "comment_body") * commentend / handle_comment,
    block_item = line_comment + char_lit + string_lit + (1 - commentstart) + (-lpeg.V "comment_match" * commentstart),
    block = lpeg.C(lpeg.V "block_item" ^ 1) / handle_code
}

local G = lpeg.P(theGrammar)

return {
  ['lean-include'] = function (args, kwargs, meta, raw_args, context)
    if not args[1] then
      quarto.log.error("lean-include requires a file path or URL argument.")
      return pandoc.Null()
    end

    local url = pandoc.utils.stringify(args[1])
    if url == "" then
      quarto.log.error("lean-include requires a non-empty file path or URL argument.")
      return pandoc.Null()
    end

    local ok, mt, contents = pcall(pandoc.mediabag.fetch, url)
    if not ok or not contents then
      quarto.log.error("Could not open file '" .. url .. "'. Please check the URL or path.")
      return pandoc.Null()
    end

    contents = contents:gsub("\r\n", "\n"):gsub("\r", "\n")

    local blocks = lpeg.match(G, contents)
    if not blocks then
      quarto.log.error("Could not parse Lean file '" .. url .. "'.")
      return pandoc.Null()
    end

    local lst = pandoc.Blocks({})
    for _, v in ipairs(blocks) do
      if v ~= -1 then
        lst:insert(v)
      end
    end
    return lst
  end
}
