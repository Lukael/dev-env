-- 분할 보기에서 ⌃⇥ → 오른쪽 분할, ⌃⇧⇥ → 왼쪽 분할로 포커스 이동 (끝에서는 반대쪽 끝으로)
-- 분할이 없으면 키를 앱에 넘겨 원래대로 세션을 전환한다.

local open = require("claude-open")
local attr = open.attr

-- 각 분할의 입력창, 왼쪽(위)부터
local function prompts(ax)
  local list = {}
  open.walk(open.window(ax), function(el)
    if attr(el, "AXRole") == "AXTextArea" and open.labelOf(el) == "Prompt" then
      local c = open.center(el)
      if c then list[#list + 1] = { el = el, x = c.x, y = c.y } end
      return "skip"
    end
  end, { maxNodes = 5000 })
  table.sort(list, function(a, b) return a.x < b.x or (a.x == b.x and a.y < b.y) end)
  return list
end

local function move(step, pass)
  local _, ax = open.app()
  local list = ax and prompts(ax) or {}
  if #list < 2 then return pass() end
  -- 지금 포커스가 있는 요소와 가장 가까운 입력창 = 지금 분할
  local fc = open.center(attr(ax, "AXFocusedUIElement") or ax)
  local cur, best = 1, math.huge
  for i, p in ipairs(list) do
    local d = fc and math.abs(p.x - fc.x) + math.abs(p.y - fc.y) or 0
    if d < best then cur, best = i, d end
  end
  -- 입력창에 AX 포커스를 주면 앱도 그 분할을 포커스된 분할로 바꾼다
  list[(cur - 1 + step) % #list + 1].el:setAttributeValue("AXFocused", true)
end

open.bindWhenFront({ "ctrl" }, "tab", function(pass) move(1, pass) end)
open.bindWhenFront({ "ctrl", "shift" }, "tab", function(pass) move(-1, pass) end)
