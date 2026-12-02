-- ⌘↑ / ⌘↓: 대화를 한 화면씩 위 / 아래로 스크롤한다. 대화 입력창에 커서가 있어도 된다.
-- 앱 기본 ⌘↑/⌘↓(맨 위/맨 아래로 이동)는 입력창에 커서가 있으면 안 되고 한 번에 끝까지 가서, 이걸로 대신한다.
-- 다른 입력칸(터미널, 이름 바꾸기 등)에서는 키를 앱에 그대로 넘긴다.

local open = require("claude-open")
local attr = open.attr

local PAGE = 0.85 -- 보이는 대화 높이의 85%씩: 앞 화면과 조금 겹쳐서 읽던 줄을 놓치지 않게

-- 스크롤할 분할의 입력창. 커서가 입력창에 있으면 그 분할, 아니면 포커스와 같은 세로줄에 있는 분할
local function target(ax)
  local foc = attr(ax, "AXFocusedUIElement")
  local role = foc and attr(foc, "AXRole")
  local inPrompt = role == "AXTextArea" and open.labelOf(foc) == "Prompt"
  if not inPrompt and (role == "AXTextArea" or role == "AXTextField" or role == "AXComboBox") then return nil end
  local fc = foc and open.center(foc)
  for _, p in ipairs(open.prompts(ax)) do
    if inPrompt and p.el == foc then return p end
    if not inPrompt and fc and fc.x >= p.f.x - 40 and fc.x <= p.f.x + p.f.w + 40 then return p end
  end
end

local function scroll(dir, pass)
  local _, ax = open.app()
  local p = ax and target(ax)
  local wf = p and open.frame(open.window(ax))
  if not wf then return pass() end
  -- 분할 머리줄 아래부터 입력창 위까지가 보이는 대화 영역
  local top, bottom = wf.y + 50, p.f.y - 40
  if bottom - top < 100 then return pass() end
  local pt = { x = p.x, y = (top + bottom) / 2 }
  local ev = hs.eventtap.event.newScrollEvent({ 0, dir * math.floor((bottom - top) * PAGE) }, {}, "pixel")
  ev:location(pt)
  -- 스크롤 신호는 포인터 아래로 가므로 포인터를 대화 영역에 잠깐 옮겼다가 되돌린다
  local saved = hs.mouse.absolutePosition()
  hs.mouse.absolutePosition(pt)
  ev:post()
  hs.timer.usleep(10000)
  hs.mouse.absolutePosition(saved)
end

local function up(pass) scroll(1, pass) end
local function down(pass) scroll(-1, pass) end

open.bindWhenFront({ "cmd" }, "up", up, up)
open.bindWhenFront({ "cmd" }, "down", down, down)
