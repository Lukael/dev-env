-- Claude 데스크톱 앱 AX 공용 헬퍼 + 세션 열기 (일반 / 분할 보기 / 새 창)
-- open.session(el, "normal"|"split"|"window")
-- open.byName(name, mode, texts)  -- 사이드바에서 이름으로 찾아 열기
-- open.bindWhenFront(mods, key, fn, repeatFn)  -- Claude가 앞에 있을 때만 켜지는 단축키

local M = {}
M.bundleID = "com.anthropic.claudefordesktop"

local MODS = { split = { "alt" }, window = { "cmd" } }

-- 앱이 AX 질의에 답하지 않으면 기본 6초씩 멈춘다. 시스템 전체 요소에 걸면 모든 질의의 기본값이 됨
hs.axuielement.systemWideElement():setTimeout(1)
-- 키를 앱에 넘길 때와 앱을 전환할 때마다 켜짐/꺼짐 로그가 콘솔에 쌓이지 않게
hs.hotkey.setLogLevel("warning")

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function M.attr(el, name)
  if not el then return nil end
  local ok, v = pcall(el.attributeValue, el, name)
  if ok then return v end
end

-- 깊이 우선 순회. visit가 true를 반환하면 중단, "skip"이면 하위 생략
function M.walk(root, visit, opts)
  opts = opts or {}
  local maxDepth, budget = opts.maxDepth or 40, opts.maxNodes or 5000
  local function go(el, depth)
    budget = budget - 1
    if budget < 0 then return true end
    local r = visit(el, depth)
    if r == true then return true end
    if r == "skip" or depth >= maxDepth then return false end
    for _, c in ipairs(M.attr(el, "AXChildren") or {}) do
      if go(c, depth + 1) then return true end
    end
  end
  go(root, 0)
end

-- 요소 자신과 하위 AXStaticText의 글자 조각들
function M.texts(el)
  local parts = {}
  M.walk(el, function(c)
    if M.attr(c, "AXRole") == "AXStaticText" then
      local v = M.attr(c, "AXValue")
      if type(v) == "string" and trim(v) ~= "" then parts[#parts + 1] = trim(v) end
    end
  end, { maxDepth = 6, maxNodes = 200 })
  return parts
end

-- 요소 자체 이름. deep=true면 이름이 없을 때 하위 텍스트를 이어 붙임
function M.labelOf(el, deep)
  for _, a in ipairs({ "AXTitle", "AXDescription", "AXValue" }) do
    local v = M.attr(el, a)
    if type(v) == "string" and trim(v) ~= "" then return trim(v) end
  end
  if deep then
    local parts = M.texts(el)
    if #parts > 0 then return table.concat(parts, " ") end
  end
end

function M.app()
  local app = hs.application.get(M.bundleID)
  if not app then return nil end
  local ax = hs.axuielement.applicationElement(app)
  -- Electron은 이 값을 켜야 웹 콘텐츠 AX 트리를 만든다. 처음 켠 직후엔 트리가 비어 있을 수 있음
  if ax then pcall(ax.setAttributeValue, ax, "AXManualAccessibility", true) end
  return app, ax
end

function M.window(ax)
  return M.attr(ax, "AXFocusedWindow") or M.attr(ax, "AXMainWindow")
end

-- AXFrame 대신 표준 속성 AXPosition/AXSize로 계산 (Chromium이 AXFrame을 안 줄 수 있음)
function M.frame(el)
  local p, s = M.attr(el, "AXPosition"), M.attr(el, "AXSize")
  if p and s then return { x = p.x, y = p.y, w = s.w, h = s.h } end
end

function M.center(el)
  local f = M.frame(el)
  if f then return { x = f.x + f.w / 2, y = f.y + f.h / 2 } end
end

-- 각 분할의 대화 입력창, 왼쪽(위)부터. { el, f = 프레임, x, y = 중심 }
function M.prompts(ax)
  local list = {}
  M.walk(M.window(ax), function(el)
    if M.attr(el, "AXRole") == "AXTextArea" and M.labelOf(el) == "Prompt" then
      local f = M.frame(el)
      if f then list[#list + 1] = { el = el, f = f, x = f.x + f.w / 2, y = f.y + f.h / 2 } end
      return "skip"
    end
  end, { maxNodes = 5000 })
  table.sort(list, function(a, b) return a.x < b.x or (a.x == b.x and a.y < b.y) end)
  return list
end

-- 창의 사이드바 영역(AXGroup "Sidebar" 랜드마크). 사이드바 안만 훑으면 분할이 많아도 빠르다
-- (분할 5개에서 실측: 창 왼쪽 45% 1541개 노드 102ms → 사이드바 안 11개 노드 1ms)
function M.sidebar(win)
  local sb
  M.walk(win, function(el)
    if M.attr(el, "AXSubrole") == "AXLandmarkComplementary" and M.labelOf(el) == "Sidebar" then sb = el return true end
  end, { maxNodes = 300 })
  return sb
end

-- cond()가 값을 줄 때까지 최대 timeout초 기다린다. 앱이 다시 그리는 시간이 그때그때 달라 고정 대기 대신 쓴다
function M.waitFor(cond, timeout)
  local deadline = hs.timer.secondsSinceEpoch() + timeout
  while true do
    local v = cond()
    if v or hs.timer.secondsSinceEpoch() >= deadline then return v end
    hs.timer.usleep(20000)
  end
end

function M.describe(el)
  if not el then return "nil" end
  local f = M.frame(el) or {}
  return string.format("%s/%s %q @%.0f,%.0f %.0fx%.0f sel=%s actions=%s",
    tostring(M.attr(el, "AXRole")), tostring(M.attr(el, "AXSubrole")), M.labelOf(el, true) or "",
    f.x or -1, f.y or -1, f.w or -1, f.h or -1,
    tostring(M.attr(el, "AXSelected")), table.concat(el:actionNames() or {}, ","))
end

-- 좌표의 최상단 요소가 el 자신이거나 el의 자손이면 클릭해도 el에 닿는다
local function hitsElement(el, pt)
  local hit = hs.axuielement.systemElementAtPosition(pt.x, pt.y)
  for _ = 1, 12 do
    if not hit then return false end
    if hit == el then return true end
    hit = M.attr(hit, "AXParent")
  end
  return false
end

-- 사이드바 스크롤 밖이면 AXScrollToVisible로 끌어온 뒤 다시 확인
local function reveal(el)
  local function visible()
    local pt = M.center(el)
    return pt and hitsElement(el, pt) and pt
  end
  -- 방금 펼친 사이드바는 아직 들어오는 중일 수 있어 잠깐 기다려 본다(실측: 목록이 뜬 뒤 0.03초쯤)
  local pt = M.waitFor(visible, 0.2)
  if pt then return pt end
  -- actionNames에 없어도 Chromium이 받아 주는 경우가 있어 그냥 시도
  el:performAction("AXScrollToVisible")
  pt = M.waitFor(visible, 0.5)
  if pt then return pt end
  -- shortcut: 가상화된 목록(화면 밖 항목이 AX 트리에 없음)은 못 찾음, 그런 경우 휠로 사이드바를 훑는 루프 추가
end

-- AXPress는 수정키를 못 실어서, ⌥/⌘를 누른 실제 클릭을 보내고 포인터를 원위치
local function click(pt, mods)
  local saved = hs.mouse.absolutePosition()
  local types, props = hs.eventtap.event.types, hs.eventtap.event.properties
  for _, t in ipairs({ types.leftMouseDown, types.leftMouseUp }) do
    local ev = hs.eventtap.event.newMouseEvent(t, pt, mods)
    ev:setProperty(props.mouseEventClickState, 1)
    ev:post()
    hs.timer.usleep(30000)
  end
  hs.mouse.absolutePosition(saved)
end

function M.session(el, mode)
  mode = mode or "normal"
  if mode == "normal" and hs.fnutils.contains(el:actionNames() or {}, "AXPress") then
    el:performAction("AXPress")
    return true
  end
  local pt = reveal(el)
  if not pt then
    hs.alert.show("Claude: 세션이 화면에 보이지 않아 클릭하지 않음")
    return false
  end
  click(pt, MODS[mode] or {})
  return true
end

-- 사이드바 세션 라벨 l이 검색 결과(name = 결과 전체 라벨, texts = 결과의 글자 조각)와 맞는 정도.
-- 정확히 일치 = math.huge, 그 외에는 겹친 글자 길이(긴 쪽 우선), 안 맞으면 0
function M.matchScore(l, name, texts)
  if l == name then return math.huge end
  local best = 0
  -- 사이드바 라벨은 "제목 Running"처럼 상태가 뒤에 붙는다
  for _, t in ipairs({ name, table.unpack(texts or {}) }) do
    if #t > best and (l == t or l:sub(1, #t + 1) == t .. " ") then best = #t end
  end
  -- 검색 결과 라벨은 제목 뒤에 부가 텍스트가 붙을 수 있다
  if #l > best and #l >= 3 and name:find(l, 1, true) then best = #l end
  return best
end

-- root: 훑을 곳(M.sidebar). 없으면 창 전체의 왼쪽 45%를 훑는다(분할이 많으면 느림)
function M.findInSidebar(ax, name, texts, root)
  local win = M.window(ax)
  local wf = win and M.frame(win)
  if not wf then return nil end
  local limitX = wf.x + wf.w * 0.45 -- shortcut: 사이드바 영역을 못 찾았을 때만 쓰는 가정, 사이드바를 오른쪽에 두면 수정
  local best, bestScore = nil, 0
  M.walk(root or win, function(el)
    local f = M.frame(el)
    if f and f.x > limitX then return "skip" end
    -- 사이드바에서 세션은 AXLink, 프로젝트 그룹은 AXButton이다. 그룹 이름과 섞이지 않게 링크만 본다
    if M.attr(el, "AXRole") ~= "AXLink" then return end
    local l = M.labelOf(el)
    local s = l and M.matchScore(l, name, texts) or 0
    if s > bestScore then best, bestScore = el, s end
    if s == math.huge then return true end
    return "skip"
  end, { maxNodes = 8000 })
  return best
end

-- 접힌 프로젝트 그룹. 이름이 검색 결과 글자 조각(프로젝트명)과 맞는 그룹만, 없으면 전부
local function collapsedGroups(ax, texts, root)
  local win = M.window(ax)
  local wf = win and M.frame(win)
  if not wf then return {} end
  local all, matched = {}, {}
  M.walk(root or win, function(el)
    local f = M.frame(el)
    if f and f.x > wf.x + wf.w * 0.45 then return "skip" end
    if M.attr(el, "AXRole") ~= "AXButton" or M.attr(el, "AXExpanded") ~= false then return end
    -- Chromium은 거의 모든 버튼에 AXExpanded=false를 붙인다. 그룹 헤더는 AXHeading 안의 버튼뿐
    if M.attr(M.attr(el, "AXParent"), "AXRole") ~= "AXHeading" then return "skip" end
    all[#all + 1] = el
    local l = M.labelOf(el) or ""
    for _, t in ipairs(texts or {}) do
      -- 그룹 라벨은 "Lensless-UV · work2 SSH"처럼 프로젝트명 뒤에 호스트가 붙는다
      if l == t or l:sub(1, #t + 1) == t .. " " then matched[#matched + 1] = el break end
    end
    return "skip"
  end, { maxNodes = 8000 })
  return #matched > 0 and matched or all
end

-- 사이드바 머리줄의 펼치기/접기 버튼("Show sidebar" / "Hide sidebar")
local function sidebarButton(root, label)
  local btn
  M.walk(root, function(el)
    if M.attr(el, "AXRole") == "AXButton" and M.labelOf(el) == label then btn = el return true end
  end, { maxNodes = 3000 })
  return btn
end

function M.byName(name, mode, texts)
  local _, ax = M.app()
  if not ax then return false end
  -- 새 창으로 열면 포커스가 새 창으로 가므로, 사이드바를 다시 접을 원래 창을 기억해 둔다
  local win = M.window(ax)
  -- Search가 닫힌 직후엔 사이드바가 AX 트리에 다시 나타나기까지 잠깐 걸린다(실측 0.09초쯤).
  -- 사이드바 영역을 못 찾으면(앱이 이름표를 바꾸면) 창 전체를 훑는다: 느리지만 동작은 한다
  M.waitFor(function() return M.sidebar(win) end, 0.5)
  local function root() return M.sidebar(win) or win end
  local function find() return M.findInSidebar(ax, name, texts, root()) end
  -- 사이드바가 접혀 있으면 세션 목록이 아예 없고 "Show sidebar" 버튼만 있다. 잠깐 펼쳤다가 끝나면 다시 접는다
  local el, show
  M.waitFor(function()
    el = find()
    show = not el and sidebarButton(root(), "Show sidebar")
    return el or show
  end, 0.5)
  if show then
    show:performAction("AXPress")
    el = M.waitFor(find, 1.5) -- 실측: 펼치고 0.13초쯤 뒤 세션 목록이 AX에 뜬다
  end
  -- 접힌 그룹 안의 세션은 AX 트리에 없다. 그룹을 펼쳐서 찾고, 끝나면 다시 접는다
  local expanded = {}
  if not el then
    for _, g in ipairs(collapsedGroups(ax, texts, root())) do
      g:performAction("AXPress")
      expanded[#expanded + 1] = g
    end
    if #expanded > 0 then el = M.waitFor(find, 1) end
  end
  local ok = false
  if el then
    local before = M.attr(ax, "AXFocusedUIElement")
    ok = M.session(el, mode) -- 펼쳐서 화면 밖으로 밀려났으면 session 안에서 사이드바를 스크롤한다
    if ok and (show or #expanded > 0) then
      -- 클릭이 처리돼 새 분할의 입력창이나 새 창으로 포커스가 옮겨 가면 바로 접는다.
      -- 먼저 접으면 클릭이 사라진 사이드바에 떨어질 수 있다. 신호가 없으면 0.3초 뒤 그냥 접는다(예전과 같음)
      M.waitFor(function()
        if M.attr(ax, "AXFocusedWindow") ~= win then return true end
        local f = M.attr(ax, "AXFocusedUIElement")
        return f ~= before and M.attr(f, "AXRole") == "AXTextArea" and M.labelOf(f) == "Prompt"
      end, 0.3)
    end
  else
    hs.alert.show("Claude: 사이드바에서 찾지 못함: " .. name)
  end
  for _, g in ipairs(expanded) do g:performAction("AXPress") end
  if show then
    local hide = M.waitFor(function() return sidebarButton(root(), "Hide sidebar") end, 0.5)
    if hide then hide:performAction("AXPress") end
  end
  return ok
end

-- Claude가 앞에 있을 때만 켜지는 단축키. fn(pass)의 pass()는 키를 앱에 그대로 넘긴다
local frontHotkeys = {}

local function isClaude(app) return app ~= nil and app:bundleID() == M.bundleID end

function M.bindWhenFront(mods, key, fn, repeatFn)
  local hk
  local function pass()
    hk:disable()
    hs.eventtap.keyStroke(mods, key, 0)
    hk:enable()
  end
  hk = hs.hotkey.new(mods, key, function() fn(pass) end, nil, repeatFn and function() repeatFn(pass) end)
  frontHotkeys[#frontHotkeys + 1] = hk
  if isClaude(hs.application.frontmostApplication()) then hk:enable() end
  return hk
end

local function setEnabled(on)
  for _, hk in ipairs(frontHotkeys) do
    if on then hk:enable() else hk:disable() end
  end
end

M.watcher = hs.application.watcher.new(function(_, event, app)
  if event == hs.application.watcher.activated then setEnabled(isClaude(app)) end
end):start()

-- 화면을 잠그면 잠금 화면이 앞 앱이 돼 단축키가 꺼지는데, 잠금을 풀어도 "Claude가 앞으로 나왔다" 알림이
-- 오지 않을 수 있다. 잠금 해제·깨어남 때 실제 앞 앱을 다시 확인하고, 앞 앱이 늦게 정해질 때를 위해 두 번 더 본다
local function resync() setEnabled(isClaude(hs.application.frontmostApplication())) end
M.resyncTimers = {}
M.wakeWatcher = hs.caffeinate.watcher.new(function(event)
  local w = hs.caffeinate.watcher
  if event ~= w.screensDidUnlock and event ~= w.screensDidWake and event ~= w.systemDidWake and event ~= w.sessionDidBecomeActive then return end
  resync()
  for i, delay in ipairs({ 0.5, 1.5 }) do M.resyncTimers[i] = hs.timer.doAfter(delay, resync) end
end):start()

assert(M.matchScore("Fix login", "Fix login") == math.huge)
assert(M.matchScore("Fix login Running", "Fix login") == 9)
assert(M.matchScore("Fix login", "Fix login dev-env 2h") == 9)
assert(M.matchScore("Fix login Running", "x", { "dev-env", "Fix login" }) == 9)
assert(M.matchScore("dev-env setup", "x", { "dev-env", "Fix login" }) < M.matchScore("Fix login", "x", { "dev-env", "Fix login" }))
assert(M.matchScore("ab", "abc") == 0)
assert(M.matchScore("Other", "Fix login") == 0)

return M
