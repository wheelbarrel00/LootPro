local _, ns = ...
local addon = ns.addon
local Settings = ns.Settings
local ui = Settings.ui

local Window = {}
ns.ReportsWindow = Window

local WIDTH, HEIGHT = 620, 600
local SIDE, TOP, BOTTOM = 24, 20, 24
local SECTION_GAP, LABEL_GAP, PANEL_GAP = 22, 8, 10
local FOOTER_H, BAR_ROOM = 56, 10
local FIG_H, FIG_TOP, FIG_PAD = 78, 14, 16
local ROW_H, HEAD_H, ICON, PAD = 26, 32, 18, 14
local TITLE_H, SUB_H = 22, 18
local PICKER_W = 300
local EMPTY = "No instance reports yet. Loot Pro saves one when you leave a dungeon or raid run."

local _GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local _GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local KIND = { dungeons = "Dungeon", raids = "Raid", delves = "Delve" }

local frame, area, content, footer, picker, deleteBtn, closeBtn, empty
local current, shownRun
local paint

local function runs()
    local list, open = ns.Reports.Runs()
    return list or {}, open
end

local function selected()
    local list, open = runs()
    if current == "open" then return open end
    if current == "sample" then return ns.Reports.Sample() end
    return list[current]
end

local function money(copper) return addon:RecapFormatMoney(copper or 0) end
local function duration(seconds) return addon:RecapFormatDuration(math.max(0, seconds or 0)) end

local function number(n)
    n = math.floor(n or 0)
    return _G.BreakUpLargeNumbers and _G.BreakUpLargeNumbers(n) or tostring(n)
end

local function classColor(class)
    local cc = class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
    if cc then return cc.r, cc.g, cc.b end
    return ui:Color("text")
end

local function itemIcon(id)
    if not id then return nil end
    local icon = _GetItemIcon and _GetItemIcon(id)
    if not icon and _GetItemInfoInstant then icon = select(5, _GetItemInfoInstant(id)) end
    return icon
end

local function pool(make)
    local p = { list = {}, used = 0 }
    function p.get()
        p.used = p.used + 1
        local f = p.list[p.used]
        if not f then
            f = make()
            p.list[p.used] = f
        end
        f:Show()
        return f
    end
    function p.reset()
        for i = 1, #p.list do p.list[i]:Hide() end
        p.used = 0
    end
    return p
end

local panels, labels, pairsRows, heads, items, notes, statRows

local STAT_W = 82
local STAT_FIELDS = { "dmg", "heal", "ints", "dead" }
local STAT_NAMES = { "Damage", "Healing", "Interrupts", "Deaths" }

local function short(n)
    n = n or 0
    -- Thresholds sit where rounding would print 1000K or 1000.0M.
    if n >= 999.95e6 then return ("%.1fB"):format(n / 1e9) end
    if n >= 999500 then return ("%.1fM"):format(n / 1e6) end
    if n >= 1e4 then return ("%.0fK"):format(n / 1e3) end
    return tostring(math.floor(n))
end

local function makePools()
    panels = pool(function()
        local f = CreateFrame("Frame", nil, content)
        f:SetFrameLevel(content:GetFrameLevel())
        ui:Paint(f, "surface", "surfaceBorder")
        return f
    end)
    labels = pool(function()
        local f = CreateFrame("Frame", nil, content)
        f.text = ui:CreateText(f, "", "groupLabel")
        f.text:SetPoint("BOTTOMLEFT", 2, 0)
        return f
    end)
    local function divided(f)
        local _, edges = ui:Paint(f, nil, "divider", "T")
        f.divider = edges[1]
        f:SetFrameLevel(content:GetFrameLevel() + 2)
        return f
    end
    pairsRows = pool(function()
        local f = divided(CreateFrame("Frame", nil, content))
        f.left = ui:CreateText(f, "", "label")
        f.left:SetPoint("LEFT", PAD, 0)
        f.left:SetTextColor(ui:Color("text"))
        f.left:SetWordWrap(false)
        f.right = ui:CreateText(f, "", "hint")
        f.right:SetPoint("RIGHT", -PAD, 0)
        f.right:SetJustifyH("RIGHT")
        f.left:SetPoint("RIGHT", f.right, "LEFT", -PAD, 0)
        return f
    end)
    heads = pool(function()
        local f = divided(CreateFrame("Frame", nil, content))
        f.name = ui:CreateText(f, "", "value")
        f.name:SetPoint("LEFT", PAD, 0)
        f.name:SetWordWrap(false)
        f.right = ui:CreateText(f, "", "hint")
        f.right:SetPoint("RIGHT", -PAD, 0)
        f.name:SetPoint("RIGHT", f.right, "LEFT", -PAD, 0)
        return f
    end)
    items = pool(function()
        local f = divided(CreateFrame("Button", nil, content))
        f:RegisterForClicks("LeftButtonUp")
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(ICON, ICON)
        f.icon:SetPoint("LEFT", PAD, 0)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.count = ui:CreateText(f, "", "hint")
        f.count:SetPoint("RIGHT", -PAD, 0)
        f.text = ui:CreateText(f, "", "label")
        f.text:SetPoint("LEFT", f.icon, "RIGHT", 8, 0)
        f.text:SetPoint("RIGHT", f.count, "LEFT", -PAD, 0)
        f.text:SetWordWrap(false)
        f:SetScript("OnClick", function(b)
            if b.link and HandleModifiedItemClick then HandleModifiedItemClick(b.link) end
        end)
        f:SetScript("OnEnter", function(b)
            if not b.link then return end
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(b.link)
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return f
    end)
    statRows = pool(function()
        local f = divided(CreateFrame("Frame", nil, content))
        f.cols = {}
        for i = #STAT_FIELDS, 1, -1 do
            local fs = ui:CreateText(f, "", "label")
            fs:SetJustifyH("RIGHT")
            fs:SetWidth(STAT_W)
            fs:SetPoint("RIGHT", -PAD - (#STAT_FIELDS - i) * STAT_W, 0)
            f.cols[i] = fs
        end
        f.name = ui:CreateText(f, "", "label")
        f.name:SetPoint("LEFT", PAD, 0)
        f.name:SetPoint("RIGHT", f.cols[1], "LEFT", -PAD, 0)
        f.name:SetWordWrap(false)
        return f
    end)
    notes = pool(function()
        local f = divided(CreateFrame("Frame", nil, content))
        f.text = ui:CreateText(f, "", "label")
        f.text:SetTextColor(ui:Color("muted"))
        f.text:SetPoint("LEFT", PAD, 0)
        return f
    end)
end

local y

local function place(f, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", content, "TOPLEFT", SIDE, -y)
    f:SetPoint("TOPRIGHT", content, "TOPRIGHT", -SIDE, -y)
    f:SetHeight(h)
    y = y + h
end

local function section(text)
    y = y + SECTION_GAP
    local l = labels.get()
    l.text:SetText(text)
    place(l, 14)
    y = y + LABEL_GAP
end

local function openPanel()
    local p = panels.get()
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", content, "TOPLEFT", SIDE, -y)
    p:SetPoint("TOPRIGHT", content, "TOPRIGHT", -SIDE, -y)
    return { frame = p, top = y, first = true }
end

local function row(panel, f, h)
    f.divider:SetShown(not panel.first)
    panel.first = false
    place(f, h)
end

local function closePanel(panel)
    panel.frame:SetHeight(math.max(1, y - panel.top))
end

local function pairRow(panel, left, right)
    local f = pairsRows.get()
    f.left:SetText(left)
    f.right:SetText(right or "")
    row(panel, f, ROW_H)
end

local function itemCount(p)
    local n = 0
    for i = 1, #p.items do n = n + (p.items[i].n or 1) end
    return n
end

local function paintFigures(run)
    local figs = frame.figs
    figs:ClearAllPoints()
    figs:SetPoint("TOPLEFT", content, "TOPLEFT", SIDE, -y)
    figs:SetPoint("TOPRIGHT", content, "TOPRIGHT", -SIDE, -y)
    figs:SetHeight(FIG_H)
    figs:Show()
    y = y + FIG_H
    local w = (content:GetWidth() - SIDE * 2) / #figs.cells
    for i, cell in ipairs(figs.cells) do
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", figs, "TOPLEFT", (i - 1) * w, 0)
        cell:SetSize(w, FIG_H)
    end
    local leveled = run.levelEnd and run.level and run.levelEnd > run.level
    local values = {
        duration((run.finish or time()) - run.start),
        money(run.copper),
        tostring(run.itemCount or 0),
        number(run.xp),
    }
    local captions = { "Time", "Gold looted", "Items you looted",
        leveled and ("XP, level %d to %d"):format(run.level, run.levelEnd) or "XP earned" }
    for i, cell in ipairs(figs.cells) do
        cell.value:SetText(values[i])
        cell.caption:SetText(captions[i])
    end
end

local function paintBosses(run)
    local total = run.bossTotal
    section(total and ("Bosses, %d of %d"):format(#run.bosses, math.max(total, #run.bosses)) or ("Bosses, %d"):format(#run.bosses))
    local panel = openPanel()
    if #run.bosses == 0 then
        local f = notes.get()
        f.text:SetText("No bosses killed.")
        row(panel, f, ROW_H)
    end
    for i = 1, #run.bosses do
        local b = run.bosses[i]
        pairRow(panel, b.name or "?", b.t and ("at " .. duration(b.t - run.start)) or "")
    end
    closePanel(panel)
end

local function paintPlayers(run)
    section("Loot by player")
    for i = 1, #run.players do
        local p = run.players[i]
        if i > 1 then y = y + PANEL_GAP end
        local panel = openPanel()
        local h = heads.get()
        h.name:SetText(p.me == true and (p.name .. "  (you)") or p.name)
        h.name:SetTextColor(classColor(p.class))
        local n = itemCount(p)
        h.right:SetText(n == 0 and "No loot" or n == 1 and "1 item" or (n .. " items"))
        row(panel, h, HEAD_H)
        for j = 1, #p.items do
            local it = p.items[j]
            local f = items.get()
            f.link = it.link
            f.icon:SetTexture(itemIcon(it.id) or 134400)
            f.text:SetText(it.link or "?")
            local roll = ns.Reports.RollFor(run, p, it)
            local count = (it.n or 1) > 1 and ("x" .. it.n) or nil
            f.count:SetText(roll and count and (roll .. ",  " .. count) or roll or count or "")
            row(panel, f, ROW_H)
        end
        closePanel(panel)
    end
end

local function paintStats(run)
    if not run.stats then return end
    section("Group stats")
    local panel = openPanel()
    local head = statRows.get()
    head.name:SetText("")
    for i, fs in ipairs(head.cols) do
        fs:SetText(STAT_NAMES[i])
        fs:SetTextColor(ui:Color("muted"))
    end
    row(panel, head, ROW_H)
    for i = 1, #run.players do
        local p = run.players[i]
        local f = statRows.get()
        f.name:SetText(p.me == true and (p.name .. "  (you)") or p.name)
        f.name:SetTextColor(classColor(p.class))
        for k, fs in ipairs(f.cols) do
            local v = p[STAT_FIELDS[k]]
            fs:SetText(v and short(v) or "-")
            fs:SetTextColor(ui:Color("text"))
        end
        row(panel, f, ROW_H)
    end
    closePanel(panel)
end

local function keystone(m)
    local text = ("+%d, %s"):format(m.level, m.onTime and "in time" or "over time")
    if m.ms and m.limit then
        text = text .. (", %s of %s"):format(duration(m.ms / 1000), duration(m.limit))
    end
    if m.onTime and type(m.up) == "number" and m.up > 0 then
        text = text .. (", key up %d level%s"):format(m.up, m.up == 1 and "" or "s")
    end
    return text
end

local function paintDetails(run)
    section("Details")
    local panel = openPanel()
    local others = #run.players - 1
    pairRow(panel, "Group", others > 0 and ("You and %d other%s"):format(others, others == 1 and "" or "s") or "Solo")
    pairRow(panel, "Gray items", (run.grayCount or 0) > 0
        and ("%d, worth %s"):format(run.grayCount, money(run.grayValue)) or "None")
    pairRow(panel, "Your deaths", tostring(run.deaths or 0))
    if run.mplus then pairRow(panel, "Mythic+", keystone(run.mplus)) end
    if run.finish then
        local ended = "Left the instance"
        if run.complete then
            ended = "Finished"
        elseif run.bossTotal then
            ended = ("Left with %d of %d bosses dead"):format(#run.bosses, run.bossTotal)
        end
        pairRow(panel, "Ended", ended)
    end
    closePanel(panel)
end

local function hideAll()
    for _, p in ipairs({ panels, labels, pairsRows, heads, items, notes, statRows }) do p.reset() end
    frame.figs:Hide()
    frame.title:SetText("")
    frame.sub:SetText("")
end

function paint()
    if not (frame and frame:IsShown()) then return end
    hideAll()
    local w = area.scroll:GetWidth() or 0
    if w <= 0 then w = WIDTH - BAR_ROOM end
    content:SetWidth(w)
    local run = selected()
    shownRun = run
    empty:SetShown(run == nil)
    picker:SetShown(run ~= nil)
    deleteBtn:SetShown(run ~= nil and current ~= "open" and current ~= "sample")
    picker:Refresh()
    if not run then
        area:SetContentSize(w, 1)
        return
    end
    y = TOP
    frame.title:SetText(run.name or "?")
    local kind = KIND[run.kind] or "Instance"
    local when = date("%b %d, %H:%M", run.start)
    local diff = run.mplus and ("Mythic+ " .. run.mplus.level) or run.diff
    local head = (diff and diff ~= "") and (diff .. " " .. kind:lower()) or kind
    frame.sub:SetText(("%s, %s%s"):format(head, when,
        current == "open" and ", in progress" or current == "sample" and ", a sample" or ""))
    y = y + TITLE_H + SUB_H + 4
    paintFigures(run)
    paintBosses(run)
    paintPlayers(run)
    paintStats(run)
    paintDetails(run)
    area:SetContentSize(w, y + BOTTOM)
end

local function options()
    local list, open = runs()
    local out = {}
    if current == "sample" then out[1] = { value = "sample", label = "Sample report" } end
    if open then out[#out + 1] = { value = "open", label = (open.name or "?") .. " (now)" } end
    for i, r in ipairs(list) do
        out[#out + 1] = { value = i, label = r.name or "?", suffix = date("%b %d %H:%M", r.start) }
    end
    return out
end

local function confirmDelete()
    local run = selected()
    if not run or current == "open" or current == "sample" then return end
    Settings.ShowDialog({
        text = ("Delete the %s report from %s? This cannot be undone."):format(run.name or "?",
            date("%b %d", run.start)),
        button1 = "Delete",
        button2 = "Cancel",
        danger = true,
        onAccept = function()
            ns.Reports.Delete(run)
            local list, open = runs()
            if not list[current] then current = #list > 0 and #list or (open and "open") or nil end
            paint()
        end,
    })
end

local function build()
    if frame then return frame end
    local f = ui:CreateWindow({ name = "LootProReports", title = "Instance Reports", width = WIDTH, height = HEIGHT })
    f:SetSection("Loot Pro")
    frame = f

    area = ui:CreateScrollArea(f.body, {})
    area:SetPoint("TOPLEFT", f.body, "TOPLEFT")
    area:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, FOOTER_H)
    content = area.content
    makePools()

    f.title = ui:CreateText(content, "", "title")
    f.title:SetPoint("TOPLEFT", content, "TOPLEFT", SIDE, -TOP)
    f.sub = ui:CreateText(content, "", "hint")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)

    local figs = CreateFrame("Frame", nil, content)
    ui:Paint(figs, "surface", "surfaceBorder")
    figs.cells = {}
    for i = 1, 4 do
        local cell = CreateFrame("Frame", nil, figs)
        cell.value = ui:CreateText(cell, "", "figure")
        cell.value:SetPoint("TOPLEFT", FIG_PAD, -FIG_TOP)
        cell.caption = ui:CreateText(cell, "", "hint")
        cell.caption:SetPoint("TOPLEFT", cell.value, "BOTTOMLEFT", 0, -2)
        cell.caption:SetPoint("RIGHT", cell, "RIGHT", -8, 0)
        cell.caption:SetWordWrap(true)
        if i > 1 then ui:Paint(cell, nil, "divider", "L") end
        figs.cells[i] = cell
    end
    f.figs = figs

    empty = ui:CreateEmptyState(f.body, EMPTY)
    empty:SetPoint("TOP", f.body, "TOP", 0, -120)

    footer = CreateFrame("Frame", nil, f.body)
    footer:SetPoint("BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    footer:SetHeight(FOOTER_H)
    footer._controls = {}
    ui:Paint(footer, "chrome", "divider", "T")

    picker = ui:CreateDropdown(footer, nil, options, function() return current end, function(v)
        current = v
        area:ScrollTo(0, 0)
        paint()
    end)
    picker:SetWidth(PICKER_W)
    picker:SetPoint("LEFT", footer, "LEFT", SIDE, 0)

    closeBtn = ui:CreateButton(footer, "Close", nil, function() f:Hide() end, nil, "primary")
    closeBtn:SetPoint("RIGHT", footer, "RIGHT", -SIDE, 0)
    deleteBtn = ui:CreateButton(footer, "Delete", nil, confirmDelete,
        "Deletes this report. Loot Pro keeps your last runs and drops the oldest on its own.", "danger")
    deleteBtn:SetPoint("RIGHT", closeBtn, "LEFT", -ui:Spacing("buttonGap"), 0)

    -- Text measured while hidden can be short of the text as drawn, so the page is laid out again once shown.
    f:HookScript("OnShow", function()
        C_Timer.After(0, function()
            closeBtn:Fit()
            deleteBtn:Fit()
            paint()
        end)
    end)
    f:HookScript("OnHide", function() GameTooltip:Hide() end)
    return f
end

function Window.Show(which)
    local list, open = runs()
    if which == nil then
        which = open and "open" or (#list > 0 and 1 or nil)
    elseif which ~= "open" and which ~= "sample" and not list[which] then
        which = #list > 0 and 1 or nil
    end
    current = which
    local f = build()
    if f:IsShown() then
        area:ScrollTo(0, 0)
        paint()
    end
    f:Show()
    f:Raise()
end

-- A save moves the run in progress into the list and shifts every saved run down, so the window follows the run it showed.
local function follow()
    local list, open = runs()
    if current == "sample" or (current == "open" and open) or (current and list[current] == shownRun) then return end
    for i, r in ipairs(list) do
        if r == shownRun then
            current = i
            return
        end
    end
    current = open and "open" or (#list > 0 and 1 or nil)
end

function Window.Refresh()
    if not (frame and frame:IsShown()) then return end
    follow()
    paint()
end

local GOLD = "|cffffd100"
local LINK = "addon:LootPro:report:"
local TOAST_W, TOAST_H, TOAST_Y, TOAST_STAY, TOAST_FADE = 340, 62, -150, 30, 1

local LINK_PAT = "^" .. (LINK:gsub("%p", "%%%0")) .. "(.+)$"

local toast, waiting

local function indexOf(start)
    local list = runs()
    for i, r in ipairs(list) do
        if r.start == start then return i end
    end
end

local function openFor(key)
    if key == "sample" then
        Window.Show("sample")
        return
    end
    local i = indexOf(tonumber(key))
    if i then
        Window.Show(i)
    else
        print("|cFFFF6060[LootPro]|r That report is no longer kept.")
    end
end

local function buildToast()
    if toast then return toast end
    local t = CreateFrame("Button", "LootProReportNotice", UIParent)
    t:SetSize(TOAST_W, TOAST_H)
    t:SetPoint("TOP", UIParent, "TOP", 0, TOAST_Y)
    t:SetFrameStrata("DIALOG")
    t:SetToplevel(true)
    t:RegisterForClicks("LeftButtonUp")
    t:Hide()
    ui:Paint(t, "bg", "inputBorder")
    local mark = t:CreateTexture(nil, "ARTWORK")
    mark:SetSize(10, 10)
    mark:SetPoint("TOPLEFT", 16, -16)
    mark:SetColorTexture(ui:Color("accent"))
    t.title = ui:CreateText(t, "", "title")
    t.title:SetPoint("LEFT", mark, "RIGHT", 10, 0)
    t.title:SetPoint("RIGHT", t, "RIGHT", -40, 0)
    t.title:SetWordWrap(false)
    t.line = ui:CreateText(t, "", "hint")
    t.line:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -6)
    t.close = ui:CreateIconButton(t, "close", 24)
    t.close:SetPoint("TOPRIGHT", -8, -8)
    t.close:SetScript("OnClick", function() t:Hide() end)
    t:SetScript("OnClick", function(self)
        self:Hide()
        openFor(self.key)
    end)
    -- Fades only while the pointer is away, so a notice being read stays put.
    t:SetScript("OnUpdate", function(self, dt)
        if self:IsMouseOver() then
            self.left = math.max(self.left, TOAST_FADE)
            self:SetAlpha(1)
            return
        end
        self.left = self.left - dt
        if self.left <= 0 then
            self:Hide()
        elseif self.left < TOAST_FADE then
            self:SetAlpha(self.left / TOAST_FADE)
        end
    end)
    toast = t
    return t
end

local function showToast(key, name)
    local t = buildToast()
    t.key = key
    t.title:SetText(name or "?")
    t.line:SetText(key == "sample" and "A sample notice. Click to see a sample report."
        or "Loot report ready. Click to view it.")
    t.left = TOAST_STAY
    t:SetAlpha(1)
    t:Show()
    t:Raise()
end

local combatWait = CreateFrame("Frame")
combatWait:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if waiting then
        showToast(waiting.key, waiting.name)
        waiting = nil
    end
end)

function Window.Notify(run, mode, sample)
    if not run or mode == "off" then return end
    local key = sample and "sample" or tostring(run.start)
    if mode == "chat" then
        local link = "|H" .. LINK .. key .. "|h" .. GOLD .. "[View loot report]|r|h"
        DEFAULT_CHAT_FRAME:AddMessage(("%sLoot Pro|r: %s report saved - %s"):format(GOLD, run.name or "?", link))
        return
    end
    if InCombatLockdown() and not sample then
        waiting = { key = key, name = run.name }
        combatWait:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    showToast(key, run.name)
end

function Window.ClearSample()
    if toast and toast.key == "sample" then toast:Hide() end
    if frame and frame:IsShown() and current == "sample" then frame:Hide() end
end

-- The game hands an addon link to SetItemRef and draws nothing for it.
hooksecurefunc("SetItemRef", function(link)
    local key = type(link) == "string" and link:match(LINK_PAT)
    if key then openFor(key) end
end)
