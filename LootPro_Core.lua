local addonName, ns = ...
local addon = ns.addon
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
local DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"

local _tonumber, _tostring = tonumber, tostring
local _match, _format, _gsub, _find = string.match, string.format, string.gsub, string.find
local _select = select
local _wipe = wipe
local _GetTime = GetTime
local _After = C_Timer and C_Timer.After
local _NewTicker = C_Timer and C_Timer.NewTicker
local _GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
-- Every running-count read goes through here, since the arrival-time count, the live count and the dedup salt must cover the same storage or merging and dedup break.
local function OwnedCount(itemID)
    if not _GetItemCount then return nil end
    return _GetItemCount(itemID, true, false, true, true)
end
local _GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local _GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local _GetItemQualityByID = C_Item and C_Item.GetItemQualityByID
local _GetItemNameByID = C_Item and C_Item.GetItemNameByID
local _GetCurrencyInfo = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
local _RequestItemData = C_Item and C_Item.RequestLoadItemDataByID
local _GetNumLootItems = GetNumLootItems
local _GetLootSlotLink = GetLootSlotLink
local _GetLootSlotInfo = GetLootSlotInfo
local _GetQuestLogTitle = GetQuestLogTitle
local _GetNumQuestLeaderBoards = GetNumQuestLeaderBoards
local _GetQuestLogLeaderBoard = GetQuestLogLeaderBoard
-- 12.0 "secret values": guard before any string op on a CHAT_MSG payload (nil pre-12.0).
local _issecret = issecretvalue

local NEW_APPEARANCE_TAG = " |cff66ccff(new look)|r"
local UPGRADE_TAG = " |cff1eff00(upgrade)|r"

local FADE_SCALE_PER_LINE = 0.6
local FADE_SCALE_MAX = 30

addon._badFonts = addon._badFonts or {}
local _badFontCount = 0
local _BAD_FONT_LIMIT = 50
local function SafeSetFont(region, path, size, flags)
    local ok = pcall(region.SetFont, region, path, size, flags)
    if ok then return true end
    if not addon._badFonts[path or "?"] and _badFontCount < _BAD_FONT_LIMIT then
        addon._badFonts[path or "?"] = true
        _badFontCount = _badFontCount + 1
        print("|cFFFF6060[LootPro]|r Failed to load font '".._tostring(path).."', falling back to default.")
    end
    pcall(region.SetFont, region, DEFAULT_FONT, size, flags)
    return false
end

local function ToPattern(s)
    if not s then return nil end
    s = s:gsub("([%.%[%]%(%)%+%-%?%^%$])", "%%%1")
    s = s:gsub("%%s", "(.-)")
    s = s:gsub("%%d", "([%%d%%p%%s]+)")
    return s
end

local PAT_FACTION_UP   = ToPattern(_G.FACTION_STANDING_INCREASED or "Reputation with %s increased by %d.")
local PAT_FACTION_DOWN = ToPattern(_G.FACTION_STANDING_DECREASED or "Reputation with %s decreased by %d.")
-- 11.0+ account-wide (Warband) reputations use a differently-worded line ("Your Warband's reputation with...") that the base patterns cannot match. The globals are absent on Classic, so ToPattern returns nil there.
local PAT_FACTION_UP_AW   = ToPattern(_G.FACTION_STANDING_INCREASED_ACCOUNT_WIDE)
local PAT_FACTION_DOWN_AW = ToPattern(_G.FACTION_STANDING_DECREASED_ACCOUNT_WIDE)

local function LeadIn(fmt)
    if not fmt then return nil end
    local head = fmt:match("^(.-)%%s")
    if not head or head == "" then return nil end
    return head
end
local function EscapeLiteral(s)
    return (s:gsub("([%.%[%]%(%)%+%-%?%^%$%%])", "%%%1"))
end
-- Crafted and refunded items are the player's own without being loot, so they show as yours but never count.
local LOOT_PREFIX_PATS, OWN_HEADS = {}, {}
do
    local seen = {}
    local function add(fmt, own)
        local head = LeadIn(fmt)
        local pat = head and "^" .. EscapeLiteral(head)
        if pat and not seen[pat] then
            seen[pat] = true
            LOOT_PREFIX_PATS[#LOOT_PREFIX_PATS + 1] = pat
            OWN_HEADS[pat] = own
        end
    end
    for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "CURRENCY_GAINED", "LOOT_ITEM_SELF_MULTIPLE",
        "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_SELF", "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE" }) do
        add(_G[key])
    end
    for _, key in ipairs({ "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_REFUND",
        "LOOT_ITEM_REFUND_MULTIPLE" }) do
        add(_G[key], true)
    end
    for _, head in ipairs({ "You receive loot: ", "You receive item: ", "You receive currency: ", "You loot " }) do
        add(head .. "%s")
    end
end

-- Locale-aware: derive money patterns from the GOLD/SILVER/COPPER_AMOUNT globals so parsing works on non-English clients.
local function MoneyPattern(fmt)
    if not fmt then return nil end
    fmt = fmt:gsub("([%.%[%]%(%)%+%-%?%^%$])", "%%%1")
    fmt = fmt:gsub("%%d", "([%%d%%p]+)")
    return fmt
end
local PAT_GOLD   = MoneyPattern(_G.GOLD_AMOUNT   or "%d Gold")
local PAT_SILVER = MoneyPattern(_G.SILVER_AMOUNT or "%d Silver")
local PAT_COPPER = MoneyPattern(_G.COPPER_AMOUNT or "%d Copper")

local function MoneyAmount(s)
    if not s then return 0 end
    return _tonumber((_gsub(s, "%D", ""))) or 0
end

-- The link color is the ACTUAL (bonus-adjusted) quality. GetItemQualityByID returns BASE quality (a downscaled epic-base green would wrongly trip the rare alert) and needs the item cache.
local QUALITY_BY_RGB = {}
do
    local qc = _G.ITEM_QUALITY_COLORS
    if qc then
        for q = 0, 10 do
            local c = qc[q]
            if c and c.hex then
                QUALITY_BY_RGB[c.hex:sub(-6):lower()] = q
            end
        end
    end
end

local function IsSelfLoot(msg)
    if not msg or type(msg) ~= "string" then return false, false end
    for _, pat in ipairs(LOOT_PREFIX_PATS) do
        if _find(msg, pat) then return not OWN_HEADS[pat], OWN_HEADS[pat] or false end
    end
    return false, false
end

local ICON_MARKUP = {}
local ICON_MARKUP_CAP = 256
local iconMarkupCount = 0

local function GetIconString(msg, itemID)
    if not (LootProConfig and LootProConfig.showLootIcons) then return "" end
    if not itemID then
        if not msg or type(msg) ~= "string" then return "" end
        itemID = _match(msg, "item:(%d+)")
        if not itemID then return "" end
    end

    local icon
    if _GetItemInfoInstant then
        icon = _select(5, _GetItemInfoInstant(itemID))
    else
        icon = _select(10, _GetItemInfo(itemID))
    end
    if not icon then return "" end

    local markup = ICON_MARKUP[icon]
    if not markup then
        if iconMarkupCount >= ICON_MARKUP_CAP then
            _wipe(ICON_MARKUP)
            iconMarkupCount = 0
        end
        markup = "|T" .. icon .. ":0|t "
        ICON_MARKUP[icon] = markup
        iconMarkupCount = iconMarkupCount + 1
    end
    return markup
end

local function TrailerRepl(m)
    if m == "" then return m end
    if _find(m, "x%d") or _find(m, "%.") then return "" end
    return m
end

local function CleanMessage(msg, event)
    if not msg or type(msg) ~= "string" then return msg end

    if event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
        if PAT_FACTION_UP then
            local fac = _match(msg, PAT_FACTION_UP)
            if fac then return fac end
        end
        if PAT_FACTION_DOWN then
            local fac = _match(msg, PAT_FACTION_DOWN)
            if fac then return fac end
        end

    elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
        local amount = _match(msg, "([%d%p%s]*%d)")
        -- The leftmost match starts on the space or colon before the number, so trim it or the line reads "+  1500 XP".
        if amount then return "+ " .. (_gsub(amount, "^%D+", "")) .. " XP" end

    elseif _find(event, "CHAT_MSG_LOOT") or _find(event, "CHAT_MSG_CURRENCY") then
        local cleaned = msg
        local n
        for _, pat in ipairs(LOOT_PREFIX_PATS) do
            cleaned, n = _gsub(cleaned, pat, "")
            if n > 0 then break end
        end
        -- Retail loot messages embed their own |T..|t icon. Strip it since GetIconString prepends ours (else double icons).
        cleaned = _gsub(cleaned, "|T[^|]-|t%s*", "")
        cleaned = _gsub(cleaned, "[%[%]]", "")
        cleaned = _gsub(cleaned, "x?%d*%s*%.?%s*$", TrailerRepl)
        return cleaned
    end

    return msg
end

-- These report XP or an instant consumable as the "quantity", not a stack count, so render them without a count.
local NO_COUNT_PATTERNS = {
    "Companion XP",
    "Companion Experience",
    "Boon of Power",
}
local function IsNoCountItem(cleanName)
    if not cleanName then return false end
    for _, pat in ipairs(NO_COUNT_PATTERNS) do
        if cleanName:find(pat, 1, true) then return true end
    end
    return false
end

-- Some items fire both CHAT_MSG_LOOT and CHAT_MSG_CURRENCY (vendor buys), or CURRENCY twice (delve events). Dedup by name within a tight window so the line shows once.
local recentLoot = {}
local recentCurrency = {}
local DEDUP_WINDOW = 0.25
local CURRENCY_DEDUP_WINDOW = 0.5
-- Loot marks must outlive the currency deferral (which waits DEDUP_WINDOW) or a same-frame loot+currency pair reads the mark as just-expired and the line shows twice.
local LOOT_MARK_TTL = DEDUP_WINDOW * 2
local function ExtractItemName(s)
    if not s then return nil end
    return _match(s, "|h%[(.-)%]|h")
end
local function MarkLootSeen(name)
    if name then recentLoot[name] = _GetTime() end
end
local function IsRecentLoot(name)
    if not name then return false end
    local t = recentLoot[name]
    if not t then return false end
    if _GetTime() - t > LOOT_MARK_TTL then
        recentLoot[name] = nil
        return false
    end
    return true
end
local function MarkCurrencyShown(name)
    if name then recentCurrency[name] = _GetTime() end
end
local function IsRecentCurrency(name)
    if not name then return false end
    local t = recentCurrency[name]
    if not t then return false end
    if _GetTime() - t > CURRENCY_DEDUP_WINDOW then
        recentCurrency[name] = nil
        return false
    end
    return true
end

-- Comparing the drawn line, count included, catches doubled lines the name dedup misses. Lines with no count pass a bag count as a salt so two real drops still differ.
local DISPLAY_DEDUP_WINDOW = 0.3
local DISP_RING = 8
local _dispStr, _dispSalt, _dispTime, _dispIdx = {}, {}, {}, 0
local function IsDuplicateDisplay(line, salt)
    local now = _GetTime()
    for i = 1, DISP_RING do
        if _dispStr[i] == line and _dispSalt[i] == salt and (now - _dispTime[i]) <= DISPLAY_DEDUP_WINDOW then
            return true
        end
    end
    _dispIdx = (_dispIdx % DISP_RING) + 1
    _dispStr[_dispIdx] = line
    _dispSalt[_dispIdx] = salt
    _dispTime[_dispIdx] = now
    return false
end

-- Lazy expiry-on-read leaks entries for items looted once and never seen again. This sweep clears stale dedup entries every 60s.
local function _SweepDedup()
    local now = _GetTime()
    for name, t in pairs(recentLoot) do
        if now - t > LOOT_MARK_TTL then
            recentLoot[name] = nil
        end
    end
    for name, t in pairs(recentCurrency) do
        if now - t > CURRENCY_DEDUP_WINDOW then
            recentCurrency[name] = nil
        end
    end
end
local _dedupTicker = _NewTicker and _NewTicker(60, _SweepDedup) or nil

local IsQuestColorOn, IsQuestLoot, ScanQuestLoot
local questScanned = 0
do
    local CLASS_QUEST = 12
    local QUEST_MARK_TTL, QUEST_MARK_SWEEP = 30, 64
    local questSeen, questSeenCount = {}, 0

    local function MarkQuestItem(itemID)
        if not itemID then return end
        local now = _GetTime()
        if questSeenCount >= QUEST_MARK_SWEEP then
            questSeenCount = 0
            for k, t in pairs(questSeen) do
                if now - t > QUEST_MARK_TTL then questSeen[k] = nil else questSeenCount = questSeenCount + 1 end
            end
        end
        if not questSeen[itemID] then questSeenCount = questSeenCount + 1 end
        questSeen[itemID] = now
    end

    function IsQuestColorOn()
        local qc = LootProConfig and LootProConfig.questColor
        return (qc and qc.enabled) and true or false
    end

    function IsQuestLoot(itemID)
        if not itemID then return false end
        local t = questSeen[itemID]
        if t and _GetTime() - t <= QUEST_MARK_TTL then return true end
        return _GetItemInfoInstant and _select(6, _GetItemInfoInstant(itemID)) == CLASS_QUEST
    end

    -- Retail numbers its format arguments (%2$d/%3$d %1$s), so the name is not always the first capture and ToPattern cannot build this.
    local function ObjectivePattern(fmt)
        if not fmt then return nil end
        local pat, nameIdx, idx, pos = "", nil, 0, 1
        while true do
            local a, b, conv = _find(fmt, "%%%d*%$?([sd])", pos)
            if not a then break end
            pat = pat .. EscapeLiteral(fmt:sub(pos, a - 1))
            idx = idx + 1
            if conv == "s" then
                nameIdx = idx
                pat = pat .. "(.-)"
            else
                pat = pat .. "(%d+)"
            end
            pos = b + 1
        end
        if not nameIdx then return nil end
        return { pat = "^" .. pat .. EscapeLiteral(fmt:sub(pos)) .. "$", idx = nameIdx }
    end

    local QUEST_OBJECTIVE_PATS = {}
    do
        local seen = {}
        for _, fmt in ipairs({ _G.QUEST_ITEMS_NEEDED, _G.QUEST_OBJECTS_FOUND, "%s: %d/%d" }) do
            local p = ObjectivePattern(fmt)
            if p and not seen[p.pat] then
                seen[p.pat] = true
                QUEST_OBJECTIVE_PATS[#QUEST_OBJECTIVE_PATS + 1] = p
            end
        end
    end

    local questObjectiveItems, questObjectivesStale, questObjectivesAt = {}, true, 0
    local QUEST_REBUILD_INTERVAL, MAX_QUEST_LOG_SCAN = 5, 200
    local _QuestLog = C_QuestLog

    local function AddQuestObjectiveName(text)
        if not text or text == "" then return end
        for i = 1, #QUEST_OBJECTIVE_PATS do
            local p = QUEST_OBJECTIVE_PATS[i]
            local c1, c2, c3 = _match(text, p.pat)
            if c1 then
                local name = (p.idx == 1 and c1) or (p.idx == 2 and c2) or c3
                if name and name ~= "" then
                    questObjectiveItems[name] = true
                    return
                end
            end
        end
    end

    local function RebuildQuestObjectives()
        questObjectivesStale = false
        questObjectivesAt = _GetTime()
        _wipe(questObjectiveItems)
        if _QuestLog and _QuestLog.GetNumQuestLogEntries and _QuestLog.GetInfo and _QuestLog.GetQuestObjectives then
            for i = 1, _QuestLog.GetNumQuestLogEntries() do
                local info = _QuestLog.GetInfo(i)
                if info and not info.isHeader and info.questID then
                    local objectives = _QuestLog.GetQuestObjectives(info.questID)
                    for j = 1, (objectives and #objectives or 0) do
                        local o = objectives[j]
                        if o and o.type == "item" then AddQuestObjectiveName(o.text) end
                    end
                end
            end
        elseif _GetQuestLogTitle and _GetNumQuestLeaderBoards and _GetQuestLogLeaderBoard then
            -- Classic's GetNumQuestLogEntries counts only the rows the log is showing, so bounding on it would drop every quest under a collapsed header.
            for i = 1, MAX_QUEST_LOG_SCAN do
                local title, _, _, isHeader = _GetQuestLogTitle(i)
                if not title then break end
                if not isHeader then
                    for j = 1, (_GetNumQuestLeaderBoards(i) or 0) do
                        local text, objType = _GetQuestLogLeaderBoard(j, i)
                        if objType == "item" then AddQuestObjectiveName(text) end
                    end
                end
            end
        end
    end

    -- Blizzard's loot flag only covers Quest-class items, so match the log's own item objectives by name for the ordinary items a quest asks you to collect.
    local function IsQuestObjectiveItem(name)
        if not name then return false end
        -- Each rebuild allocates a table per quest and objective, and looting a quest item re-arms the stale flag, so the floor stops an AoE pull rebuilding per corpse.
        if questObjectivesStale and _GetTime() - questObjectivesAt >= QUEST_REBUILD_INTERVAL then
            pcall(RebuildQuestObjectives)
        end
        return questObjectiveItems[name] or false
    end

    local questObjectiveWatcher
    local function EnsureQuestObjectiveWatcher()
        if questObjectiveWatcher then return end
        questObjectiveWatcher = CreateFrame("Frame")
        questObjectiveWatcher:RegisterEvent("QUEST_LOG_UPDATE")
        questObjectiveWatcher:SetScript("OnEvent", function() questObjectivesStale = true end)
    end

    -- The chat feed only sees a message, so the loot window is scanned up front and its item IDs marked for the lines that follow.
    function ScanQuestLoot()
        if not IsQuestColorOn() then return end
        EnsureQuestObjectiveWatcher()
        local n = (_GetNumLootItems and _GetNumLootItems()) or 0
        -- LOOT_READY and LOOT_OPENED both land on one window, and speedy auto-loot drains it from the first.
        if n == 0 or questScanned == n then return end
        local incomplete = false
        for slot = 1, n do
            local link = _GetLootSlotLink and _GetLootSlotLink(slot)
            local itemID = link and not (_issecret and _issecret(link)) and _tonumber(_match(link, "item:(%d+)"))
            if itemID then
                local ok, _, name, _, _, _, _, isQuestItem, questID = pcall(_GetLootSlotInfo, slot)
                if not ok or not name then
                    incomplete = true
                -- A secret value cannot be indexed, compared or even tested for truth, so screen every field before use.
                elseif not (_issecret and (_issecret(name) or _issecret(isQuestItem) or _issecret(questID)))
                    and (isQuestItem or questID or IsQuestObjectiveItem(name)) then
                    MarkQuestItem(itemID)
                end
            end
        end
        -- A slot the server had not filled in yet earns another pass on LOOT_OPENED.
        questScanned = incomplete and 0 or n
    end
end

local white = { r = 1, g = 1, b = 1 }
-- Read the globals live: a class color addon such as ElvUI installs CUSTOM_CLASS_COLORS after we load.
local function QuestRGB()
    local qc = LootProConfig.questColor
    if qc.classColor then
        local class = _select(2, UnitClass("player"))
        local cc = (_G.CUSTOM_CLASS_COLORS and _G.CUSTOM_CLASS_COLORS[class])
                or (_G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class])
                or white
        return cc.r, cc.g, cc.b
    end
    local c = LootProConfig.colors.questItem
    return c.r, c.g, c.b
end

local function ColorByte(v)
    v = math.floor((v or 0) * 255 + 0.5)
    return v < 0 and 0 or (v > 255 and 255 or v)
end

-- Swapping the link's own quality escape is the only way to recolor the name in a text line, and retail can emit the named form (|cnIQ4:) instead of eight hex digits.
local function RecolorItemLink(s, r, g, b)
    if not s then return s end
    local escape = _format("|cff%02x%02x%02x", ColorByte(r), ColorByte(g), ColorByte(b))
    local out, hits = _gsub(s, "|c%x%x%x%x%x%x%x%x(|Hitem:)", escape .. "%1", 1)
    if hits == 0 then out = _gsub(s, "|cn[^:|]+:(|Hitem:)", escape .. "%1", 1) end
    return out
end

local ROW_GAP, ROW_FADE = 2, 1
local _GetItemQualityColor = C_Item and C_Item.GetItemQualityColor

local function QualityRGB(q)
    if q and _GetItemQualityColor then
        local r, g, b = _GetItemQualityColor(q)
        if r then return r, g, b end
    end
    local qc = _G.ITEM_QUALITY_COLORS and q and _G.ITEM_QUALITY_COLORS[q]
    if qc then return qc.r, qc.g, qc.b end
    return 1, 1, 1
end

local function LootCategory(link, itemID)
    local src = link or itemID
    if not src then return "" end
    local _, _, _, _, _, _, subType, _, equipLoc = _GetItemInfo(src)
    if not subType then return "" end
    -- Non-equippable items map equipLoc to an empty-string global, and "" is truthy in Lua, so guard it or the slot prefix becomes a bare ", ".
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
    if slot and slot ~= "" then
        return slot .. ", " .. subType
    end
    return subType
end

local ROW_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local ICON_BACKDROP = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 }

-- Forward declares: the row mouse handlers (defined before BuildRow) pause/resume fades (defined after).
local PauseRowFades, ResumeRowFades

-- Masque is optional and never vendored. Resolve lazily since it may load after us, and fall back to our own icon border when absent.
local masqueGroup
local function GetMasqueGroup()
    if masqueGroup == nil then
        local Masque = LibStub and LibStub("Masque", true)
        masqueGroup = (Masque and Masque:Group("Loot Pro", "Loot Icons")) or false
    end
    return masqueGroup or nil
end

-- rowActive is newest first, and the first row placed sits on the anchored edge.
local function LayoutRows(f)
    local host, rows = f.rowHost, f.rowActive
    local s = LootProConfig[f.configKey]
    local n = #rows
    local fromBottom = s.position == "BOTTOM"
    local newestFirst = (s.newest == "TOP") ~= fromBottom
    local top = 0
    if s.position == "MIDDLE" then
        local used = (n - 1) * ROW_GAP
        for i = 1, n do used = used + rows[i]:GetHeight() end
        top = math.max(0, (host:GetHeight() - used) / 2)
    end
    local prev
    for k = 1, n do
        local row = newestFirst and rows[k] or rows[n - k + 1]
        row:ClearAllPoints()
        if fromBottom then
            if prev then
                row:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, ROW_GAP)
                row:SetPoint("BOTTOMRIGHT", prev, "TOPRIGHT", 0, ROW_GAP)
            else
                row:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 0, 0)
                row:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
            end
        elseif prev then
            row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -ROW_GAP)
            row:SetPoint("TOPRIGHT", prev, "BOTTOMRIGHT", 0, -ROW_GAP)
        else
            row:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -top)
            row:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -top)
        end
        prev = row
    end
end

local function ReleaseRow(row)
    row:Hide()
    row._free = true
    row.itemLink, row.mergeKey, row._baseName, row._marker, row._mergeAmt = nil, nil, nil, nil, nil
end

local function RowFade_OnFinished(ag)
    local row = ag.row
    local f = row._owner
    ReleaseRow(row)
    row:SetScript("OnUpdate", nil)
    if f and f._moneyRow == row then f._moneyRow, f._moneyCopper = nil, nil end
    if f and f.rowActive then
        for i = #f.rowActive, 1, -1 do
            if f.rowActive[i] == row then table.remove(f.rowActive, i) break end
        end
        LayoutRows(f)
    end
end

local function StartRowFade(f, row)
    local ag = row.fadeAG
    ag:Stop()
    row:SetAlpha(1)
    if addon.isTesting then return end
    -- Hover-pause holds rows at full alpha. OnLeave restarts the countdown.
    if LootProConfig.hoverPause and f.IsMouseOver and f:IsMouseOver() then return end
    local s = LootProConfig[f.configKey]
    local base = (s and s.fade) or 6
    if LootProConfig.fadeScale then
        base = base + (#f.rowActive - 1) * FADE_SCALE_PER_LINE
        if base > FADE_SCALE_MAX then base = FADE_SCALE_MAX end
    end
    row.fadeAnim:SetStartDelay(base)
    ag:Play()
end

local function Row_OnEnter(row)
    local f = row._owner
    if LootProConfig.hoverPause and not addon.isTesting then PauseRowFades(f) end
    if row.itemLink then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, row.itemLink)
        GameTooltip:Show()
    end
end

local function Row_OnLeave(row)
    GameTooltip:Hide()
    local f = row._owner
    -- Guard resume with IsMouseOver so moving between rows does not restart the fade. Resume only once the cursor leaves the feed.
    if LootProConfig.hoverPause and not addon.isTesting and not f:IsMouseOver() then
        ResumeRowFades(f)
    end
end

local function Row_OnClick(row)
    local link = row.itemLink
    if not link then return end
    -- HandleModifiedItemClick inserts the link only when a chat box is already open. On a declined shift-click, open one pre-filled with the link so it always works.
    if not HandleModifiedItemClick(link) and IsModifiedClick("CHATLINK") then
        local openChat = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
        if openChat then openChat(link) end
    end
end

-- Unlocked, dragging a row moves the whole readout. Locked, drags are ignored so clicks link items instead.
local function Row_OnDragStart(row)
    if not LootProConfig.locked then row._owner:StartMoving() end
end

local function Row_OnDragStop(row)
    if LootProConfig.locked then return end
    local h = row._owner:GetScript("OnDragStop")
    if h then h(row._owner) end
end

-- Rows are mouse-enabled children, so they keep taking clicks even when the locked parent stops. Motion stays on so hover-pause still gets OnEnter with clicks off.
local function ApplyRowMouse(row)
    if LootProConfig.locked and LootProConfig.rowClickThrough then
        if LootProConfig.hoverPause and row.SetMouseMotionEnabled and row.SetMouseClickEnabled then
            row:SetMouseClickEnabled(false)
            row:SetMouseMotionEnabled(true)
            row._noHover = false
        else
            row:EnableMouse(false)
            -- No OnLeave can fire with the mouse off, so the manual tooltip refresh must skip this row or it strands a tooltip nothing closes.
            row._noHover = true
        end
    else
        row:EnableMouse(true)
        if row.SetMouseClickEnabled then row:SetMouseClickEnabled(true) end
        row._noHover = false
    end
end

local function BuildRow(f)
    local row = CreateFrame("Button", nil, f.rowHost, "BackdropTemplate")
    ApplyRowMouse(row)
    row:RegisterForClicks("AnyUp")
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", Row_OnLeave)
    row:SetScript("OnClick", Row_OnClick)
    row:SetScript("OnDragStart", Row_OnDragStart)
    row:SetScript("OnDragStop", Row_OnDragStop)
    row:SetBackdrop(ROW_BACKDROP)
    row:SetBackdropColor(0, 0, 0, 0.85)

    -- Icon is a mouse-disabled Button (Masque skins Buttons cleanly) so clicks and hover still fall through to the row.
    local iconFrame = CreateFrame("Button", nil, row, "BackdropTemplate")
    iconFrame:EnableMouse(false)
    iconFrame:SetPoint("LEFT", 4, 0)
    iconFrame:SetSize(32, 32)
    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.iconFrame, row.icon = iconFrame, icon

    local qty = iconFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    qty:SetPoint("BOTTOMRIGHT", -1, 1)
    row.qty = qty

    local mg = GetMasqueGroup()
    if mg and pcall(mg.AddButton, mg, iconFrame, { Icon = icon, Count = qty }) then
        row._masque = true
    else
        iconFrame:SetBackdrop(ICON_BACKDROP)
    end

    -- Seed a font object at creation: ApplyRowFont only re-fonts row.cat for two-line item rows, so a text row's first SetText on row.cat would otherwise throw "Font not set".
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.cat = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")

    local ag = row:CreateAnimationGroup()
    local anim = ag:CreateAnimation("Alpha")
    anim:SetFromAlpha(1)
    anim:SetToAlpha(0)
    anim:SetDuration(ROW_FADE)
    anim:SetSmoothing("OUT")
    ag.row = row
    ag:SetScript("OnFinished", RowFade_OnFinished)
    row.fadeAG, row.fadeAnim = ag, anim

    row._owner = f
    row._free = true
    return row
end

local function EnsureRows(f)
    if f.rowHost then return end
    local host = CreateFrame("Frame", nil, f)
    host:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
    host:Hide()
    f.rowHost, f.rowPool, f.rowActive = host, {}, {}
end

local function AcquireRow(f)
    for _, row in ipairs(f.rowPool) do
        if row._free then row._free = false return row end
    end
    local row = BuildRow(f)
    row._free = false
    f.rowPool[#f.rowPool + 1] = row
    return row
end

local function ClearRows(f)
    if not f.rowActive then return end
    f._moneyRow, f._moneyCopper = nil, nil
    for i = #f.rowActive, 1, -1 do
        local row = f.rowActive[i]
        row.fadeAG:Stop()
        row:SetScript("OnUpdate", nil)
        ReleaseRow(row)
        f.rowActive[i] = nil
    end
end

function addon:ClearFramedRows()
    if self.combatFrame then ClearRows(self.combatFrame) end
    if self.lootFrame then ClearRows(self.lootFrame) end
end

local function TakeRow(f)
    local maxLines = (LootProConfig[f.configKey] and LootProConfig[f.configKey].maxLines) or 4
    if maxLines < 1 then maxLines = 1 end
    local row
    if #f.rowActive >= maxLines then
        row = table.remove(f.rowActive)
        row.fadeAG:Stop()
    else
        row = AcquireRow(f)
    end
    table.insert(f.rowActive, 1, row)
    ApplyRowMouse(row)
    return row
end

local function ApplyRowFont(f, row, twoLine)
    local s = LootProConfig[f.configKey]
    local fontPath = (LSM and LSM:Fetch("font", s.font)) or DEFAULT_FONT
    local flags = (s.outline == "NONE") and "" or (s.outline or "OUTLINE")
    -- Pooled rows alternate between text and item use, so a row reused as an item row still has to font row.cat.
    if row._fontPath == fontPath and row._fontSize == s.size and row._fontFlags == flags and row._fontTwoLine == twoLine then
        return s
    end
    row._fontPath, row._fontSize, row._fontFlags, row._fontTwoLine = fontPath, s.size, flags, twoLine
    SafeSetFont(row.name, fontPath, s.size, flags)
    if twoLine then
        SafeSetFont(row.cat, fontPath, math.max(9, math.floor(s.size * 0.55)), flags)
    end
    if flags == "" then
        row.name:SetShadowColor(0, 0, 0, 0.6); row.name:SetShadowOffset(1, -1)
    else
        row.name:SetShadowColor(0, 0, 0, 0); row.name:SetShadowOffset(0, 0)
    end
    return s
end

-- Size the row to its wrapped name plus category so a long name grows the row instead of overflowing. Name width is explicit so GetStringHeight returns the real wrapped height.
local function LayoutItemRow(f, row)
    local s = LootProConfig[f.configKey]
    local catSize = math.max(9, math.floor(s.size * 0.55))
    local baseH = s.size + catSize + 12
    local rowWidth = (s.width or 200) - 16
    local right = s.align == "RIGHT"
    local nameLeft
    if row._hasIcon then
        local iconSize = baseH - 6
        row.iconFrame:SetSize(iconSize, iconSize)
        if row._iconRight ~= right then
            row._iconRight = right
            row.iconFrame:ClearAllPoints()
            if right then row.iconFrame:SetPoint("RIGHT", -4, 0) else row.iconFrame:SetPoint("LEFT", 4, 0) end
        end
        -- Masque skins at the button's size, so re-skin only when the size changes, not on every loot.
        if row._masque and row.iconFrame._skinnedSize ~= iconSize then
            row.iconFrame._skinnedSize = iconSize
            local mg = GetMasqueGroup()
            if mg then pcall(mg.ReSkin, mg, row.iconFrame) end
        end
        nameLeft = 4 + iconSize + 6
    else
        nameLeft = 8
    end
    local nameWidth = math.max(20, rowWidth - nameLeft - 6)
    local side, top, below = "LEFT", "TOPLEFT", "BOTTOMLEFT"
    if right then side, top, below, nameLeft = "RIGHT", "TOPRIGHT", "BOTTOMRIGHT", -nameLeft end
    -- Only a row with an icon keeps its name beside it under Center.
    if s.align == "CENTER" and not row._hasIcon then side = "CENTER" end

    row.name:ClearAllPoints()
    row.name:SetPoint(top, row, top, nameLeft, -5)
    row.name:SetWidth(nameWidth)
    row.name:SetJustifyH(side)
    row.cat:ClearAllPoints()
    row.cat:SetPoint(top, row.name, below, 0, -1)
    row.cat:SetWidth(nameWidth)
    row.cat:SetJustifyH(side)

    local nameH = row.name:GetStringHeight()
    local catH = row.cat:IsShown() and row.cat:GetStringHeight() or 0
    local textH = nameH + (catH > 0 and catH + 2 or 0) + 12
    row:SetHeight(math.max(baseH, textH))
end

-- SetText-based so the count tween never fights Masque's Count region.
local COUNT_TWEEN_DUR = 0.3
local function RowCountTween(row, elapsed)
    row._tweenT = (row._tweenT or 0) + elapsed
    local p = row._tweenT / COUNT_TWEEN_DUR
    if p >= 1 then
        local to = row._tweenTo or 0
        row.qty:SetText(to > 1 and to or "")
        row:SetScript("OnUpdate", nil)
        return
    end
    local from = row._tweenFrom or 0
    local v = math.floor(from + ((row._tweenTo or 0) - from) * p + 0.5)
    row.qty:SetText(v > 1 and v or "")
end

local function AnimateRowCount(row, fromVal, toVal)
    if not row._hasIcon or fromVal == toVal then return end
    row._tweenFrom, row._tweenTo, row._tweenT = fromVal, toVal, 0
    row:SetScript("OnUpdate", RowCountTween)
end

local function FindActiveRow(f, mergeKey)
    if not (mergeKey and f.rowActive) then return nil end
    for i = 1, #f.rowActive do
        local row = f.rowActive[i]
        if not row._isText and row.mergeKey == mergeKey then return row end
    end
    return nil
end

-- The qty badge is a child of the icon, so an iconless row has nowhere to show a tally but its own name.
local function RowNameText(row, count)
    local text = row._baseName or ""
    local n = row._mergeAmt or 1
    if not row._hasIcon and n > 1 then text = text .. " x" .. n end
    if count then text = text .. " (" .. count .. ")" end
    return text .. (row._marker or "")
end

local function MergeIntoRow(f, row, amt, count, icon, link, marker)
    local from = row._mergeAmt or 1
    local to = from + (amt or 1)
    row._mergeAmt = to
    -- Every marker source is per-drop and cache-dependent, so a later drop can resolve a tag the first one could not.
    local newMark = marker and marker ~= "" and marker ~= row._marker
    if newMark then row._marker = marker end
    if count or not row._hasIcon or newMark then
        row.name:SetText(RowNameText(row, count))
        -- A wider count can re-wrap the name and change the row height, so remeasure, and re-lay the rows so Middle re-centers them.
        LayoutItemRow(f, row)
        LayoutRows(f)
    end
    if icon and row._hasIcon then row.icon:SetTexture(icon) end
    row.itemLink = link
    AnimateRowCount(row, from, to)
    StartRowFade(f, row)
    if not row._noHover and row:IsMouseOver() then Row_OnEnter(row) end
end

local function RowItem(f, icon, quality, name, category, amt, count, r, g, b, link, mergeKey, marker)
    EnsureRows(f)
    -- Junk collapses many different grays into one row, so it has no single owned count, link or marker.
    if mergeKey == "junk" then count, link, marker = nil, nil, nil end
    local existing = FindActiveRow(f, mergeKey)
    if existing then
        MergeIntoRow(f, existing, amt, count, icon, link, marker)
        return
    end
    local row = TakeRow(f)
    row:SetScript("OnUpdate", nil)
    row._isText = false
    row._isMoney = false
    row._hasIcon = icon and true or false
    row.itemLink = link
    row.mergeKey = mergeKey
    row._mergeAmt = amt or 1
    row._baseName = name or ""
    row._marker = marker
    ApplyRowFont(f, row, true)

    local br, bg, bb
    if quality then br, bg, bb = QualityRGB(quality) else br, bg, bb = r or 1, g or 1, b or 1 end
    row:SetBackdropBorderColor(br, bg, bb, 1)

    if icon then
        if not row._masque then row.iconFrame:SetBackdropBorderColor(br, bg, bb, 1) end
        row.icon:SetTexture(icon)
        row.iconFrame:Show()
        if amt and amt > 1 then row.qty:SetText(amt) else row.qty:SetText("") end
    else
        row.iconFrame:Hide()
        row.qty:SetText("")
    end

    row.name:SetWordWrap(true)
    row.name:SetJustifyV("TOP")
    row.name:SetText(RowNameText(row, count))
    row.name:SetTextColor(br, bg, bb)

    if category and category ~= "" then
        row.cat:SetText(category)
        row.cat:SetTextColor(0.7, 0.7, 0.7)
        row.cat:Show()
    else
        row.cat:SetText("")
        row.cat:Hide()
    end

    LayoutItemRow(f, row)
    row:Show()
    LayoutRows(f)
    StartRowFade(f, row)
    -- A recycled row can swap items under a resting cursor without firing OnEnter, so refresh its tooltip.
    if not row._noHover and row:IsMouseOver() then Row_OnEnter(row) end
end

local function RowText(f, text, r, g, b, isMoney)
    EnsureRows(f)
    local row = TakeRow(f)
    row:SetScript("OnUpdate", nil)
    row._isText = true
    row._isMoney = isMoney and true or false
    row._hasIcon = false
    row.itemLink = nil
    row.mergeKey = nil
    local s = ApplyRowFont(f, row, false)
    row:SetHeight(s.size + 12)
    row:SetBackdropBorderColor(r or 1, g or 1, b or 1, 1)
    row.iconFrame:Hide()
    row.qty:SetText("")
    row.cat:SetText(""); row.cat:Hide()
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.name:SetWidth((s.width or 200) - 28)
    row.name:SetWordWrap(false)
    row.name:SetJustifyH(s.align or "CENTER")
    row.name:SetJustifyV("MIDDLE")
    row.name:SetText(text or "")
    row.name:SetTextColor(r or 1, g or 1, b or 1)
    row:Show()
    LayoutRows(f)
    StartRowFade(f, row)
    -- A recycled row now holds a non-item line, so drop any item tooltip left open over it.
    if row:IsMouseOver() then GameTooltip:Hide() end
    return row
end

local function MoneyText(copper)
    copper = copper or 0
    if LootProConfig.showMoneyIcons then
        local g = math.floor(copper / 10000)
        local s = math.floor((copper % 10000) / 100)
        local c = copper % 100
        local st = ""
        if g > 0 then st = st .. g .. " |TInterface\\MoneyFrame\\UI-GoldIcon:0|t " end
        if s > 0 then st = st .. s .. " |TInterface\\MoneyFrame\\UI-SilverIcon:0|t " end
        if c > 0 then st = st .. c .. " |TInterface\\MoneyFrame\\UI-CopperIcon:0|t " end
        return "+ " .. st
    end
    return "+ " .. addon:RecapFormatMoney(copper)
end

local function MoneyRowEmit(f, copper, r, g, b)
    EnsureRows(f)
    local row = f._moneyRow
    if row and not row._free and row._isMoney then
        f._moneyCopper = (f._moneyCopper or 0) + copper
        row.name:SetText(MoneyText(f._moneyCopper))
        row.name:SetTextColor(r, g, b)
        StartRowFade(f, row)
    else
        f._moneyCopper = copper
        f._moneyRow = RowText(f, MoneyText(copper), r, g, b, true)
    end
end

local function RestyleRow(f, row)
    ApplyRowMouse(row)
    local s = ApplyRowFont(f, row, not row._isText)
    if row._isText then
        row:SetHeight(s.size + 12)
        row.name:SetWidth((s.width or 200) - 28)
        row.name:SetJustifyH(s.align or "CENTER")
    else
        LayoutItemRow(f, row)
    end
end

local function RestyleRows(f)
    if not f.rowActive then return end
    -- Trim to the current maxLines so lowering the slider drops excess rows at once, matching the text feed.
    local maxLines = (LootProConfig[f.configKey] and LootProConfig[f.configKey].maxLines) or 4
    if maxLines < 1 then maxLines = 1 end
    while #f.rowActive > maxLines do
        local row = table.remove(f.rowActive)
        row.fadeAG:Stop()
        ReleaseRow(row)
    end
    for _, row in ipairs(f.rowActive) do RestyleRow(f, row) end
    LayoutRows(f)
end

function PauseRowFades(f)
    if not f.rowActive then return end
    for _, row in ipairs(f.rowActive) do
        row.fadeAG:Stop()
        row:SetAlpha(1)
    end
end

function ResumeRowFades(f)
    if not f.rowActive then return end
    for _, row in ipairs(f.rowActive) do
        StartRowFade(f, row)
    end
end

local function FramedFor(configKey)
    return (configKey == "loot" and LootProConfig.framedLoot)
        or (configKey == "combat" and LootProConfig.framedCombat)
end

local function CombatEmit(text, r, g, b)
    local f = addon.combatFrame
    if LootProConfig.framedCombat then RowText(f, text, r, g, b)
    else f.display:AddMessage(text, r, g, b) end
end

local function LootTextEmit(text, r, g, b)
    local f = addon.lootFrame
    if LootProConfig.framedLoot then RowText(f, text, r, g, b)
    else f.display:AddMessage(text, r, g, b) end
end
addon.PostLootText = LootTextEmit

-- Pooled param tables + pre-bound timer fns (rotated per event) so the hot loot path allocates zero closures. A slot is reused only after POOL_SIZE events, sized so an AoE burst cannot wrap the pool inside the 0.1s defer window and force a line out before its BAG_UPDATE lands.
local POOL_SIZE = 48
local _curParams = {}
local _curFns    = {}
local _lootParams = {}
local _lootFns    = {}
local _curSlot, _lootSlot = 0, 0

local function CountSuffix(nn)
    nn = _tonumber(nn) or 0
    if nn <= 0 then return "" end
    return " (" .. nn .. ")"
end

local function PostCurrency(p)
    if IsRecentLoot(p.currencyName) then return end
    local display = addon.lootFrame.display
    local cap = p.capStr or ""
    local line
    if p.noCount then
        line = p.iconStr .. p.text .. cap
    elseif p.cleanMode then
        line = "+" .. p.amt .. " " .. p.iconStr .. p.text .. CountSuffix(p.total) .. cap
    else
        line = p.iconStr .. p.text .. CountSuffix(p.total) .. cap
    end
    if IsDuplicateDisplay(line) then return end
    if LootProConfig.framedLoot then
        -- Mirror text mode: no-count currencies (e.g. Companion XP) hide the amount and running total.
        local cAmt = not p.noCount and p.amt or nil
        local cTot = not p.noCount and p.total or nil
        RowItem(addon.lootFrame, p.iconTex, nil, p.cName or p.text, cap ~= "" and cap or nil, cAmt, cTot, p.cR, p.cG, p.cB, nil)
    else
        display:AddMessage(line, p.cR, p.cG, p.cB)
    end
end

local function ShowLoot(p, countStr)
    local f = addon.lootFrame
    local marker = p.marker or ""
    local line
    if p.noCount then
        line = p.iconStr .. p.cleaned .. marker
    else
        line = "+" .. p.amt .. " " .. p.iconStr .. p.cleaned .. countStr .. marker
    end
    -- Deferred lines all post in the same frame, so the bag count taken back when the event arrived is what separates two real drops from one message delivered twice.
    local salt = p.preCount
    if not salt and (p.noCount or countStr == "") and p.itemID then
        salt = OwnedCount(p.itemID)
    end
    if IsDuplicateDisplay(line, salt) then return end
    if LootProConfig.framedLoot then
        -- No-count items carry an XP or charge figure in amt, not a stack size, so it must not reach the qty badge or the row tally.
        RowItem(f, p.fIcon, p.fQuality, p.fName or p.cleaned, p.fCategory, (not p.noCount) and p.amt or 1, p.fCount, p.cR, p.cG, p.cB, p.fLink, p.fMergeKey, marker)
    else
        f.display:AddMessage(line, p.cR, p.cG, p.cB)
    end
end

local function PostDeferredLoot(p, now)
    -- A slot reused before its timer fires flushes itself early, so the old timer must not post the next occupant before its own due time.
    if not p._pending or (now and now < p._due) then return end
    p._pending = false
    -- At +0.1s BAG_UPDATE has landed, so the live read is already post-loot. Adding amt again double-counts, and a party member's amt was never ours to add.
    local live = OwnedCount(p.itemID) or 0
    local cnt = live
    if cnt == 0 and p.isSelf then cnt = (p.preCount or 0) + p.amt end
    p.fCount = (not p.noCount) and cnt > 0 and cnt or nil
    ShowLoot(p, CountSuffix(cnt))
end

for i = 1, POOL_SIZE do
    _curParams[i]  = {}
    _lootParams[i] = {}
    local idx = i
    _curFns[i]  = function() PostCurrency(_curParams[idx]) end
    _lootFns[i] = function() PostDeferredLoot(_lootParams[idx], _GetTime()) end
end

local _lootSync = {}

-- Hover-pause calls SetFading(false), which snaps every buffered (faded) line back to full alpha. Clear the buffer once the feed has fully faded so a later mouse-over can't resurrect old lines.
local FADE_OUT  = 1     -- must match SetFadeDuration below
local SWEEP_PAD = 0.3

local function LineLife(disp, configKey)
    local s = LootProConfig and LootProConfig[configKey]
    return (disp._timeVisible or (s and s.fade) or 6) + FADE_OUT + SWEEP_PAD
end

local function SweepReadout(f)
    f._sweepPending = false
    if addon.isTesting then return end
    local disp = f.display
    if disp:GetNumMessages() == 0 then return end
    local idle = _GetTime() - (disp._lastAdd or 0)
    local life = LineLife(disp, f.configKey)
    if idle < life then
        f._sweepPending = true
        if _After then _After(math.max(0.3, life - idle), f._sweepFn) end
        return
    end
    -- A parked cursor would otherwise re-arm a timer every 0.3s forever. OnLeave schedules a fresh sweep on the way out.
    if f.IsMouseOver and f:IsMouseOver() then return end
    disp:Clear()
end

local function ScheduleSweep(f)
    if f._sweepPending or not _After then return end
    f._sweepPending = true
    _After(LineLife(f.display, f.configKey), f._sweepFn)
end

-- SetInsertMode compares against these numbers, so the string "TOP" silently stacks from the bottom.
local INSERT_TOP = SCROLLING_MESSAGE_FRAME_INSERT_MODE_TOP or 1
local INSERT_BOTTOM = SCROLLING_MESSAGE_FRAME_INSERT_MODE_BOTTOM or 2

-- Blizzard's message frame stacks lines from the newest line's edge only, so any other position moves the whole display by the room its shown lines leave.
local function PlaceTextBlock(disp)
    local f = disp:GetParent()
    local s = LootProConfig and LootProConfig[f.configKey]
    if not s then return end
    local edge = s.newest == "TOP" and "TOP" or "BOTTOM"
    local position = s.position or "BOTTOM"
    local lines = disp.visibleLines
    local moves = position ~= edge and lines ~= nil
    local dy, last = 0, 0
    if moves then
        for i = 1, #lines do
            if lines[i]:IsShown() then last = i end
        end
        local used = 0
        for i = 1, last do used = used + lines[i]:GetStringHeight() end
        if last > 1 then used = used + (last - 1) * lines[1]:GetSpacing() end
        local spare = math.max(0, disp:GetHeight() - used)
        if position == "MIDDLE" then spare = spare / 2 end
        dy = edge == "TOP" and -spare or spare
    end
    disp._moves, disp._shownTo = moves, last
    if disp._dy ~= dy then
        disp._dy = dy
        disp:ClearAllPoints()
        disp:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10 + dy)
        disp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10 + dy)
    end
end

-- UpdateFading hides a faded line without refreshing the display, so the block is re-placed when the shown lines change.
local function PlaceAfterFade(disp)
    if not disp._moves then return end
    local lines, last = disp.visibleLines, 0
    for i = 1, #lines do
        if lines[i]:IsShown() then last = i end
    end
    if last ~= disp._shownTo then PlaceTextBlock(disp) end
end

local function CreateReadoutFrame(name, labelText, defaultY, configKey)
    local f = CreateFrame("Frame", name.."Anchor", UIParent, "BackdropTemplate")
    f.configKey = configKey
    f.defaultY = defaultY
    f:SetPoint("CENTER", 0, defaultY)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)

    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if addon:IsReady() then
            local p, _, rp, x, y = self:GetPoint()
            LootProConfig[self.configKey].point = p
            LootProConfig[self.configKey].relativePoint = rp or p
            LootProConfig[self.configKey].x = x
            LootProConfig[self.configKey].y = y
        end
    end)

    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.label:SetPoint("CENTER")
    f.label:SetText(labelText)
    f.label:Hide()

    f.display = CreateFrame("ScrollingMessageFrame", name.."Display", f)
    f.display:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    f.display:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
    f.display:SetFading(true)
    f.display:SetFadeDuration(1)
    f.display:AddOnDisplayRefreshedCallback(PlaceTextBlock)
    hooksecurefunc(f.display, "UpdateFading", PlaceAfterFade)

    f._sweepFn = function() SweepReadout(f) end

    f:SetScript("OnEnter", function(self)
        if not (LootProConfig and LootProConfig.hoverPause) or addon.isTesting then return end
        if FramedFor(self.configKey) then
            PauseRowFades(self)
            return
        end
        local disp = self.display
        if _GetTime() - (disp._lastAdd or 0) >= LineLife(disp, self.configKey) then
            disp:Clear()
        else
            disp:SetFading(false)
        end
    end)
    f:SetScript("OnLeave", function(self)
        if not (LootProConfig and LootProConfig.hoverPause) then return end
        if FramedFor(self.configKey) then
            if not addon.isTesting and not self:IsMouseOver() then ResumeRowFades(self) end
            return
        end
        self.display:SetFading(not addon.isTesting)
        if not addon.isTesting then ScheduleSweep(self) end
    end)

    hooksecurefunc(f.display, "AddMessage", function(disp)
        disp._lastAdd = _GetTime()
        local s = LootProConfig and LootProConfig[configKey]
        local t = (s and s.fade) or 6
        if LootProConfig and LootProConfig.fadeScale then
            local n = disp:GetNumMessages() or 1
            t = t + (n - 1) * FADE_SCALE_PER_LINE
            if t > FADE_SCALE_MAX then t = FADE_SCALE_MAX end
        end
        disp:SetTimeVisible(t)
        disp._timeVisible = t
        if LootProConfig and LootProConfig.hoverPause and not addon.isTesting then
            ScheduleSweep(f)
        end
    end)

    return f
end

local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")

local MM_ACTION_LABEL = {
    settings = "Open Settings",
    recap    = "Print Recap",
    lock     = "Toggle Lock",
    reports  = "Instance Reports",
    none     = "Nothing",
}

function addon:DoMinimapAction(action)
    if action == "settings" then
        if ns.Settings then ns.Settings.Toggle() end
    elseif action == "recap" then
        if self.RecapPrint then self:RecapPrint() end
    elseif action == "lock" then
        if self:IsReady() then
            LootProConfig.locked = not LootProConfig.locked
            self:UpdateAllVisuals()
            if ns.Settings then ns.Settings.Redraw() end
        end
    elseif action == "reports" then
        if ns.ReportsWindow and self:IsReady() then ns.ReportsWindow.Show() end
    end
end

addon.lootProLDB = LDB:NewDataObject("LootPro", {
    type = "launcher",
    text = "Loot Pro",
    icon = "Interface\\AddOns\\LootPro\\Media\\LootProIcon",
    OnClick = function(_, button)
        local mm = LootProConfig and LootProConfig.minimap
        local action = "settings"
        if mm then
            if button == "RightButton" then action = mm.rightClick or "none"
            elseif button == "MiddleButton" then action = mm.middleClick or "none"
            else action = mm.leftClick or "settings" end
        end
        addon:DoMinimapAction(action)
    end,
    OnTooltipShow = function(tooltip)
        tooltip:AddLine("Loot Pro ("..addon.VERSION..")", 1, 1, 1)
        local mm = LootProConfig and LootProConfig.minimap
        if mm then
            tooltip:AddLine("Left: "  ..(MM_ACTION_LABEL[mm.leftClick]   or "Nothing"), 0.8, 0.8, 0.8)
            tooltip:AddLine("Right: " ..(MM_ACTION_LABEL[mm.rightClick]  or "Nothing"), 0.8, 0.8, 0.8)
            tooltip:AddLine("Middle: "..(MM_ACTION_LABEL[mm.middleClick] or "Nothing"), 0.8, 0.8, 0.8)
        end
        if addon.LootSpecInfo then
            local lootName, _, curName, follows, mismatch = addon:LootSpecInfo()
            if lootName then
                if follows then
                    tooltip:AddLine("Loot spec: follows your spec (" .. curName .. ")", 0.8, 0.8, 0.8)
                elseif mismatch then
                    tooltip:AddLine("Loot spec: " .. lootName .. " (not your current spec)", 1, 0.4, 0.4)
                else
                    tooltip:AddLine("Loot spec: " .. lootName, 0.8, 0.8, 0.8)
                end
            end
        end
    end,
})
addon.LDBIcon = LDBIcon

addon.combatFrame = CreateReadoutFrame("LootProCombat", "COMBAT & SYSTEM", 150, "combat")
addon.lootFrame = CreateReadoutFrame("LootProLoot", "LOOT & MONEY", 50, "loot")

local _updateConfigsBuf = { {}, {} }

-- The saved offsets are in the frame's own scaled units, so rescale them or the readout slides across the screen as it resizes.
function addon:SetReadoutScale(configKey, scale)
    if not self:IsReady() then return end
    local s = LootProConfig[configKey]
    local old = s.scale or 1
    if old == scale then return end
    local ratio = old / scale
    s.x, s.y = (s.x or 0) * ratio, (s.y or 0) * ratio
    s.scale = scale
    self:UpdateAllVisuals()
end

function addon:UpdateAllVisuals()
    if not self:IsReady() then return end

    if LootProConfig.minimap.hide then
        self.LDBIcon:Hide("LootPro")
    else
        self.LDBIcon:Show("LootPro")
    end

    _updateConfigsBuf[1].f, _updateConfigsBuf[1].s = self.combatFrame, LootProConfig.combat
    _updateConfigsBuf[2].f, _updateConfigsBuf[2].s = self.lootFrame,   LootProConfig.loot

    -- Guard each expensive setter with a cache key. UpdateAllVisuals fires on every slider tick, and re-applying SetMaxLines visibly clears the message buffer.
    for _, cfg in ipairs(_updateConfigsBuf) do
        local f, s = cfg.f, cfg.s

        local width, height = s.width or 800, s.height or 250
        if f._w ~= width or f._h ~= height then
            f:SetSize(width, height)
            f._w, f._h = width, height
        end

        local scale = s.scale or 1
        if f._scale ~= scale then
            f:SetScale(scale)
            f._scale = scale
        end

        local point = s.point or "CENTER"
        local relPoint = s.relativePoint or point
        local x, y = s.x or 0, s.y or f.defaultY
        if f._point ~= point or f._relPoint ~= relPoint or f._x ~= x or f._y ~= y then
            f:ClearAllPoints()
            f:SetPoint(point, UIParent, relPoint, x, y)
            f._point, f._relPoint, f._x, f._y = point, relPoint, x, y
        end

        local maxLines = s.maxLines or 4
        if f.display._maxLines ~= maxLines then
            f.display:SetMaxLines(maxLines)
            f.display._maxLines = maxLines
        end

        if not f._backdropApplied then
            f:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true,
                tileSize = 16,
                edgeSize = 16,
                insets = { left = 3, right = 3, top = 3, bottom = 3 }
            })
            f._backdropApplied = true
        end

        if LootProConfig.locked then
            f:SetBackdropColor(0,0,0,0)
            f:SetBackdropBorderColor(0,0,0,0)
            -- hover-pause: motion-only mouse so OnEnter/OnLeave fire while clicks pass through the locked readout (retail-era API, otherwise fully disabled).
            if LootProConfig.hoverPause and f.SetMouseMotionEnabled and f.SetMouseClickEnabled then
                f:SetMouseClickEnabled(false)
                f:SetMouseMotionEnabled(true)
            else
                f:EnableMouse(false)
            end
            f.label:Hide()
        else
            f:SetBackdropColor(0,0,0,0.7)
            f:SetBackdropBorderColor(1,1,1,1)
            f:EnableMouse(true)
            if f.SetMouseClickEnabled then f:SetMouseClickEnabled(true) end
            f.label:Show()
        end

        local fontPath = LSM and LSM:Fetch("font", s.font) or DEFAULT_FONT
        local flags = (s.outline == "NONE") and "" or (s.outline or "OUTLINE")

        if flags == "" then
            f.display:SetShadowColor(0, 0, 0, 0.6)
            f.display:SetShadowOffset(1, -1)
        else
            f.display:SetShadowColor(0, 0, 0, 0)
            f.display:SetShadowOffset(0, 0)
        end

        local fontKey = _tostring(fontPath).."|".._tostring(s.size).."|"..flags
        if f.display._fontKey ~= fontKey then
            SafeSetFont(f.display, fontPath, s.size, flags)
            f.display._fontKey = fontKey
        end
        local align = s.align or "CENTER"
        if f.display._align ~= align then
            f.display:SetJustifyH(align)
            f.display._align = align
        end
        f.display:SetInsertMode(s.newest == "TOP" and INSERT_TOP or INSERT_BOTTOM)
        PlaceTextBlock(f.display)
        local fade = s.fade or 6
        f.display:SetTimeVisible(fade)
        f.display._timeVisible = fade

        if not self.isTesting then
            f.display:SetFading(true)
        end

        -- Framed mode swaps the text feed for the pooled row host, clearing the other buffer on a mode change so nothing stale lingers.
        if FramedFor(f.configKey) then
            EnsureRows(f)
            if not f._framedOn then
                f.display:Clear()
                f._framedOn = true
            end
            f.display:Hide()
            f.rowHost:Show()
            RestyleRows(f)
        else
            if f._framedOn then
                ClearRows(f)
                f._framedOn = false
            end
            if f.rowHost then f.rowHost:Hide() end
            f.display:Show()
        end
    end
    if self.ApplyGroupLoot then self.ApplyGroupLoot() end
end

local QUEST_TEST_ICON = "Interface\\Icons\\INV_Misc_Note_01"

local function TestTex(itemID, fallback)
    if not LootProConfig.showLootIcons then return nil end
    local tex = _GetItemInfoInstant and _select(5, _GetItemInfoInstant(itemID))
    return tex or fallback
end

local function TestLootIcon(itemID, fallback)
    local tex = TestTex(itemID, fallback)
    return tex and ("|T" .. tex .. ":0|t ") or ""
end

function addon:PostTestMessages()
    self.combatFrame.display:Clear()
    self.lootFrame.display:Clear()
    ClearRows(self.combatFrame)
    ClearRows(self.lootFrame)

    local cfg = LootProConfig
    local cc = cfg.colors

    CombatEmit(cfg.combatEnterText, cc.combatEnter.r, cc.combatEnter.g, cc.combatEnter.b)
    CombatEmit("+ 500 XP", cc.xp.r, cc.xp.g, cc.xp.b)
    CombatEmit(cfg.combatLeaveText, cc.combatLeave.r, cc.combatLeave.g, cc.combatLeave.b)

    local money = (cfg.cleanMode or (cfg.framedLoot and cfg.mergeRows)) and MoneyText(2040532)
        or "You loot 204 Gold, 5 Silver, 32 Copper"
    LootTextEmit(money, cc.money.r, cc.money.g, cc.money.b)

    local counted = cfg.cleanMode and cfg.showLootCounts
    local function line(icon, name, amt, total)
        if not cfg.cleanMode then
            return icon .. "You receive loot: [" .. name .. "]" .. (amt > 1 and ("x" .. amt) or "") .. "."
        end
        return "+" .. amt .. " " .. icon .. name .. (counted and (" (" .. total .. ")") or "")
    end

    if cfg.framedLoot then
        RowItem(self.lootFrame, TestTex(241308, 134414), 3, "Light's Potential", "Consumable", 10, counted and 20 or nil, cc.loot.r, cc.loot.g, cc.loot.b, _select(2, _GetItemInfo(241308)))
        RowItem(self.lootFrame, TestTex(259085, 134414), 4, "Void-Touched Augment Rune", "Consumable", 5, counted and 10 or nil, cc.loot.r, cc.loot.g, cc.loot.b, _select(2, _GetItemInfo(259085)))
    else
        self.lootFrame.display:AddMessage(line(TestLootIcon(241308, 134414), "Light's Potential", 10, 20), cc.loot.r, cc.loot.g, cc.loot.b)
        self.lootFrame.display:AddMessage(line(TestLootIcon(259085, 134414), "Void-Touched Augment Rune", 5, 10), cc.loot.r, cc.loot.g, cc.loot.b)
    end

    if IsQuestColorOn() then
        local qr, qg, qb = QuestRGB()
        if cfg.framedLoot then
            RowItem(self.lootFrame, cfg.showLootIcons and QUEST_TEST_ICON or nil, nil, "Quest Item", "Quest", 1, counted and 3 or nil, qr, qg, qb, nil)
        else
            local icon = cfg.showLootIcons and ("|T" .. QUEST_TEST_ICON .. ":0|t ") or ""
            self.lootFrame.display:AddMessage(line(icon, "Quest Item", 1, 3), qr, qg, qb)
        end
    end
end

-- Synthetic args are plain strings, so this can't exercise the 12.0 secret-value guard (no API mints a secret string). Verify that in-game in an active Mythic+/boss encounter.
function addon:RunRegressionTest()
    if not self:IsReady() then
        print("|cFFFF6060[LootPro]|r Cannot run test: addon not initialized.")
        return
    end

    local handler = self:GetScript("OnEvent")
    if not handler then
        print("|cFFFF6060[LootPro]|r OnEvent handler missing.")
        return
    end

    local n = LootProConfig.notifications
    local snapshot = {
        notifications = {},
        cleanMode = LootProConfig.cleanMode,
        showFollowerXP = LootProConfig.showFollowerXP,
        showLootCounts = LootProConfig.showLootCounts,
        showLootIcons = LootProConfig.showLootIcons,
        showMoneyIcons = LootProConfig.showMoneyIcons,
        minQualityOwn = LootProConfig.minQualityOwn,
        minQualityOther = LootProConfig.minQualityOther,
        framedLoot = LootProConfig.framedLoot,
        framedCombat = LootProConfig.framedCombat,
        questColor = LootProConfig.questColor.enabled,
        lootFilters = {},
    }
    for k, v in pairs(n) do snapshot.notifications[k] = v end
    for k, v in pairs(LootProConfig.lootFilters) do snapshot.lootFilters[k] = v end
    local blSnapshot = LootProConfig.lootBlacklist

    for k in pairs(n) do n[k] = true end
    -- The pass/fail check counts ScrollingMessageFrame messages, so run the text path regardless of the user's framed setting.
    LootProConfig.framedLoot = false
    LootProConfig.framedCombat = false
    LootProConfig.cleanMode = true
    LootProConfig.showFollowerXP = true
    LootProConfig.showLootCounts = false
    LootProConfig.showLootIcons = true
    LootProConfig.showMoneyIcons = true
    LootProConfig.minQualityOwn = 0
    LootProConfig.minQualityOther = 0
    -- Quest coloring rewrites the line's own color escape, which the expected-output comparison would read as a mismatch.
    LootProConfig.questColor.enabled = false
    for k in pairs(LootProConfig.lootFilters) do LootProConfig.lootFilters[k] = false end
    LootProConfig.lootBlacklist = { items = {} }

    local recapPrev = self.RecapDetachSession and self:RecapDetachSession()

    local combat = self.combatFrame.display
    local loot = self.lootFrame.display
    combat:Clear()
    loot:Clear()

    local FACTION_UP   = (_G.FACTION_STANDING_INCREASED or "Reputation with %s increased by %d."):format("Silvermoon Court", 250)
    local FACTION_DOWN = (_G.FACTION_STANDING_DECREASED or "Reputation with %s decreased by %d."):format("Bloodsail Buccaneers", 25)
    local CURRENCY_MSG = (_G.CURRENCY_GAINED or "You receive currency: %s."):format("Kej")
    local HEARTHSTONE_LOOT = "You receive loot: |cff9d9d9d|Hitem:6948::::::::70:::::::|h[Hearthstone]|h|r."

    local cases = {
        { name = "Combat Start", event = "PLAYER_REGEN_DISABLED",        arg = nil,                target = combat },
        { name = "Combat End",   event = "PLAYER_REGEN_ENABLED",         arg = nil,                target = combat },
        { name = "XP Gain",      event = "CHAT_MSG_COMBAT_XP_GAIN",      arg = "You gain 1500 experience.", target = combat },
        { name = "Follower XP",  event = "CHAT_MSG_COMBAT_XP_GAIN",      arg = "Pet has gained 500 experience.", target = combat },
        { name = "Skill Gain",   event = "CHAT_MSG_SKILL",               arg = "Your skill in Blacksmithing (Midnight) has increased to 50.", target = combat },
        { name = "Honor",        event = "CHAT_MSG_COMBAT_HONOR_GAIN",   arg = "You have been awarded 15 honor points.", target = combat },
        { name = "Rep Gain",     event = "CHAT_MSG_COMBAT_FACTION_CHANGE", arg = FACTION_UP,       target = combat },
        { name = "Rep Loss",     event = "CHAT_MSG_COMBAT_FACTION_CHANGE", arg = FACTION_DOWN,     target = combat },
        { name = "Delver XP",    event = "CHAT_MSG_SYSTEM",              arg = "Brann Bronzebeard gains 125 Companion XP.", target = combat },
        { name = "Money",        event = "CHAT_MSG_MONEY",               arg = "You loot 12 Gold, 50 Silver, 20 Copper.", target = loot },
        { name = "Currency",     event = "CHAT_MSG_CURRENCY",            arg = CURRENCY_MSG,       target = loot },
        { name = "Loot (item 6948)", event = "CHAT_MSG_LOOT",            arg = HEARTHSTONE_LOOT,   target = loot },
    }

    print("|cFFAAAAFF[LootPro]|r Running regression test (12 cases)...")
    -- Post currency synchronously so the deferred (dedup-timer) output lands within this synchronous test.
    self._regressionTest = true
    local pass, fail = 0, 0
    for _, tc in ipairs(cases) do
        -- Clear first: maxLines caps GetNumMessages(), so without it later cases read before==after and report false FAILs.
        tc.target:Clear()
        local before = tc.target:GetNumMessages()
        local ok, err = pcall(handler, self, tc.event, tc.arg)
        local after = tc.target:GetNumMessages()
        local produced = after > before
        if ok and produced then
            pass = pass + 1
            print(_format("  |cFF00FF00[PASS]|r %-22s (+%d msg)", tc.name, after - before))
        else
            fail = fail + 1
            local reason = (not ok) and ("error: ".._tostring(err)) or "no output produced"
            print(_format("  |cFFFF4040[FAIL]|r %-22s (%s)", tc.name, reason))
        end
    end

    self._regressionTest = nil
    if self.RecapAttachSession then self:RecapAttachSession(recapPrev) end
    for k, v in pairs(snapshot.notifications) do n[k] = v end
    LootProConfig.cleanMode = snapshot.cleanMode
    LootProConfig.showFollowerXP = snapshot.showFollowerXP
    LootProConfig.showLootCounts = snapshot.showLootCounts
    LootProConfig.showLootIcons = snapshot.showLootIcons
    LootProConfig.showMoneyIcons = snapshot.showMoneyIcons
    LootProConfig.minQualityOwn = snapshot.minQualityOwn
    LootProConfig.minQualityOther = snapshot.minQualityOther
    LootProConfig.framedLoot = snapshot.framedLoot
    LootProConfig.framedCombat = snapshot.framedCombat
    LootProConfig.questColor.enabled = snapshot.questColor
    for k, v in pairs(snapshot.lootFilters) do LootProConfig.lootFilters[k] = v end
    LootProConfig.lootBlacklist = blSnapshot

    print(_format("|cFFAAAAFF[LootPro]|r Result: |cFF00FF00%d passed|r, |cFFFF4040%d failed|r (of %d).",
        pass, fail, #cases))
end

do
    local LOOT_TOAST_EVENTS = { "SHOW_LOOT_TOAST", "SHOW_LOOT_TOAST_UPGRADE", "LOOT_ITEM_ROLL_WON" }
    local hiddenToasts = {}

    -- Only Mainline's alert frame registers the toast events, and once hidden here they must stay offered or unticking could never bring them back.
    function addon.LootToastsAvailable()
        local alerts = _G.AlertFrame
        if not (alerts and _G.LootAlertSystem and alerts.IsEventRegistered) then return false end
        if next(hiddenToasts) then return true end
        for i = 1, #LOOT_TOAST_EVENTS do
            if alerts:IsEventRegistered(LOOT_TOAST_EVENTS[i]) then return true end
        end
        return false
    end

    -- Only Blizzard's alert frame stops listening and nothing is re-added from addon code, so no taint reaches the alert system. Only events unregistered here are ever registered again.
    function addon.ApplyLootToasts()
        if not addon.LootToastsAvailable() then return end
        local alerts = _G.AlertFrame
        if LootProConfig and LootProConfig.hideLootToasts then
            for i = 1, #LOOT_TOAST_EVENTS do
                local ev = LOOT_TOAST_EVENTS[i]
                if not hiddenToasts[ev] and alerts:IsEventRegistered(ev) then
                    alerts:UnregisterEvent(ev)
                    hiddenToasts[ev] = true
                end
            end
        else
            for ev in pairs(hiddenToasts) do
                alerts:RegisterEvent(ev)
                hiddenToasts[ev] = nil
            end
        end
    end
end

-- Speedy AutoLoot: loot one slot per timer tick (~30/s), highest slot first. A tight full-loop loot can trip the server's rapid-loot disconnect on big AoE piles, and clearing low slots first would shift higher indices.
do
    local _LootSlot        = LootSlot
    local _LootSlotHasItem = LootSlotHasItem
    local _IsModifiedClick = IsModifiedClick
    local _CloseLoot       = CloseLoot

    local speedyLoot = { ticker = nil, lastCount = nil, slot = 0 }

    local function SpeedyStop()
        if speedyLoot.ticker then
            speedyLoot.ticker:Cancel()
            speedyLoot.ticker = nil
        end
    end

    local function SpeedyTick()
        if speedyLoot.slot >= 1 then
            if _LootSlotHasItem(speedyLoot.slot) then _LootSlot(speedyLoot.slot) end
            speedyLoot.slot = speedyLoot.slot - 1
        else
            SpeedyStop()
        end
    end

    local function SpeedyLootReady()
        if not (LootProConfig and LootProConfig.speedyAutoLoot) then return end
        if _IsModifiedClick and _IsModifiedClick("AUTOLOOTTOGGLE") then return end

        local n = _GetNumLootItems and _GetNumLootItems() or 0
        -- Same loot reported by both LOOT_READY and LOOT_OPENED -> process once.
        if n == 0 or speedyLoot.lastCount == n then return end
        speedyLoot.lastCount = n

        SpeedyStop()
        speedyLoot.slot = n
        speedyLoot.ticker = _NewTicker and _NewTicker(0.03, SpeedyTick, n + 1)
        if not speedyLoot.ticker then
            for i = n, 1, -1 do
                if _LootSlotHasItem(i) then _LootSlot(i) end
            end
        end
    end

    local function SpeedyLootClosed()
        speedyLoot.lastCount = nil
        SpeedyStop()
    end

    local noLootText
    -- A Classic-rules server such as Forever's can open a loot with no slots, and Blizzard's window then sits empty until closed by hand.
    local function CloseEmptyLoot()
        if _GetNumLootItems() > 0 then return end
        if _CloseLoot then _CloseLoot() end
        if not noLootText then
            -- UIErrorsFrame's own size, font and timing.
            noLootText = CreateFrame("MessageFrame", nil, UIParent)
            noLootText:SetSize(512, 60)
            noLootText:SetFrameStrata("DIALOG")
            noLootText:SetFontObject(ErrorFont)
            noLootText:SetJustifyH("CENTER")
            noLootText:SetTimeVisible(2)
            noLootText:SetFadeDuration(0.5)
            noLootText:SetFadePower(3)
        end
        -- Two-thirds of the way up the screen, anchored each time so a UI scale change follows.
        noLootText:ClearAllPoints()
        noLootText:SetPoint("CENTER", UIParent, "CENTER", 0, UIParent:GetHeight() / 6)
        noLootText:Clear()
        noLootText:AddMessage("No loot", 1, 1, 0)
    end

    local speedyLootFrame = CreateFrame("Frame")
    speedyLootFrame:RegisterEvent("LOOT_READY")
    speedyLootFrame:RegisterEvent("LOOT_OPENED")
    speedyLootFrame:RegisterEvent("LOOT_CLOSED")
    speedyLootFrame:SetScript("OnEvent", function(_, event)
        if event == "LOOT_CLOSED" then
            questScanned = 0
            SpeedyLootClosed()
        elseif event == "LOOT_OPENED" and _GetNumLootItems and _GetNumLootItems() == 0 then
            -- Next frame, once every loot window has opened, so one that registered after ours (ElvUI's) still hears the close.
            if _After then _After(0, CloseEmptyLoot) else CloseEmptyLoot() end
        else
            ScanQuestLoot()
            SpeedyLootReady()
        end
    end)
end

for _, v in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_LOGOUT",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "CHAT_MSG_LOOT",
    "CHAT_MSG_CURRENCY",
    "CHAT_MSG_MONEY",
    "CHAT_MSG_SKILL",
    "CHAT_MSG_SYSTEM",
    "CHAT_MSG_COMBAT_FACTION_CHANGE",
    "CHAT_MSG_COMBAT_XP_GAIN",
    "CHAT_MSG_COMBAT_HONOR_GAIN"
}) do
    addon:RegisterEvent(v)
end

local chatHandlers = {}

function chatHandlers.CHAT_MSG_COMBAT_XP_GAIN(_, event, msg, c, n)
    local name, amount2 = _match(msg, "(.+) has gained ([%d%p%s]*%d)%s+%a+")
    if name and amount2 and not _match(msg, "^You") then
        if not LootProConfig.showFollowerXP then return end
        if n.xp then
            name = _gsub(_gsub(name, "|c%x+", ""), "|r", "")
            CombatEmit("+ " .. amount2 .. " XP (" .. name .. ")", c.xp.r, c.xp.g, c.xp.b)
        end
        return
    end
    if n.xp then
        CombatEmit(CleanMessage(msg, event), c.xp.r, c.xp.g, c.xp.b)
    end
end

function chatHandlers.CHAT_MSG_COMBAT_FACTION_CHANGE(_, _, msg, c, n)
    local fac, amt = nil, nil
    if PAT_FACTION_UP then fac, amt = _match(msg, PAT_FACTION_UP) end
    if not amt and PAT_FACTION_UP_AW then fac, amt = _match(msg, PAT_FACTION_UP_AW) end
    local lossFac, lossAmt = nil, nil
    if not amt and PAT_FACTION_DOWN then lossFac, lossAmt = _match(msg, PAT_FACTION_DOWN) end
    if not amt and not lossAmt and PAT_FACTION_DOWN_AW then lossFac, lossAmt = _match(msg, PAT_FACTION_DOWN_AW) end
    if amt and n.repGain then
        CombatEmit("+ " .. amt .. " Rep: " .. (fac or ""), c.repGain.r, c.repGain.g, c.repGain.b)
    elseif lossAmt and n.repLoss then
        CombatEmit("- " .. lossAmt .. " Rep: " .. (lossFac or ""), c.repLoss.r, c.repLoss.g, c.repLoss.b)
    end
end

function chatHandlers.CHAT_MSG_SKILL(_, event, msg, c, n)
    if not n.skill then return end
    CombatEmit(CleanMessage(msg, event), c.skill.r, c.skill.g, c.skill.b)
end

function chatHandlers.CHAT_MSG_COMBAT_HONOR_GAIN(_, event, msg, c, n)
    if not n.honor then return end
    CombatEmit(CleanMessage(msg, event), c.honor.r, c.honor.g, c.honor.b)
end

function chatHandlers.CHAT_MSG_SYSTEM(_, _, msg, c, n)
    if not n.delver then return end
    if _find(msg, "Companion XP") then
        local amt = _match(msg, "gains ([%d,]+) Companion")
        if amt then
            local cD = c.delver or {r=1, g=0.7, b=0.2}
            CombatEmit("+ " .. amt .. " Delver XP", cD.r, cD.g, cD.b)
        end
    end
end

function chatHandlers.CHAT_MSG_MONEY(self, _, msg, c, n)
    local g  = PAT_GOLD   and _match(msg, PAT_GOLD)
    local s  = PAT_SILVER and _match(msg, PAT_SILVER)
    local co = PAT_COPPER and _match(msg, PAT_COPPER)

    local copper = MoneyAmount(g) * 10000 + MoneyAmount(s) * 100 + MoneyAmount(co)
    if LootProConfig.recapEnabled and self.RecapAddMoney then
        self:RecapAddMoney(copper)
    end
    if self.RecapNoteOtherMoney and not self._regressionTest then self:RecapNoteOtherMoney(copper) end

    if n.money then
        if LootProConfig.framedLoot and LootProConfig.mergeRows then
            MoneyRowEmit(addon.lootFrame, copper, c.money.r, c.money.g, c.money.b)
        elseif LootProConfig.cleanMode and LootProConfig.showMoneyIcons then
            local st = ""
            if g  then st = st .. g  .. " |TInterface\\MoneyFrame\\UI-GoldIcon:0|t "   end
            if s  then st = st .. s  .. " |TInterface\\MoneyFrame\\UI-SilverIcon:0|t " end
            if co then st = st .. co .. " |TInterface\\MoneyFrame\\UI-CopperIcon:0|t " end

            LootTextEmit("+ " .. st, c.money.r, c.money.g, c.money.b)
        elseif LootProConfig.cleanMode then
            LootTextEmit(MoneyText(copper), c.money.r, c.money.g, c.money.b)
        else
            LootTextEmit(GetIconString(msg) .. msg, c.money.r, c.money.g, c.money.b)
        end
    end
end

function chatHandlers.CHAT_MSG_CURRENCY(self, event, msg, c, n)
    -- Currency uses |Hcurrency: links (not item:), so GetIconString can't make an icon. Pull icon + total from C_CurrencyInfo.
    local currencyName = ExtractItemName(msg)
    local currencyID = _tonumber(_match(msg, "currency:(%d+)"))
    local amt = _tonumber(_match(msg, "x(%d+)%.?$")) or 1

    local info = currencyID and _GetCurrencyInfo and _GetCurrencyInfo(currencyID)
    -- Checked now, not in the timer, and ahead of the recap tally it also gates. A double-fire repeats amount and post-gain total, a real second gain raises the total.
    local dedupKey = (currencyName or msg) .. "#" .. amt .. "#" .. _tostring(info and info.quantity)
    if IsRecentCurrency(dedupKey) then return end
    MarkCurrencyShown(dedupKey)

    local iconStr, total, iconFileID = "", nil, nil
    local capStr = ""
    if info then
        iconFileID = info.iconFileID
        if LootProConfig.showLootIcons and info.iconFileID then
            iconStr = "|T" .. info.iconFileID .. ":0|t "
        end
        total = info.quantity
        -- maxQuantity/maxWeeklyQuantity are 0 for uncapped currencies.
        if LootProConfig.currencyCap then
            local maxq = info.maxQuantity
            local wk = info.maxWeeklyQuantity
            if maxq and maxq > 0 and total and total >= maxq then
                capStr = " |cFFFF4040(capped)|r"
            elseif wk and wk > 0 and info.quantityEarnedThisWeek and info.quantityEarnedThisWeek >= wk then
                capStr = " |cFFFFA000(weekly cap)|r"
            end
        end
    end

    if LootProConfig.recapEnabled and currencyID and self.RecapAddCurrency then
        self:RecapAddCurrency(currencyID, amt, currencyName, iconFileID)
    end

    if n.currency then
        _curSlot = (_curSlot % POOL_SIZE) + 1
        local p = _curParams[_curSlot]
        p.currencyName = currencyName
        p.iconStr = iconStr
        p.iconTex = LootProConfig.showLootIcons and iconFileID or nil
        p.cName   = currencyName
        p.amt     = amt
        p.total   = total
        p.capStr  = capStr
        p.cR, p.cG, p.cB = c.currency.r, c.currency.g, c.currency.b
        if LootProConfig.cleanMode then
            local cleaned = CleanMessage(msg, event)
            p.cleanMode = true
            p.text      = cleaned
            p.noCount   = IsNoCountItem(cleaned)
        else
            local nc = IsNoCountItem(msg)
            p.cleanMode = false
            p.text      = nc and CleanMessage(msg, event) or msg
            p.noCount   = nc
        end
        if _After and not addon._regressionTest then
            _After(DEDUP_WINDOW, _curFns[_curSlot])
        else
            PostCurrency(p)
        end
    end
end

function chatHandlers.CHAT_MSG_LOOT(self, event, msg, c, n)
    local isSelf, isOwn = IsSelfLoot(msg)
    if n.partyLoot == false and not (isSelf or isOwn) then return end
    local lname = ExtractItemName(msg)
    MarkLootSeen(lname)
    local itemID = _tonumber(_match(msg, "item:(%d+)"))
    local link = _match(msg, "(|c[^|]*|Hitem:.-|h|r)") or _match(msg, "(|Hitem:.-|h%[.-%]|h)")
    -- Retail can color a link with the named |cnIQ<quality>: form, which names the drop's quality outright.
    local rawQ = _tonumber(_match(msg, "|cnIQ(%d+):"))
    if not rawQ then
        local rgbHex = _match(msg, "|c%x%x(%x%x%x%x%x%x)")
        rawQ = rgbHex and QUALITY_BY_RGB[rgbHex:lower()]
    end
    if not rawQ and link then rawQ = _select(3, _GetItemInfo(link)) end
    if not rawQ and itemID then
        rawQ = (_GetItemQualityByID and _GetItemQualityByID(itemID))
               or _select(3, _GetItemInfo(itemID))
    end
    local threshold = (isSelf or isOwn) and LootProConfig.minQualityOwn or LootProConfig.minQualityOther
    local q = rawQ or threshold
    local amt = _tonumber(_match(msg, "x(%d+)%.?$")) or 1

    local isNewApp = false
    local isNotable = false
    local isUpgrade = false
    local isValuable = false
    local rareTriggered = false
    local isQuest = false
    local tertiaryTag = nil
    if isSelf then
        if LootProConfig.recapEnabled and self.RecapAddItem then
            self:RecapAddItem(itemID, amt, q, link)
        end
        if self.WatchOnLoot then
            self:WatchOnLoot(itemID, lname, link)
        end
        local ra = LootProConfig.rareAlert
        if ra and ra.notable and self.IsNotableItem then
            isNotable = self:IsNotableItem(itemID, link)
        end
        if ra and ra.value and ra.value > 0 and self.ItemValue then
            local unit = self:ItemValue(link)
            if unit then
                if unit * amt >= ra.value then isValuable = true end
            elseif itemID and _RequestItemData then
                -- An uncached item has no sell price yet, so warm it for next time instead of reading the miss as worthless.
                _RequestItemData(itemID)
            end
        end
        if (LootProConfig.lootUpgrade or (ra and ra.upgrade)) and self.IsUpgrade then
            isUpgrade = self:IsUpgrade(itemID, link)
        end
        local highIlvl = false
        if ra and ra.ilvl and ra.ilvl > 0 and self.GearItemLevel then
            local ilvl = self:GearItemLevel(itemID, link)
            highIlvl = ilvl ~= nil and ilvl >= ra.ilvl
        end
        rareTriggered = isNotable or isValuable or highIlvl or (isUpgrade and ra and ra.upgrade) or false
        if self.RareOnLoot then
            self:RareOnLoot(q, rareTriggered)
        end
        if LootProConfig.newAppearance and self.IsNewAppearance then
            isNewApp = self:IsNewAppearance(link)
        end
        if LootProConfig.tertiaryStat and self.TertiaryStatTag then
            tertiaryTag = self:TertiaryStatTag(link)
        end
        if IsQuestColorOn() then
            isQuest = IsQuestLoot(itemID)
        end
    end

    -- Hidden items were still tallied above. Only the visible line is suppressed. classIDs: 7=trade goods, 0=consumable, 12=quest, 9=recipe, 2/4=weapon/armor, 3=gem, 8=item enhancement, 15=miscellaneous, 16=glyph.
    local hidden = false
    local lfil = LootProConfig.lootFilters
    if itemID and lfil and (lfil.hideTradeGoods or lfil.hideConsumable or lfil.hideQuest or lfil.hideRecipe
        or lfil.hideGear or lfil.hideGem or lfil.hideEnhancement or lfil.hideMisc or lfil.hideGlyph) then
        local classID = _GetItemInfoInstant and _select(6, _GetItemInfoInstant(itemID))
        if classID == 7 then hidden = lfil.hideTradeGoods
        elseif classID == 0 then hidden = lfil.hideConsumable
        elseif classID == 12 then hidden = lfil.hideQuest
        elseif classID == 9 then hidden = lfil.hideRecipe
        elseif classID == 2 or classID == 4 then hidden = lfil.hideGear
        elseif classID == 3 then hidden = lfil.hideGem
        elseif classID == 8 then hidden = lfil.hideEnhancement
        elseif classID == 15 then hidden = lfil.hideMisc
        elseif classID == 16 then hidden = lfil.hideGlyph end
    end
    if not hidden and lname and addon.BlockMatch and addon:BlockMatch(lname) then
        hidden = true
    end

    -- Quest items are nearly always Common or Poor, so a raised threshold would hide the very drops the feature exists to highlight.
    if n.loot and (q >= threshold or isQuest) and not hidden then
        local lr, lg, lb = c.loot.r, c.loot.g, c.loot.b
        local ra = LootProConfig.rareAlert
        if ra and ra.color and (q >= ra.threshold or rareTriggered) then
            local qc = _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[q]
            if qc then lr, lg, lb = qc.r, qc.g, qc.b end
        end
        local fQuality = q
        if isQuest then
            lr, lg, lb = QuestRGB()
            fQuality = nil
        end
        local ilvlTag = ""
        if LootProConfig.lootIlvl and self.LootItemLevel then
            ilvlTag = self:LootItemLevel(itemID, link) or ""
        end
        local trackTag
        if LootProConfig.upgradeTrack and (isSelf or LootProConfig.upgradeTrackGroup) and self.UpgradeTrackTag then
            trackTag = self:UpgradeTrackTag(itemID, link)
        end
        local marker = ilvlTag .. (trackTag or "") .. (isNewApp and NEW_APPEARANCE_TAG or "") .. (isUpgrade and LootProConfig.lootUpgrade and UPGRADE_TAG or "") .. (tertiaryTag or "")
        -- Framed rows use the item's own name (fName) so lines like "Your X was changed to Y" show just the item, plus the raw icon and category. Only looked up when framed loot is on.
        local fIcon, fCat, fName, fMergeKey
        if LootProConfig.framedLoot then
            -- Caged pets loot as |Hbattlepet: links, so both extractors miss and GetItemInfoInstant would throw on a nil source.
            local iconSrc = itemID or link
            fIcon = iconSrc and LootProConfig.showLootIcons and _GetItemInfoInstant and _select(5, _GetItemInfoInstant(iconSrc)) or nil
            fCat = LootCategory(link, itemID)
            fName = (itemID and _GetItemNameByID and _GetItemNameByID(itemID)) or lname
            if LootProConfig.mergeRows then
                -- A gray quest item must keep its own row, or the junk pile would swallow the thing being highlighted.
                if q == 0 and not isQuest then
                    fMergeKey, fName, fCat = "junk", "Junk Items", nil
                elseif itemID then
                    -- Merging never repaints a row, so a quest drop needs its own key or it inherits an earlier unflagged drop's color.
                    fMergeKey = isQuest and ("quest:" .. itemID) or itemID
                end
            end
        end
        if LootProConfig.cleanMode then
            local cleaned = CleanMessage(msg, event)
            local noCount = IsNoCountItem(cleaned)
            if isQuest then cleaned = RecolorItemLink(cleaned, lr, lg, lb) end

            if itemID and LootProConfig.showLootCounts and _GetItemNameByID then
                -- The running total is only trustworthy once BAG_UPDATE has landed, so every counted line defers and reads it live.
                _lootSlot = (_lootSlot % POOL_SIZE) + 1
                local lp = _lootParams[_lootSlot]
                if lp._pending then PostDeferredLoot(lp) end
                lp._pending = true
                lp._due = _GetTime() + 0.09
                lp.iconStr = GetIconString(msg, itemID)
                lp.cleaned = cleaned
                lp.amt     = amt
                lp.noCount = noCount
                lp.itemID  = itemID
                lp.isSelf  = isSelf or isOwn
                lp.preCount = OwnedCount(itemID) or 0
                lp.cR, lp.cG, lp.cB = lr, lg, lb
                lp.marker  = marker
                lp.fIcon = fIcon; lp.fQuality = fQuality; lp.fCategory = fCat; lp.fName = fName; lp.fLink = link; lp.fCount = nil; lp.fMergeKey = fMergeKey
                if _After and not addon._regressionTest then
                    _After(0.1, _lootFns[_lootSlot])
                else
                    PostDeferredLoot(lp)
                end
            else
                local p = _lootSync
                p.iconStr = GetIconString(msg, itemID); p.cleaned = cleaned
                p.amt = amt; p.noCount = noCount
                p.cR, p.cG, p.cB = lr, lg, lb
                p.marker = marker
                p.fIcon = fIcon; p.fQuality = fQuality; p.fCategory = fCat; p.fName = fName; p.fLink = link; p.fCount = nil; p.fMergeKey = fMergeKey
                p.itemID = itemID
                ShowLoot(p, "")
            end
        else
            local body = isQuest and RecolorItemLink(msg, lr, lg, lb) or msg
            local line = GetIconString(msg, itemID) .. body .. marker
            local salt = itemID and OwnedCount(itemID)
            if not IsDuplicateDisplay(line, salt) then
                if LootProConfig.framedLoot then
                    local nm = fName or lname or CleanMessage(msg, event)
                    RowItem(self.lootFrame, fIcon, fQuality, nm, fCat, amt, nil, lr, lg, lb, link, fMergeKey, marker)
                else
                    self.lootFrame.display:AddMessage(line, lr, lg, lb)
                end
            end
        end
    end
end

addon:SetScript("OnEvent", function(self, event, ...)
    local arg1 = ...

    if event == "ADDON_LOADED" and arg1 == addonName then
        self:InitSettings()
        self.LDBIcon:Register("LootPro", self.lootProLDB, LootProConfig.minimap)
        self:UnregisterEvent("ADDON_LOADED")
        return

    elseif event == "PLAYER_LOGIN" then
        if not self:IsReady() then self:InitSettings() end
        if ns.UI then ns.UI:Initialize() end
        self:UpdateAllVisuals()
        self:ApplyLootToasts()
        -- Register the Masque group now (not lazily on first loot) so "Loot Pro" appears in Masque's config right away.
        GetMasqueGroup()

        -- Deferred past the PLAYER_LOGIN burst, which won't render a popup reliably.
        local function ShowLoginPopup()
            if not (ns.WhatsNew and addon:IsReady()) then return end
            if addon.firstInstall then ns.WhatsNew.Welcome() else ns.WhatsNew.OnLogin() end
        end
        if _After then _After(1.5, ShowLoginPopup) else ShowLoginPopup() end

    elseif event == "PLAYER_ENTERING_WORLD" then
        if self.RecapLoad then self:RecapLoad() end
        return

    elseif event == "PLAYER_LOGOUT" then
        if self.RecapPersist then self:RecapPersist() end
        return

    elseif self:IsReady() then
        local c = LootProConfig.colors
        local n = LootProConfig.notifications

        if event == "PLAYER_REGEN_DISABLED" then
            if n.combatEnter then
                CombatEmit(LootProConfig.combatEnterText, c.combatEnter.r, c.combatEnter.g, c.combatEnter.b)
            end
            return

        elseif event == "PLAYER_REGEN_ENABLED" then
            if n.combatLeave then
                CombatEmit(LootProConfig.combatLeaveText, c.combatLeave.r, c.combatLeave.g, c.combatLeave.b)
            end
            return
        end

        if not arg1 or type(arg1) ~= "string" then return end

        -- 12.0 secret values: the CHAT_MSG payload is a secret string in active encounters. Any string op throws, so skip the line.
        if _issecret and _issecret(arg1) then return end

        local onChat = chatHandlers[event]
        if onChat then onChat(self, event, arg1, c, n) end
    end
end)