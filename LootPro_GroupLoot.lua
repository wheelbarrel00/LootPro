local _, ns = ...
local addon = ns.addon

local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
local _issecret = issecretvalue
local _GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local _GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local _GetDetailedItemLevelInfo = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
local _IsEquippableItem = (C_Item and C_Item.IsEquippableItem) or IsEquippableItem
local _GetItemQualityColor = C_Item and C_Item.GetItemQualityColor
local _IsAddOnLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
local _GetAtlasInfo = C_Texture and C_Texture.GetAtlasInfo
local _UnitGroupRolesAssigned = UnitGroupRolesAssigned
local HistoryDrop = C_LootHistory and C_LootHistory.GetSortedInfoForDrop
local HistoryDrops = C_LootHistory and C_LootHistory.GetSortedDropsForEncounter
local HistoryEncounters = C_LootHistory and C_LootHistory.GetAllEncounterInfos
local HistoryItem = C_LootHistory and C_LootHistory.GetItem
local HistoryPlayer = C_LootHistory and C_LootHistory.GetPlayerInfo
local HistoryCount = C_LootHistory and C_LootHistory.GetNumItems
local _GetLootRollDuration = C_Loot and C_Loot.GetLootRollDuration
local GetTime, pcall, ipairs, pairs, wipe, max, min, ceil = GetTime, pcall, ipairs, pairs, wipe, math.max, math.min, math.ceil
local floor = math.floor

local GL = {}
ns.GroupLoot = GL

local IS_RETAIL = addon.IS_RETAIL
local MODERN_ART = IS_RETAIL and _GetAtlasInfo and _GetAtlasInfo("lootroll-toast-icon-transmog-up") and true or false
local HAS_TRANSMOG = IS_RETAIL
-- Disenchant rolls arrived in 3.3, so of the Classic flavors only Mists has the button.
local HAS_DISENCHANT = not IS_RETAIL and GetBuildInfo and (select(4, GetBuildInfo()) or 0) >= 30300 or false
local ROLL_PASS, ROLL_NEED, ROLL_GREED, ROLL_DE, ROLL_TRANSMOG = 0, 1, 2, 3, 4
-- Retail and Forever report each drop's rolls. The Classic flavors keep a roll history keyed by the roll's own ID, as Blizzard's own UI on each branch reads it.
local DROP_RESULTS = IS_RETAIL and HistoryDrop and true or false
local HAS_RESULTS = DROP_RESULTS or (not IS_RETAIL and HistoryItem and HistoryPlayer and true) or false
-- Past the longest retail roll window, so a held bar can only outlive a result that never came.
local HOLD_DROP = 360
local HOLD_UNMATCHED, HOLD_AFTER_END = 30, 10
local TEST_RESULT_DELAY, TEST_PICK_GAP, TEST_RESPAWN = 2.5, 1.5, 1
local TEST_BASE = 1000000
local DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"
local DEFAULT_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local BUTTON_GAP = 2
local FILL_ALPHA = 0.6
local WATCH_R, WATCH_G, WATCH_B = 1, 0.82, 0
local RULE_CAP = 50
local UPGRADE_R, UPGRADE_G, UPGRADE_B = 30 / 255, 1, 0
local NEWLOOK_R, NEWLOOK_G, NEWLOOK_B = 102 / 255, 204 / 255, 1
local URGENCY_START, URGENCY_FULL = 0.3, 0.1
local PAWN_ARROW = "Interface\\AddOns\\Pawn\\Textures\\UpgradeArrow.tga"

local ROW_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local ICON_BACKDROP = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 }
local ANCHOR_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local TRANSMOG_LABEL = TRANSMOGRIFY or "Transmog"
local BUTTON_SPECS = {
    { key = "need", roll = ROLL_NEED, label = NEED or "Need", art = "need", classic = "Dice", r = 0.2, g = 1, b = 0.1 },
    { key = "greed", roll = ROLL_GREED, label = GREED or "Greed", art = "greed", classic = "Coin", r = 0.1, g = 0.2, b = 1 },
}
if HAS_TRANSMOG then
    BUTTON_SPECS[3] = { key = "transmog", roll = ROLL_TRANSMOG, label = TRANSMOG_LABEL, art = "transmog", r = 0.9, g = 0.5, b = 0.9 }
elseif HAS_DISENCHANT then
    BUTTON_SPECS[3] = { key = "disenchant", roll = ROLL_DE, label = ROLL_DISENCHANT or "Disenchant", classic = "DE", r = 0.1, g = 0.2, b = 1 }
end
BUTTON_SPECS[#BUTTON_SPECS + 1] = { key = "pass", roll = ROLL_PASS, label = PASS or "Pass", art = "pass", classic = "Pass", r = 0.7, g = 0.7, b = 0.7 }

local STATE_CHOICE = {}
do
    local S = Enum and Enum.EncounterLootDropRollState
    if S then
        STATE_CHOICE[S.NeedMainSpec] = ROLL_NEED
        STATE_CHOICE[S.NeedOffSpec] = ROLL_NEED
        STATE_CHOICE[S.Transmog] = ROLL_TRANSMOG
        STATE_CHOICE[S.Greed] = ROLL_GREED
        STATE_CHOICE[S.Pass] = ROLL_PASS
    end
end
local WEIGHT = { [ROLL_NEED] = 3, [ROLL_GREED] = 2, [ROLL_DE] = 2, [ROLL_TRANSMOG] = 2, [ROLL_PASS] = 1 }
local ROLE_COORDS = { TANK = "32:48", HEALER = "48:64", DAMAGER = "16:32" }
local ROLLING = "Rolling..."
local UNDECIDED = "Undecided"
local EMPTY = {}

local anchor
local pool, active, rolls, tests = {}, {}, {}, {}
local pending, closedEarly, dropBars, seenIDs, autoRolled = {}, {}, {}, {}, {}
local focus
local suppressing, hookedFrames = false, {}
local testSeq, testOn, testGen = 0, false, 0

local function cfg() return LootProConfig.groupLoot end

local function secret(v)
    return _issecret and _issecret(v) or false
end

local function QualityRGB(q)
    if q and _GetItemQualityColor then
        local r, g, b = _GetItemQualityColor(q)
        if r then return r, g, b end
    end
    local qc = ITEM_QUALITY_COLORS and q and ITEM_QUALITY_COLORS[q]
    if qc then return qc.r, qc.g, qc.b end
    return 1, 1, 1
end

local function FontArgs()
    local s = LootProConfig.loot
    local path = (LSM and LSM:Fetch("font", s.font, true)) or DEFAULT_FONT
    local flags = (s.outline == "NONE") and "" or (s.outline or "OUTLINE")
    return path, flags
end

local function SetFont(fs, path, size, flags)
    if not pcall(fs.SetFont, fs, path, size, flags) or not fs:GetFont() then
        fs:SetFont(DEFAULT_FONT, size, flags)
    end
end

local function BarTexture()
    return (LSM and LSM:Fetch("statusbar", cfg().barTexture, true)) or DEFAULT_BAR
end

-- Blizzard draws its own Masque-free roll frames, so the roll icons get a group of their own beside the loot icons.
local masqueGroup
local function GetMasqueGroup()
    if masqueGroup == nil then
        local Masque = LibStub and LibStub("Masque", true)
        masqueGroup = (Masque and Masque:Group("Loot Pro", "Roll Icons")) or false
    end
    return masqueGroup or nil
end

-- XLoot's Group module is an AceAddon module, so IsEnabled tells a module switched off in its options from one drawing rolls.
function GL.OtherRollAddon()
    local xg = _G.XLootGroup
    if type(xg) == "table" and _IsAddOnLoaded and _IsAddOnLoaded("XLoot_Group") then
        local ok, on = true, true
        if xg.IsEnabled then ok, on = pcall(xg.IsEnabled, xg) end
        if not ok or on then return "XLoot" end
    end
    local E = type(_G.ElvUI) == "table" and _G.ElvUI[1]
    local general = type(E) == "table" and type(E.private) == "table" and E.private.general
    if type(general) == "table" and general.lootRoll == true then return "ElvUI" end
    return nil
end

function GL.Active()
    return addon:IsReady() and LootProConfig.groupLoot and LootProConfig.groupLoot.enabled and not GL.OtherRollAddon() and true or false
end

local function RollInfo(id)
    local t = tests[id]
    if t then return t.icon, t.name, t.count, t.quality, t.bop, t.need, t.greed, t.de, 0, 0, 0, 0, t.transmog end
    return GetLootRollItemInfo(id)
end

local function RollLink(id)
    local t = tests[id]
    if t then return t.link end
    return GetLootRollItemLink(id)
end

local function RollTimeLeft(id)
    if tests[id] then return 1 end
    local ok, left = pcall(GetLootRollTimeLeft, id)
    return ok and left or 0
end

local scanTip
local function CanEquip(link)
    if not (_IsEquippableItem and _IsEquippableItem(link)) then return false end
    if not scanTip then
        -- Parented to nothing, since a scanning tooltip inside UIParent keeps refreshing its dynamic lines.
        scanTip = CreateFrame("GameTooltip", "LootProRollScanTooltip", nil, "GameTooltipTemplate")
    end
    if not scanTip:IsOwned(WorldFrame) then scanTip:SetOwner(WorldFrame, "ANCHOR_NONE") end
    scanTip:ClearLines()
    scanTip:SetHyperlink(link)
    -- An unmet requirement (armor type, class, level, skill) is the only red text an equippable item's tooltip carries.
    for i = 2, scanTip:NumLines() do
        for _, side in ipairs({ "Left", "Right" }) do
            local fs = _G["LootProRollScanTooltipText" .. side .. i]
            if fs and fs:IsShown() and fs:GetText() then
                local r, g, b = fs:GetTextColor()
                if r > 0.9 and g < 0.2 and b < 0.2 then return false end
            end
        end
    end
    return true
end

local function PawnUpgrade(link, itemID)
    if _G.PawnShouldItemLinkHaveUpgradeArrow then
        local ok, up = pcall(_G.PawnShouldItemLinkHaveUpgradeArrow, link)
        if ok then return up and true or false end
    end
    if _G.PawnIsItemIDAnUpgrade and itemID then
        local ok, up = pcall(_G.PawnIsItemIDAnUpgrade, itemID)
        if ok then return up and true or false end
    end
    return false
end

local function UrgentRGB(fraction, r, g, b)
    if fraction >= URGENCY_START then return r, g, b end
    local t = fraction <= URGENCY_FULL and 1 or (URGENCY_START - fraction) / (URGENCY_START - URGENCY_FULL)
    return r + (1 - r) * t, g + (0.15 - g) * t, b + (0.15 - b) * t
end

local function BorderRGB(f)
    local s = cfg()
    if s.hlWatch and f.watched then return WATCH_R, WATCH_G, WATCH_B end
    if s.hlUpgrade and f.upgrade then return UPGRADE_R, UPGRADE_G, UPGRADE_B end
    if s.hlNewLook and f.newLook then return NEWLOOK_R, NEWLOOK_G, NEWLOOK_B end
    return f.qr, f.qg, f.qb
end

local function PaintBorder(f, r, g, b)
    f:SetBackdropBorderColor(r, g, b, 1)
    if not f.masqued then f.iconFrame:SetBackdropBorderColor(r, g, b, 1) end
end

local function PaintArt(b)
    if MODERN_ART and b.art then
        local atlas = "lootroll-toast-icon-" .. b.art
        b:SetNormalAtlas(atlas .. "-up")
        b:SetHighlightAtlas(atlas .. "-highlight", "ADD")
        b:SetPushedAtlas(atlas .. "-down")
    elseif b.key == "transmog" then
        local tex = "Interface\\MINIMAP\\TRACKING\\Transmogrifier"
        b:SetNormalTexture(tex)
        b:SetHighlightTexture(tex)
        b:SetPushedTexture(tex)
        b:GetHighlightTexture():SetAlpha(0.5)
    else
        local path = "Interface\\Buttons\\UI-GroupLoot-" .. b.classic .. "-"
        b:SetNormalTexture(path .. "Up")
        -- Pass ships only an Up texture, so it lights itself on hover.
        if b.classic == "Pass" then
            b:SetHighlightTexture(path .. "Up")
            b:GetHighlightTexture():SetAlpha(0.5)
            b:GetNormalTexture():SetVertexColor(0.8, 0.7, 0.7)
        else
            b:SetHighlightTexture(path .. "Highlight")
            b:SetPushedTexture(path .. "Down")
        end
    end
end

local function ToggleButton(b, on)
    if on then
        b:Enable()
        b:SetAlpha(1)
    else
        b:Disable()
        b:SetAlpha(0.6)
    end
    local tex = b:GetNormalTexture()
    if tex then tex:SetDesaturated(not on) end
end

local function SetCount(b, n)
    if n and n > 0 then b.count:SetText(n) else b.count:SetText("") end
end

local function ClassRGB(class)
    local c = class and not secret(class) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.7, 0.7, 0.7
end

local function PlayerText(p)
    local name = p.name
    if not name or secret(name) or secret(p.class) then return UNKNOWN or "Unknown", 0.7, 0.7, 0.7 end
    local short = name:match("^([^%-]+)%-.+$")
    if short then name = short .. "*" end
    local role = p.role
    if role == nil and _UnitGroupRolesAssigned then
        local ok, r = pcall(_UnitGroupRolesAssigned, p.name)
        if ok and not secret(r) then role = r end
    end
    if cfg().roleIcons and ROLE_COORDS[role] then
        name = ("|TInterface\\LFGFRAME\\LFGROLE:12:12:-1:0:64:16:%s:0:16|t%s"):format(ROLE_COORDS[role], name)
    end
    return name, ClassRGB(p.class)
end

local function RollIcon(choice)
    local size = (cfg().fontSize or 12) + 2
    if choice == ROLL_TRANSMOG then
        if MODERN_ART then return ("|A:lootroll-toast-icon-transmog-up:%d:%d|a"):format(size, size) end
        return ("|TInterface\\MINIMAP\\TRACKING\\Transmogrifier:%d:%d|t"):format(size, size)
    end
    local art = choice == ROLL_NEED and "need" or choice == ROLL_GREED and "greed" or nil
    if art and MODERN_ART then return ("|A:lootroll-toast-icon-%s-up:%d:%d|a"):format(art, size, size) end
    local tex = choice == ROLL_NEED and "Dice" or choice == ROLL_GREED and "Coin" or choice == ROLL_DE and "DE" or nil
    if not tex then return "" end
    return ("|TInterface\\Buttons\\UI-GroupLoot-%s-Up:%d:%d|t"):format(tex, size, size)
end

local function NamedText(p)
    local text, r, g, b = PlayerText(p)
    if cfg().winIcon then text = RollIcon(p.choice) .. text end
    return text, r, g, b
end

local function SetPick(picks, n, name, class, choice, roll, me, won)
    local p = picks[n] or {}
    picks[n] = p
    p.name, p.class, p.choice, p.roll, p.me, p.won = name, class, choice, roll, me and true or false, won and true or false
    p.role, p.at, p.planned, p.plannedRoll = nil, nil, nil, nil
    return p
end

local function MyPick(f)
    for _, p in ipairs(f.picks or EMPTY) do
        if p.me then return p end
    end
end

local function TopPick(picks)
    local best
    for _, p in ipairs(picks or EMPTY) do
        local w = p.choice and p.choice ~= ROLL_PASS and WEIGHT[p.choice]
        if w then
            local bw = best and WEIGHT[best.choice]
            if not best or w > bw or (w == bw and (p.roll or 0) > (best.roll or 0)) then best = p end
        end
    end
    return best
end

local tally = {}
local function RenderCounts(f)
    wipe(tally)
    if cfg().showCounts then
        for _, p in ipairs(f.picks or EMPTY) do
            local c = p.choice
            if c then tally[c] = (tally[c] or 0) + 1 end
        end
    end
    local b = f.buttons
    local greed = tally[ROLL_GREED] or 0
    if b.transmog then
        if cfg().hideTransmog then greed = greed + (tally[ROLL_TRANSMOG] or 0) end
        SetCount(b.transmog, tally[ROLL_TRANSMOG])
    end
    SetCount(b.need, tally[ROLL_NEED])
    SetCount(b.greed, greed)
    if b.disenchant then SetCount(b.disenchant, tally[ROLL_DE]) end
    SetCount(b.pass, tally[ROLL_PASS])
end

-- The Classic history names no leader before the roll ends, so a held bar there shows the leading roll type and how many share it.
local function LeadText(f)
    local lead, mine
    for _, p in ipairs(f.picks or EMPTY) do
        local c = p.choice
        if c then
            if not lead or WEIGHT[c] > WEIGHT[lead] then lead = c end
            if p.me then mine = c end
        end
    end
    if not lead then return ROLLING, 0.7, 0.7, 0.7 end
    local n = 0
    for _, p in ipairs(f.picks) do
        if p.choice and WEIGHT[p.choice] == WEIGHT[lead] then n = n + 1 end
    end
    local label = lead == ROLL_NEED and (NEED or "Need") or lead == ROLL_PASS and (PASS or "Pass") or (GREED or "Greed")
    local r, g, b = 0.7, 0.7, 0.7
    if mine and WEIGHT[mine] == WEIGHT[lead] then
        r, g, b = 0.2, 1, 0.1
    elseif mine and mine ~= ROLL_PASS then
        r, g, b = 1, 0.2, 0.1
    end
    return ("%s: %d"):format(label, n), r, g, b
end

local function RenderHeld(f)
    local text, r, g, b
    if DROP_RESULTS then
        if f.test then f.leader = TopPick(f.picks) end
        if f.leader then
            text, r, g, b = NamedText(f.leader)
        else
            text, r, g, b = ROLLING, 0.7, 0.7, 0.7
        end
    else
        text, r, g, b = LeadText(f)
    end
    f.statusText:SetText(text)
    f.statusText:SetTextColor(r, g, b)
end

local function RenderOver(f)
    local w = f.winner
    if w then
        local text, r, g, b = NamedText(w)
        f.statusText:SetText(text)
        f.statusText:SetTextColor(r, g, b)
    else
        f.statusText:SetText(("%s: %s"):format(PASS or "Pass", ALL or "All"))
        f.statusText:SetTextColor(0.7, 0.7, 0.7)
    end
end

local function PaintClosed(f)
    f.timer:SetStatusBarColor(f.qr, f.qg, f.qb, FILL_ALPHA)
    if f.br then PaintBorder(f, f.br, f.bg, f.bb) end
    f.timer:SetValue(0)
    f.timer.spark:Hide()
    f.timeText:SetText("")
    f.lastSecs = nil
end

local function RefreshFocus(f)
    if focus and (focus == f or focus.bar == f) and focus:IsVisible() and focus:IsMouseOver() then
        local h = focus:GetScript("OnEnter")
        if h then h(focus) end
    end
end

local LINE_GROUPS = {
    { ROLL_NEED, NEED or "Need", 0.2, 1, 0.1 },
    { ROLL_TRANSMOG, TRANSMOG_LABEL, 0.9, 0.5, 0.9 },
    { ROLL_GREED, GREED or "Greed", 0.1, 0.2, 1 },
    { ROLL_DE, ROLL_DISENCHANT or "Disenchant", 0.6, 0.3, 1 },
    { ROLL_PASS, PASS or "Pass", 0.7, 0.7, 0.7 },
}
local listed = {}
local function ByRoll(a, b) return (a.roll or 0) > (b.roll or 0) end

-- A nil choice lists the players still choosing.
local function AddPickLines(f, choice, label, r, g, b)
    wipe(listed)
    for _, p in ipairs(f.picks or EMPTY) do
        if p.choice == choice then listed[#listed + 1] = p end
    end
    if #listed == 0 then return false end
    table.sort(listed, ByRoll)
    GameTooltip:AddLine(label, r, g, b)
    for _, p in ipairs(listed) do
        local text, pr, pg, pb = PlayerText(p)
        if p.roll then
            local hex = p.won and "44FF22" or p.me and "FFD100" or "CCCCCC"
            GameTooltip:AddLine(("   |cFF%s%d|r  %s"):format(hex, p.roll, text), pr, pg, pb)
        else
            GameTooltip:AddLine("   " .. text, pr, pg, pb)
        end
    end
    wipe(listed)
    return true
end

local function AddAllPickLines(f)
    if not f.picks or #f.picks == 0 then return end
    GameTooltip:AddLine(" ")
    for _, g in ipairs(LINE_GROUPS) do AddPickLines(f, g[1], g[2], g[3], g[4], g[5]) end
    if cfg().listWaiting then AddPickLines(f, nil, UNDECIDED, 0.7, 0.3, 0.2) end
end

local function AddReason(b, r, g, bl)
    local reason = b.reason and _G["LOOT_ROLL_INELIGIBLE_REASON" .. b.reason]
    if reason then
        GameTooltip:AddLine(reason:format(b.skill or 0), r, g, bl, true)
        GameTooltip:Show()
    end
end

local function Button_OnEnter(b)
    focus = b
    GameTooltip:SetOwner(b, "ANCHOR_TOPLEFT")
    local f = b.bar
    local shown = AddPickLines(f, b.roll, b.label, b.r, b.g, b.b)
    if b.key == "greed" and f.buttons.transmog and cfg().hideTransmog then
        shown = AddPickLines(f, ROLL_TRANSMOG, TRANSMOG_LABEL, 0.9, 0.5, 0.9) or shown
    end
    if not shown then
        if b.rollAs == ROLL_TRANSMOG then
            GameTooltip:SetText(TRANSMOG_LABEL, 0.9, 0.5, 0.9)
        else
            GameTooltip:SetText(b.label, b.r, b.g, b.b)
        end
    end
    AddReason(b, 1, 0.2, 0)
    GameTooltip:Show()
end

local function Button_OnLeave()
    focus = nil
    GameTooltip:Hide()
end

local ROLL_NAMES = {
    [ROLL_PASS] = PASS or "Pass", [ROLL_NEED] = NEED or "Need", [ROLL_GREED] = GREED or "Greed",
    [ROLL_DE] = ROLL_DISENCHANT or "Disenchant", [ROLL_TRANSMOG] = "Greed or Transmog",
}
GL.ROLL_NAMES = ROLL_NAMES
GL.RULE_CHOICES = { { value = ROLL_NEED, label = ROLL_NAMES[ROLL_NEED] }, { value = ROLL_GREED, label = ROLL_NAMES[ROLL_GREED] } }
if HAS_TRANSMOG then GL.RULE_CHOICES[#GL.RULE_CHOICES + 1] = { value = ROLL_TRANSMOG, label = ROLL_NAMES[ROLL_TRANSMOG] } end
if HAS_DISENCHANT then GL.RULE_CHOICES[#GL.RULE_CHOICES + 1] = { value = ROLL_DE, label = ROLL_NAMES[ROLL_DE] } end
GL.RULE_CHOICES[#GL.RULE_CHOICES + 1] = { value = ROLL_PASS, label = ROLL_NAMES[ROLL_PASS] }
GL.RULE_CAP = RULE_CAP

function GL.Rules()
    local s = LootProConfig and LootProConfig.groupLoot
    return s and s.rules or EMPTY
end

local function RuleIndex(id)
    for i, e in ipairs(GL.Rules()) do
        if e.id == id then return i end
    end
end

function GL.RuleFor(id)
    local i = id and RuleIndex(id)
    return i and GL.Rules()[i].roll or nil
end

-- A typed or shift-clicked entry replaces the rule an item already has, so changing an item's roll needs no remove first.
function GL.RuleAdd(text, roll)
    local rules = cfg().rules
    text = text and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if text == "" then return false, "empty" end
    if text:find("|Hcurrency:", 1, true) then return false, "item" end
    local id = tonumber(text:match("|Hitem:(%d+)")) or (text:match("^%d+$") and tonumber(text))
    if not id then return false, "item" end
    roll = roll or cfg().addRoll or ROLL_GREED
    local i = RuleIndex(id)
    if i then
        rules[i].roll = roll
        return true, rules[i]
    end
    if #rules >= RULE_CAP then return false, "full" end
    local entry = {
        id = id, roll = roll,
        label = text:match("|h%[(.-)%]|h") or (_GetItemInfo and _GetItemInfo(id)) or ("Item #" .. id),
        icon = _GetItemInfoInstant and select(5, _GetItemInfoInstant(id)) or nil,
    }
    rules[#rules + 1] = entry
    return true, entry
end

function GL.RuleRemove(index)
    local rules = cfg().rules
    if index and rules[index] then
        table.remove(rules, index)
        return true
    end
    return false
end

local function Say(msg)
    print("|cFF00FF00[LootPro]|r " .. msg)
end

function GL.ToggleRule(link, roll)
    if not link or secret(link) then return end
    local id = _GetItemInfoInstant(link)
    if not id then return end
    local i = RuleIndex(id)
    if i and GL.Rules()[i].roll == roll then
        GL.RuleRemove(i)
        Say(("Auto roll rule removed for %s."):format(link))
    else
        local ok, reason = GL.RuleAdd(link, roll)
        if ok then
            Say(("Auto roll: %s on %s."):format(ROLL_NAMES[roll], link))
        elseif reason == "full" then
            Say(("The auto roll list is full (%d)."):format(RULE_CAP))
        end
    end
    if ns.Settings and ns.Settings.Redraw then ns.Settings.Redraw() end
end

local MASTER_LOOT = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter
local function MasterLoot()
    local get = C_PartyInfo and C_PartyInfo.GetLootMethod
    if MASTER_LOOT and get then
        local ok, method = pcall(get)
        return ok and method == MASTER_LOOT
    end
    if GetLootMethod then
        local ok, method = pcall(GetLootMethod)
        return ok and method == "master"
    end
    return false
end

local function yes(v)
    return not secret(v) and v and true or false
end

-- Need needs its own switch, and a Greed or Transmog rule takes whichever of the two the item offers.
local function AutoChoice(link, canNeed, canGreed, canDE, canTransmog)
    local s = cfg()
    if not s.autoRoll or not link or secret(link) or MasterLoot() then return nil end
    local roll = GL.RuleFor(_GetItemInfoInstant(link))
    if roll == ROLL_PASS then return ROLL_PASS end
    if roll == ROLL_NEED then return (yes(canNeed) and s.autoNeed) and ROLL_NEED or nil end
    if roll == ROLL_GREED then return yes(canGreed) and ROLL_GREED or nil end
    if roll == ROLL_DE then return yes(canDE) and ROLL_DE or nil end
    if roll == ROLL_TRANSMOG then
        if yes(canTransmog) then return ROLL_TRANSMOG end
        return yes(canGreed) and ROLL_GREED or nil
    end
    return nil
end

local function Keep(f, choice)
    local s = cfg()
    if s.afterRoll == "CLOSE" or not (f.test or HAS_RESULTS) then return false end
    if f.quality and f.quality < (s.minQuality or 2) then return false end
    if s.afterRoll == "UNLESS_PASS" and (choice == nil or choice == ROLL_PASS) then return false end
    return true
end

local function Button_OnClick(b)
    local f = b.bar
    local choice = b.rollAs or b.roll
    if IsShiftKeyDown() then
        GL.ToggleRule(f.link, choice)
        return
    end
    f.myChoice = choice
    if f.test then
        local me = MyPick(f)
        if me then me.choice, me.roll = choice, choice ~= ROLL_PASS and f.myRoll or nil end
        -- Retail closes the roll the moment you choose, while Classic keeps it open until it ends.
        if DROP_RESULTS then
            GL.RollEnded(f)
        elseif Keep(f, choice) then
            GL.Hold(f, false)
        else
            GL.ReleaseBar(f)
        end
        return
    end
    RollOnLoot(f.rollID, choice)
end

local function Bar_OnEnter(f)
    focus = f
    if not f.link then
        if not f.picks or #f.picks == 0 then return end
        GameTooltip:SetOwner(f.iconFrame, "ANCHOR_TOPLEFT", 28, 0)
        GameTooltip:SetText(f.nameText:GetText() or "", f.qr, f.qg, f.qb)
        AddAllPickLines(f)
        GameTooltip:Show()
        return
    end
    GameTooltip:SetOwner(f.iconFrame, "ANCHOR_TOPLEFT", 28, 0)
    pcall(GameTooltip.SetHyperlink, GameTooltip, f.link)
    local b = f.buttons
    if b.need.reason then AddReason(b.need, 1, 0.2, 0) end
    if b.greed.reason and b.greed.reason ~= b.need.reason then AddReason(b.greed, 0.8, 0.1, 0) end
    if b.disenchant and b.disenchant.reason then AddReason(b.disenchant, 0.6, 0.05, 0) end
    AddAllPickLines(f)
    if IsShiftKeyDown() and GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem() end
    if IsModifiedClick("DRESSUP") then ShowInspectCursor() else ResetCursor() end
    GameTooltip:Show()
end

local function Bar_OnLeave()
    focus = nil
    GameTooltip:Hide()
    ResetCursor()
end

local function Bar_OnClick(f)
    local link = f.link
    if not link then return end
    if IsModifiedClick("DRESSUP") then
        DressUpItemLink(link)
    elseif not HandleModifiedItemClick(link) and IsModifiedClick("CHATLINK") then
        local openChat = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
        if openChat then openChat(link) end
    end
end

local function Bar_OnDragStart()
    if not LootProConfig.locked and anchor then anchor:StartMoving() end
end

local function Bar_OnDragStop()
    if anchor then
        local h = anchor:GetScript("OnDragStop")
        if h then h(anchor) end
    end
end

local function TestTick(f, now)
    local changed
    for _, p in ipairs(f.picks or EMPTY) do
        if p.at and now >= p.at then
            p.choice, p.roll, p.at = p.planned, p.plannedRoll, nil
            changed = true
        end
    end
    if not changed then return end
    if f.held then RenderHeld(f) else RenderCounts(f) end
    RefreshFocus(f)
end

local function Timer_OnUpdate(timer)
    local f = timer.owner
    local now = GetTime()
    if f.over then
        if now >= f.overUntil then GL.ReleaseBar(f) end
        return
    end
    if f.test then TestTick(f, now) end
    if f.held then
        if f.test and now >= f.resultAt then
            local top = TopPick(f.picks)
            if top then top.won = true end
            GL.Complete(f, top)
            return
        end
        if now > f.holdUntil then
            GL.ReleaseBar(f)
            return
        end
        if f.closed then return end
    end
    local remaining = f.expires - now
    if f.test then
        if remaining <= 0 then
            GL.RollEnded(f)
            return
        end
    elseif RollTimeLeft(f.rollID) == 0 or remaining < -4 then
        f.ended = f.ended or now
        -- Rolling closes the roll on retail without a cancel, and the time left drops to 0 a moment later.
        if now - f.ended > 1 or remaining < -4 then
            GL.RollEnded(f)
            return
        end
    end
    local fraction = max(0, min(remaining / f.length, 1))
    timer:SetValue(max(remaining, 0))
    timer.spark:SetPoint("CENTER", timer, "LEFT", fraction * timer:GetWidth(), 0)
    if cfg().urgent then
        local r, g, b = UrgentRGB(fraction, f.qr, f.qg, f.qb)
        timer:SetStatusBarColor(r, g, b, FILL_ALPHA)
        PaintBorder(f, UrgentRGB(fraction, f.br, f.bg, f.bb))
    end
    if f.timeShown then
        local secs = ceil(max(remaining, 0))
        if secs ~= f.lastSecs then
            f.lastSecs = secs
            f.timeText:SetText(secs)
        end
    end
end

local function NewButton(f, spec)
    local b = CreateFrame("Button", nil, f)
    for k, v in pairs(spec) do b[k] = v end
    b.bar = f
    PaintArt(b)
    b.special = b:CreateTexture(nil, "OVERLAY")
    b.special:SetAllPoints(b)
    b.special:SetAlpha(0.5)
    b.count = b:CreateFontString(nil, "OVERLAY")
    b.count:SetPoint("CENTER", 0, 0)
    b:SetMotionScriptsWhileDisabled(true)
    b:SetScript("OnEnter", Button_OnEnter)
    b:SetScript("OnLeave", Button_OnLeave)
    b:SetScript("OnClick", Button_OnClick)
    return b
end

local function BuildBar()
    local f = CreateFrame("Button", nil, anchor, "BackdropTemplate")
    f:SetBackdrop(ROW_BACKDROP)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnEnter", Bar_OnEnter)
    f:SetScript("OnLeave", Bar_OnLeave)
    f:SetScript("OnClick", Bar_OnClick)
    f:SetScript("OnDragStart", Bar_OnDragStart)
    f:SetScript("OnDragStop", Bar_OnDragStop)

    local iconFrame = CreateFrame("Button", nil, f, "BackdropTemplate")
    iconFrame:EnableMouse(false)
    iconFrame:SetPoint("LEFT", 4, 0)
    iconFrame:SetSize(32, 32)
    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.iconFrame, f.icon = iconFrame, icon
    f.ilvlText = iconFrame:CreateFontString(nil, "OVERLAY")
    f.ilvlText:SetPoint("TOPLEFT", 3, -3)
    f.bindText = iconFrame:CreateFontString(nil, "OVERLAY")
    f.bindText:SetPoint("BOTTOM", 0, 2)
    f.timeText = iconFrame:CreateFontString(nil, "OVERLAY")
    f.timeText:SetPoint("CENTER", 0, 1)
    f.countText = iconFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    f.countText:SetPoint("BOTTOMRIGHT", -2, 2)

    local mg = GetMasqueGroup()
    if mg and pcall(mg.AddButton, mg, iconFrame, { Icon = icon, Count = f.countText }) then
        f.masqued = true
        iconFrame._skinnedSize = 32
    else
        iconFrame:SetBackdrop(ICON_BACKDROP)
    end

    local timer = CreateFrame("StatusBar", nil, f)
    timer:SetPoint("LEFT", iconFrame, "RIGHT", 2, 0)
    timer:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    timer.owner = f
    timer:SetScript("OnUpdate", Timer_OnUpdate)
    local spark = timer:CreateTexture(nil, "OVERLAY")
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetWidth(14)
    timer.spark = spark
    f.timer = timer

    -- Child frames draw above their parent's regions, so the text sits on its own layer above the timer fill.
    local host = CreateFrame("Frame", nil, f)
    host:SetAllPoints(timer)
    host:SetFrameLevel(timer:GetFrameLevel() + 2)
    f.nameText = host:CreateFontString(nil, "OVERLAY")
    f.nameText:SetJustifyH("LEFT")
    f.nameText:SetWordWrap(false)
    f.statusText = host:CreateFontString(nil, "OVERLAY")
    f.statusText:SetJustifyH("LEFT")
    f.statusText:SetWordWrap(false)
    f.statusText:Hide()

    f.buttons, f.order = {}, {}
    for i, spec in ipairs(BUTTON_SPECS) do
        local b = NewButton(f, spec)
        b:SetFrameLevel(timer:GetFrameLevel() + 3)
        f.buttons[spec.key] = b
        f.order[i] = b
    end
    f.free = true
    return f
end

local function AcquireBar()
    for _, f in ipairs(pool) do
        if f.free then
            f.free = false
            return f
        end
    end
    local f = BuildBar()
    pool[#pool + 1] = f
    f.free = false
    return f
end

local function LayoutStack()
    if not anchor then return end
    local s = cfg()
    local up = s.grow ~= "DOWN"
    local prev = anchor
    for i, f in ipairs(active) do
        f:ClearAllPoints()
        local x = i > 1 and (s.offset or 0) or 0
        local gap = i > 1 and (s.spacing or 2) or 0
        if up then
            f:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", x, gap)
        else
            f:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", x, -gap)
        end
        prev = f
    end
end

-- Transmog replaces Greed when an item offers it. With the Transmog button hidden, Greed rolls Transmog instead, so the roll is the same.
local function ApplyGreedTransmog(f)
    local b = f.buttons
    local greed, transmog = b.greed, b.transmog
    local merged = transmog and cfg().hideTransmog
    greed.rollAs = (merged and f.canTransmog) and ROLL_TRANSMOG or nil
    greed.reason = (not greed.rollAs and f.reasonGreed ~= 0) and f.reasonGreed or nil
    if merged then
        ToggleButton(greed, f.canGreed or f.canTransmog)
    else
        ToggleButton(greed, f.canGreed and not f.canTransmog)
    end
    if transmog then
        ToggleButton(transmog, f.canTransmog)
        transmog:SetShown(not merged and not f.buttonsHidden)
    end
end

local function LayoutBar(f)
    local s = cfg()
    local size = s.buttonSize or 28
    local h = max(24, size + 8, (s.fontSize or 12) + 10)
    f:SetSize(s.width or 325, h)
    f.iconFrame:SetSize(h - 8, h - 8)
    -- Masque skins at the button's size, so a resized icon is skinned again
    if f.masqued and f.iconFrame._skinnedSize ~= h - 8 then
        f.iconFrame._skinnedSize = h - 8
        local mg = GetMasqueGroup()
        if mg then pcall(mg.ReSkin, mg, f.iconFrame) end
    end
    f.timer:SetHeight(h - 8)
    f.timer.spark:SetHeight((h - 8) * 2)
    local prev
    local merged = f.buttons.transmog and s.hideTransmog
    for _, b in ipairs(f.order) do
        b:SetSize(size, size)
        b:ClearAllPoints()
        if not (merged and b.key == "transmog") then
            if prev then
                b:SetPoint("LEFT", prev, "RIGHT", BUTTON_GAP, 0)
            else
                b:SetPoint("LEFT", f.timer, "LEFT", 2, 0)
            end
            prev = b
        end
    end
    f.nameText:ClearAllPoints()
    f.nameText:SetPoint("LEFT", prev, "RIGHT", 4, 0)
    f.nameText:SetPoint("RIGHT", f.timer, "RIGHT", -4, 0)
    f.statusText:ClearAllPoints()
    f.statusText:SetPoint("LEFT", f.timer, "LEFT", 4, 0)
    f.statusText:SetPoint("RIGHT", prev, "RIGHT", 2, 0)
end

local function StyleBar(f)
    local s = cfg()
    local path, flags = FontArgs()
    local size = s.fontSize or 12
    SetFont(f.nameText, path, size, flags)
    SetFont(f.statusText, path, size, flags)
    SetFont(f.timeText, path, size, "OUTLINE")
    SetFont(f.ilvlText, path, 8, "OUTLINE")
    SetFont(f.bindText, path, 8, "THICKOUTLINE")
    for _, b in ipairs(f.order) do SetFont(b.count, path, size, "OUTLINE") end
    local bg = s.background
    f:SetBackdropColor(bg.r, bg.g, bg.b, bg.a or 0.85)
    f.timer:SetStatusBarTexture(BarTexture())
    if f.rollID then
        f.br, f.bg, f.bb = BorderRGB(f)
        PaintBorder(f, f.br, f.bg, f.bb)
        f.timer:SetStatusBarColor(f.qr, f.qg, f.qb, FILL_ALPHA)
        f.ilvlText:SetShown(s.itemLevel and true or false)
        f.timeShown = s.timeLeft and true or false
        f.timeText:SetShown(f.timeShown)
        f.lastSecs = nil
        ApplyGreedTransmog(f)
        if f.over then
            RenderOver(f)
        elseif f.held then
            RenderHeld(f)
        else
            RenderCounts(f)
        end
    end
end

local function HideButtons(f, hidden)
    f.buttonsHidden = hidden
    for _, b in ipairs(f.order) do b:SetShown(not hidden) end
    if not hidden then ApplyGreedTransmog(f) end
    f.statusText:SetShown(hidden)
end

local function ClearResults(f)
    if f.dropKey and dropBars[f.dropKey] == f then dropBars[f.dropKey] = nil end
    f.held, f.closed, f.over, f.myChoice, f.leader, f.winner, f.dropKey = nil, nil, nil, nil, nil, nil, nil
    f.heldAt, f.holdUntil, f.overUntil, f.resultAt = nil, nil, nil, nil
    if f.picks then wipe(f.picks) end
end

function GL.ReleaseBar(f)
    if f.free then return end
    f.free = true
    f:Hide()
    if focus == f or (focus and focus.bar == f) then
        focus = nil
        GameTooltip:Hide()
    end
    local id = f.rollID
    if id then
        if rolls[id] == f then rolls[id] = nil end
        tests[id] = nil
    end
    for i = #active, 1, -1 do
        if active[i] == f then table.remove(active, i) end
    end
    ClearResults(f)
    local sample, index = f.sample, f.sampleIndex
    f.rollID, f.link, f.test, f.ended, f.sample, f.sampleIndex = nil, nil, nil, nil, nil, nil
    for _, b in ipairs(f.order) do
        b.special:SetTexture(nil)
        SetCount(b, 0)
    end
    LayoutStack()
    if sample and testOn then
        local gen = testGen
        C_Timer.After(TEST_RESPAWN, function()
            if testOn and testGen == gen then GL.StartSample(sample, index) end
        end)
    end
end

function GL.Hold(f, closed)
    local now = GetTime()
    f.held, f.closed, f.heldAt = true, closed, now
    HideButtons(f, true)
    if f.test then
        f.resultAt = now + TEST_RESULT_DELAY
        f.holdUntil = f.resultAt + 1
    elseif DROP_RESULTS then
        f.holdUntil = now + (f.dropKey and HOLD_DROP or HOLD_UNMATCHED)
    else
        f.holdUntil = max(f.expires, now) + HOLD_AFTER_END
    end
    if closed then PaintClosed(f) end
    RenderHeld(f)
    if DROP_RESULTS and not f.test and not f.dropKey then GL.ScanDrops() end
    RefreshFocus(f)
end

-- The roll is closed for you: you rolled on retail, or its time ran out. Classic bars held since your pick keep waiting for the result.
function GL.RollEnded(f)
    if f.over then return end
    if f.held then
        if not f.closed then
            f.closed = true
            if not f.test then f.holdUntil = max(f.holdUntil, GetTime() + HOLD_AFTER_END) end
            PaintClosed(f)
        end
        return
    end
    if Keep(f, f.myChoice) then GL.Hold(f, true) else GL.ReleaseBar(f) end
end

local function PostResult(f, winner)
    if not cfg().feedLine or not addon.PostLootText then return end
    local item = f.link or f.itemName or "?"
    local text
    if not winner then
        text = ("Everyone passed on %s"):format(item)
    else
        local how = winner.choice == ROLL_TRANSMOG and TRANSMOG_LABEL or ROLL_NAMES[winner.choice]
        local suffix = ""
        if how then suffix = winner.roll and (" (%s %d)"):format(how, winner.roll) or (" (%s)"):format(how) end
        if winner.me then
            text = ("You won %s%s"):format(item, suffix)
        else
            local name = winner.name
            if not name or secret(name) then
                name = UNKNOWN or "Unknown"
            else
                local r, g, b = ClassRGB(winner.class)
                name = ("|cFF%02x%02x%02x%s|r"):format(floor(r * 255), floor(g * 255), floor(b * 255), name:match("^[^%-]+") or name)
            end
            text = ("%s won %s%s"):format(name, item, suffix)
        end
    end
    local c = LootProConfig.colors and LootProConfig.colors.loot
    addon.PostLootText(text, c and c.r or 1, c and c.g or 1, c and c.b or 1)
end

function GL.Complete(f, winner)
    if f.over then return end
    if not f.held and not Keep(f, f.myChoice) then
        GL.ReleaseBar(f)
        return
    end
    local s = cfg()
    f.over, f.held, f.winner = true, nil, winner
    HideButtons(f, true)
    PaintClosed(f)
    RenderOver(f)
    f.overUntil = GetTime() + ((winner and winner.me) and (s.wonStay or 20) or (s.lostStay or 10))
    PostResult(f, winner)
    RefreshFocus(f)
end

local function ReleaseAll()
    for i = #active, 1, -1 do GL.ReleaseBar(active[i]) end
end

local function RetryWhenLoaded(id, full)
    local link = RollLink(id)
    local itemID = link and not secret(link) and _GetItemInfoInstant(link)
    if not (itemID and Item and pending[id] ~= itemID) then return end
    pending[id] = itemID
    Item:CreateFromItemID(itemID):ContinueOnItemLoad(function()
        if pending[id] ~= itemID then return end
        pending[id] = nil
        local left = RollTimeLeft(id)
        if left > 0 then GL.StartRoll(id, left, true, full) end
    end)
end

function GL.StartRoll(id, length, ongoing, full)
    if not GL.Active() then return end
    local test = tests[id] ~= nil
    if not test then
        local closedAt = closedEarly[id]
        closedEarly[id] = nil
        -- GetTime holds still within a frame, so a cancel from earlier in this frame matches.
        if closedAt == GetTime() or RollTimeLeft(id) == 0 then return end
    end

    local icon, name, count, quality, bop, canNeed, canGreed, canDE, reasonNeed, reasonGreed, reasonDE, deSkill, canTransmog = RollInfo(id)
    -- Test with not, since comparing a secret name is a blocked operation. A nil name is only an uncached item.
    if not name or secret(name) then
        if not secret(name) then RetryWhenLoaded(id, full or (not ongoing and length) or nil) end
        return
    end
    pending[id] = nil
    if rolls[id] then GL.ReleaseBar(rolls[id]) end

    local link = RollLink(id)
    if secret(link) then link = nil end
    if secret(quality) then quality = nil end
    autoRolled[id] = nil
    local auto = not test and AutoChoice(link, canNeed, canGreed, canDE, canTransmog) or nil
    -- A pass rule is the item you never want to see, so it rolls without a bar.
    if auto == ROLL_PASS then
        autoRolled[id] = true
        RollOnLoot(id, ROLL_PASS)
        return
    end

    local start = length or 0
    if ongoing then
        -- After a reload or a wait for the item's data only the time left is known, so the full length comes from the game, else the usual one.
        if not full and _GetLootRollDuration then
            local ok, d = pcall(_GetLootRollDuration, id)
            if ok and not secret(d) and type(d) == "number" and d > 0 then full = d end
        end
        length = full or (quality == 2 and 60000 or 180000)
        if start > length then length = start end
    end

    local f = AcquireBar()
    ClearResults(f)
    f.timer.spark:Show()
    f.rollID, f.test, f.link, f.ended = id, test, link, nil
    f.length = max(length / 1000, 0.1)
    f.expires = GetTime() + start / 1000
    f.quality = quality
    f.qr, f.qg, f.qb = QualityRGB(quality)
    f.canNeed, f.canGreed, f.canDE, f.canTransmog = canNeed, canGreed, canDE, canTransmog
    f.reasonGreed = reasonGreed

    local s = cfg()
    local itemID = link and _GetItemInfoInstant(link)
    f.itemID, f.itemName = itemID, name
    f.watched = (itemID or name) and addon.WatchMatch and addon:WatchMatch(itemID, name) and true or false
    local pawn = link and PawnUpgrade(link, itemID) or false
    f.upgrade = pawn or (link and addon.IsUpgrade and addon:IsUpgrade(itemID, link)) or false
    f.newLook = link and addon.IsNewAppearance and addon:IsNewAppearance(link) or false
    -- A new bar's strings have no font until styled, and SetText on them throws
    LayoutBar(f)
    StyleBar(f)

    local text = name
    if s.prefix and link then
        local eq = f.upgrade or CanEquip(link)
        if eq then
            local mark = (f.upgrade and s.prefixUpgrade or s.prefixEquip) or ""
            text = ("|cFF%s%s|r%s"):format(f.upgrade and "44FF22" or "BBBBBB", mark:gsub("|", "||"), name)
        end
        if pawn then
            local target = canNeed and f.buttons.need or f.buttons.greed
            target.special:SetTexture(PAWN_ARROW)
        end
    end
    f.nameText:SetText(text)
    f.nameText:SetTextColor(f.qr, f.qg, f.qb)
    f.icon:SetTexture(icon)
    f.countText:SetText((count and not secret(count) and count > 1) and count or "")
    f.bindText:SetText(bop and "|cffff4422BoP|r" or "")
    local ilvl = link and _GetDetailedItemLevelInfo and _GetDetailedItemLevelInfo(link)
    f.ilvlText:SetText((ilvl and ilvl > 1) and ilvl or "")

    local b = f.buttons
    ToggleButton(b.need, canNeed)
    b.need.reason = reasonNeed ~= 0 and reasonNeed or nil
    if b.disenchant then
        ToggleButton(b.disenchant, canDE)
        b.disenchant.reason = reasonDE ~= 0 and reasonDE or nil
        b.disenchant.skill = deSkill ~= 0 and deSkill or nil
    end
    HideButtons(f, false)
    f.statusText:SetText("")

    f.timer:SetMinMaxValues(0, f.length)
    f.timer:SetValue(start / 1000)
    active[#active + 1] = f
    rolls[id] = f
    f:Show()
    LayoutStack()
    if auto then
        f.myChoice = auto
        autoRolled[id] = true
        RollOnLoot(id, auto)
    end
    return f
end

local function HideBlizzardRoll(frame)
    if not suppressing then return end
    frame:Hide()
    if GroupLootContainer and GroupLootContainer_RemoveFrame then
        GroupLootContainer_RemoveFrame(GroupLootContainer, frame)
    end
end

-- Blizzard opens roll frames from its own event router on every flavor, out of reach, so each frame is hidden as it shows. GroupLootContainer itself is left alone because bonus rolls anchor into it.
local function HookBlizzardFrames()
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local frame = _G["GroupLootFrame" .. i]
        if frame then
            if not hookedFrames[frame] then
                hookedFrames[frame] = true
                hooksecurefunc(frame, "Show", HideBlizzardRoll)
            end
            if suppressing and frame:IsShown() then HideBlizzardRoll(frame) end
        end
    end
end

local function OpenBlizzardRoll(id, left)
    if GroupLootContainer_AddRoll then
        pcall(GroupLootContainer_AddRoll, id, left)
    elseif GroupLootFrame_OpenNewFrame then
        pcall(GroupLootFrame_OpenNewFrame, id, left)
    end
end

local function PickUpRunningRolls()
    if not IsInGroup() then return end
    for id = 1, 300 do
        local left = RollTimeLeft(id)
        if left > 0 and left < 300000 and not rolls[id] then GL.StartRoll(id, left, true) end
    end
    if DROP_RESULTS then GL.ScanDrops() end
end

local function SetSuppressed(on)
    if on == suppressing then return end
    if on then
        suppressing = true
        HookBlizzardFrames()
        PickUpRunningRolls()
    else
        local handBack = {}
        for id, f in pairs(rolls) do
            if not f.test then handBack[id] = true end
        end
        ReleaseAll()
        suppressing = false
        for id in pairs(handBack) do
            local left = RollTimeLeft(id)
            if left > 0 then OpenBlizzardRoll(id, left) end
        end
    end
end

local function SaveAnchor(self)
    self:StopMovingOrSizing()
    if not addon:IsReady() then return end
    local s = cfg()
    local p, _, rp, x, y = self:GetPoint()
    s.point, s.relativePoint, s.x, s.y = p, rp or p, x, y
end

local function BuildAnchor()
    anchor = CreateFrame("Frame", "LootProRollAnchor", UIParent, "BackdropTemplate")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor:SetFrameStrata("MEDIUM")
    anchor:RegisterForDrag("LeftButton")
    anchor:SetScript("OnDragStart", anchor.StartMoving)
    anchor:SetScript("OnDragStop", SaveAnchor)
    anchor:SetBackdrop(ANCHOR_BACKDROP)
    anchor.label = anchor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    anchor.label:SetPoint("CENTER")
    anchor.label:SetText("GROUP ROLLS")
end

-- The saved offsets are in the anchor's own scaled units, so rescale them or the stack slides as it resizes.
function GL.SetScale(scale)
    local s = cfg()
    local old = s.scale or 1
    if old == scale then return end
    local ratio = old / scale
    s.x, s.y = (s.x or 0) * ratio, (s.y or 0) * ratio
    s.scale = scale
    GL.Apply()
end

function GL.Apply()
    if not addon:IsReady() or not LootProConfig.groupLoot then return end
    local on = GL.Active()
    if not anchor then
        if not on then return end
        BuildAnchor()
    end
    if not on then
        testOn = false
        SetSuppressed(false)
        ReleaseAll()
        anchor:Hide()
        return
    end
    local s = cfg()
    anchor:SetScale(s.scale or 1)
    anchor:SetSize(s.width or 325, 22)
    anchor:ClearAllPoints()
    anchor:SetPoint(s.point or "CENTER", UIParent, s.relativePoint or s.point or "CENTER", s.x or 0, s.y or 0)
    if LootProConfig.locked then
        anchor:SetBackdropColor(0, 0, 0, 0)
        anchor:SetBackdropBorderColor(0, 0, 0, 0)
        anchor:EnableMouse(false)
        anchor.label:Hide()
    else
        anchor:SetBackdropColor(0, 0, 0, 0.7)
        anchor:SetBackdropBorderColor(1, 1, 1, 1)
        anchor:EnableMouse(true)
        anchor.label:Show()
    end
    anchor:Show()
    SetSuppressed(true)
    for _, f in ipairs(active) do
        LayoutBar(f)
        StyleBar(f)
    end
    LayoutStack()
end
addon.ApplyGroupLoot = GL.Apply

local SAMPLES_RETAIL = {
    { 249288, true, true, true }, { 258412, true, true, true }, { 249805, true, false, true }, { 193701, false, true, true },
}
local SAMPLES_CLASSIC = {
    { 17204, true, true, true }, { 2244, false, true, true }, { 18332, false, false, true }, { 14256, false, true, true },
}
-- Forever runs the retail engine, but its server never resolves retail items.
local SAMPLES = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE and SAMPLES_RETAIL or SAMPLES_CLASSIC
for _, t in ipairs(SAMPLES) do
    if _GetItemInfo then _GetItemInfo(t[1]) end
end

local TEST_PLAYERS = {
    { "Thalindra", "PRIEST", "HEALER" }, { "Brakka", "WARRIOR", "TANK" }, { "Vexis", "MAGE", "DAMAGER" }, { "Orrin", "HUNTER", "DAMAGER" },
}
local TEST_PICKS = {
    { ROLL_NEED, ROLL_GREED, ROLL_PASS, ROLL_TRANSMOG },
    { ROLL_GREED, ROLL_PASS, ROLL_GREED, ROLL_PASS },
    { ROLL_PASS, ROLL_TRANSMOG, ROLL_GREED, ROLL_PASS },
    { ROLL_PASS, ROLL_PASS, ROLL_PASS, ROLL_PASS },
}

function GL.StartSample(t, i)
    local name, link, quality, _, _, _, _, _, _, icon = _GetItemInfo(t[1])
    if not name then
        icon = _GetItemInfoInstant and select(5, _GetItemInfoInstant(t[1]))
        name, quality = "Sample Item " .. i, 4 - (i % 2)
    end
    testSeq = testSeq + 1
    local id = TEST_BASE + testSeq
    local transmog = HAS_TRANSMOG and (i % 2 == 1) or nil
    tests[id] = {
        icon = icon or 134400, name = name, link = link, count = (i == 4) and 3 or 1, quality = quality,
        bop = t[2], need = t[3], greed = t[4], de = HAS_DISENCHANT, transmog = transmog,
    }
    local f = GL.StartRoll(id, (20 + i * 8) * 1000)
    if not f then
        tests[id] = nil
        return
    end
    f.sample, f.sampleIndex = t, i
    f.myRoll = 1 + (i * 29 + 13) % 100
    local picks, now = f.picks or {}, GetTime()
    f.picks = picks
    for j, pl in ipairs(TEST_PLAYERS) do
        local c = TEST_PICKS[i][j]
        if c == ROLL_TRANSMOG and not transmog then c = ROLL_GREED end
        local p = SetPick(picks, j, pl[1], pl[2], nil, nil, false, false)
        p.role, p.planned, p.at = pl[3], c, now + j * TEST_PICK_GAP
        p.plannedRoll = c ~= ROLL_PASS and 1 + (i * 41 + j * 67) % 100 or nil
    end
    local me = SetPick(picks, #TEST_PLAYERS + 1, UnitName("player") or "You", select(2, UnitClass("player")), nil, nil, true, false)
    if _UnitGroupRolesAssigned then me.role = _UnitGroupRolesAssigned("player") end
    RenderCounts(f)
end

function GL.SetTest(on)
    testOn = false
    testGen = testGen + 1
    for _, f in ipairs(active) do
        if f.test then f.releaseMe = true end
    end
    for i = #active, 1, -1 do
        if active[i].releaseMe then
            active[i].releaseMe = nil
            GL.ReleaseBar(active[i])
        end
    end
    if on and GL.Active() then
        testOn = true
        for i, t in ipairs(SAMPLES) do GL.StartSample(t, i) end
    end
end
addon.GroupLootTest = GL.SetTest

local function DropKey(encounterID, listID)
    return encounterID .. ":" .. listID
end

-- Roll IDs and loot list IDs share no key, so a drop finds its bar by item, oldest bar first for repeated drops. A finished drop only finds a bar already waiting on a result.
local function MatchDrop(key, itemID, finished)
    local f = dropBars[key]
    if f and f.dropKey == key and not f.free then return f end
    dropBars[key] = nil
    if not itemID then return nil end
    local best
    for _, b in ipairs(active) do
        if not b.test and not b.dropKey and not b.over and b.itemID == itemID and (b.held or not finished)
            and (not best or b.rollID < best.rollID) then
            best = b
        end
    end
    if best then
        best.dropKey = key
        dropBars[key] = best
        if best.held then best.holdUntil = best.heldAt + HOLD_DROP end
    end
    return best
end

local function DropPicks(f, infos)
    local picks = f.picks or {}
    f.picks = picks
    local n = 0
    for _, info in ipairs(type(infos) == "table" and infos or EMPTY) do
        local state = info.state
        if not secret(state) then
            local roll, me, won = info.roll, info.isSelf, info.isWinner
            n = n + 1
            SetPick(picks, n, info.playerName, info.playerClass, STATE_CHOICE[state],
                not secret(roll) and roll or nil, not secret(me) and me, not secret(won) and won)
        end
    end
    for i = #picks, n + 1, -1 do picks[i] = nil end
end

local function DropPlayer(f, key, info, won)
    if type(info) ~= "table" then return nil end
    local p = f[key] or {}
    f[key] = p
    local state, me, roll = info.state, info.isSelf, info.roll
    p.name, p.class = info.playerName, info.playerClass
    p.choice = not secret(state) and STATE_CHOICE[state] or nil
    p.me = not secret(me) and me and true or false
    p.won, p.roll, p.role = won, not secret(roll) and roll or nil, nil
    return p
end

function GL.ProcessDrop(encounterID, listID, drop)
    if type(drop) ~= "table" or secret(encounterID) or secret(listID) then return end
    local link = drop.itemHyperlink
    local itemID = link and not secret(link) and _GetItemInfoInstant(link) or nil
    local allPassed = drop.allPassed
    if secret(allPassed) then allPassed = false end
    local finished = drop.winner ~= nil or allPassed
    local f = MatchDrop(DropKey(encounterID, listID), itemID, finished)
    if not f or f.over then return end
    DropPicks(f, drop.rollInfos)
    local mine = MyPick(f)
    if mine and mine.choice ~= nil then f.myChoice = mine.choice end
    if finished then
        GL.Complete(f, (not allPassed) and DropPlayer(f, "winPick", drop.winner, true) or nil)
        return
    end
    if f.held then
        if cfg().afterRoll == "UNLESS_PASS" and f.myChoice == ROLL_PASS then
            GL.ReleaseBar(f)
            return
        end
        f.leader = DropPlayer(f, "leadPick", drop.currentLeader, false)
        RenderHeld(f)
    else
        RenderCounts(f)
    end
    RefreshFocus(f)
end

-- A finished drop is skipped here, since an old one for the same item could hand its winner to a new roll.
function GL.ScanDrops()
    if not (HistoryEncounters and HistoryDrops) then return end
    local ok, encounters = pcall(HistoryEncounters)
    if not ok or type(encounters) ~= "table" then return end
    for _, e in ipairs(encounters) do
        local eid = e.encounterID
        if eid and not secret(eid) then
            local ok2, drops = pcall(HistoryDrops, eid)
            for _, d in ipairs(ok2 and type(drops) == "table" and drops or EMPTY) do
                local passed = d.allPassed
                local listID = d.lootListID or d.lootListKey
                if listID and d.winner == nil and (secret(passed) or not passed) then GL.ProcessDrop(eid, listID, d) end
            end
        end
    end
end

local function HistoryPicks(f, hid, n)
    local picks = f.picks or {}
    f.picks = picks
    n = (not secret(n) and n) or 0
    for pid = 1, n do
        local name, class, rollType, roll, won, me = HistoryPlayer(hid, pid)
        SetPick(picks, pid, name, class, rollType, roll, me, won)
    end
    for i = #picks, n + 1, -1 do picks[i] = nil end
end

local ev = CreateFrame("Frame")

function GL.START_LOOT_ROLL(id, length)
    GL.StartRoll(id, length)
end

function GL.CANCEL_LOOT_ROLL(id)
    pending[id] = nil
    autoRolled[id] = nil
    local f = rolls[id]
    -- Another addon can roll inside its own START_LOOT_ROLL handler, so this cancel can land before the bar exists.
    if not f and RollTimeLeft(id) > 0 then closedEarly[id] = GetTime() end
    if f and not f.test then GL.RollEnded(f) end
end

function GL.CANCEL_ALL_LOOT_ROLLS()
    wipe(pending)
    wipe(autoRolled)
    wipe(closedEarly)
    for i = #active, 1, -1 do
        local f = active[i]
        if not f.test and not f.over then GL.ReleaseBar(f) end
    end
end

function GL.LOOT_HISTORY_UPDATE_DROP(encounterID, listID)
    if not DROP_RESULTS or secret(encounterID) or secret(listID) then return end
    local ok, drop = pcall(HistoryDrop, encounterID, listID)
    if ok then GL.ProcessDrop(encounterID, listID, drop) end
end

function GL.LOOT_HISTORY_CLEAR_HISTORY()
    wipe(dropBars)
    for i = #active, 1, -1 do
        local f = active[i]
        f.dropKey = nil
        if f.held and not f.test then GL.ReleaseBar(f) end
    end
end

function GL.LOOT_HISTORY_ROLL_CHANGED(hid)
    if DROP_RESULTS or not HAS_RESULTS then return end
    local rollID, _, n = HistoryItem(hid)
    local f = rollID and rolls[rollID]
    if not f or f.test or f.over then return end
    HistoryPicks(f, hid, n)
    local mine = MyPick(f)
    if mine and mine.choice ~= nil then
        f.myChoice = mine.choice
        if not f.held then
            if Keep(f, mine.choice) then GL.Hold(f, false) else GL.ReleaseBar(f) end
            return
        end
    end
    if f.held then RenderHeld(f) else RenderCounts(f) end
    RefreshFocus(f)
end

-- The history keeps finished rolls whose ID was since reused, newest first, so only the first entry for an ID is current.
function GL.LOOT_HISTORY_ROLL_COMPLETE()
    if DROP_RESULTS or not (HAS_RESULTS and HistoryCount) then return end
    wipe(seenIDs)
    for hid = 1, HistoryCount() or 0 do
        local rollID, _, n, done, winnerIdx = HistoryItem(hid)
        if rollID and not seenIDs[rollID] then
            seenIDs[rollID] = true
            local f = rolls[rollID]
            if done and f and not f.test and not f.over then
                HistoryPicks(f, hid, n)
                local winner = winnerIdx and f.picks[winnerIdx]
                if not winner then
                    for _, p in ipairs(f.picks) do
                        if p.won then winner = p end
                    end
                end
                winner = winner or TopPick(f.picks)
                if winner then winner.won = true end
                GL.Complete(f, winner)
            end
        end
    end
    wipe(seenIDs)
end
GL.LOOT_ROLLS_COMPLETE = GL.LOOT_HISTORY_ROLL_COMPLETE

-- Only a roll Loot Pro made itself is confirmed, so a bind-on-pickup roll you click still asks you first.
function GL.CONFIRM_LOOT_ROLL(id, rollType)
    if not autoRolled[id] then return end
    autoRolled[id] = nil
    ConfirmLootRoll(id, rollType)
    if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_LOOT_ROLL") end
end

function GL.MODIFIER_STATE_CHANGED()
    if focus and focus:IsMouseOver() then
        local h = focus:GetScript("OnEnter")
        if h then h(focus) end
    end
end

function GL.PLAYER_ENTERING_WORLD()
    HookBlizzardFrames()
end

function GL.PLAYER_LOGIN()
    GetMasqueGroup()
    GL.Apply()
end

ev:SetScript("OnEvent", function(_, event, ...)
    local h = GL[event]
    if h then h(...) end
end)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "START_LOOT_ROLL", "CANCEL_LOOT_ROLL",
    "CANCEL_ALL_LOOT_ROLLS", "LOOT_HISTORY_UPDATE_DROP", "LOOT_HISTORY_CLEAR_HISTORY", "LOOT_HISTORY_ROLL_CHANGED",
    "LOOT_HISTORY_ROLL_COMPLETE", "LOOT_ROLLS_COMPLETE", "CONFIRM_LOOT_ROLL", "MODIFIER_STATE_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, event)
end
