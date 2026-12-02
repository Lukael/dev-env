-- ~/.hammerspoon/claude 를 이 폴더로 링크하고 ~/.hammerspoon/init.lua 에서 require("claude")
local dir = debug.getinfo(1, "S").source:match("^@(.*/)")
package.path = dir .. "?.lua;" .. package.path

require("claude-search-split")
require("claude-split-focus")
require("claude-scroll")
