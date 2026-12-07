local _, ns = ...
local addon = ns.addon

local Reports = {}
ns.Reports = Reports

local _time = time
local _date = date
local _After = C_Timer and C_Timer.After
local _issecret = issecretvalue
local _match = string.match
local _gsub = string.gsub
local _format = string.format
local _tonumber = tonumber
local _select = select
local _max = math.max
local _GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local _GetItemQualityByID = C_Item and C_Item.GetItemQualityByID

local GRACE = 600
local CAP_ROWS, CAP_PLAYERS, CAP_BOSSES = 200, 40, 20
local KIND_BY_TYPE = { party = "dungeons", raid = "raids", scenario = "delves" }

local function cfg() return LootProConfig and LootProConfig.reports end

local Repair

local function Store()
    local s = _G.LootProReports
    if type(s) ~= "table" then
        s = {}
        _G.LootProReports = s
    end
    if type(s.runs) ~= "table" then s.runs = {} end
    if type(s.open) ~= "table" then s.open = nil end
    for i = 1, #s.runs do Repair(s.runs[i]) end
    if s.open then Repair(s.open) end
    return s
end

local function Secret(v) return _issecret and _issecret(v) end

local function Plain(s)
    if type(s) ~= "string" or Secret(s) then return nil end
    s = _gsub(s, "|H[^|]*|h(.-)|h", "%1")
    s = _gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    return (_gsub(s, "|r", ""))
end

-- Loot lines are built from the client's own format strings, so other locales and their argument order still parse.
local LOOT_FORMATS = {}
do
    local function add(key, nameArg, countArg)
        local fmt = _G[key]
        if type(fmt) ~= "string" or fmt == "" then return end
        local order, n = {}, 0
        local pat = _gsub(fmt, "%%(%d?)%$?([sd])", function(pos, kind)
            n = n + 1
            order[n] = _tonumber(pos) or n
            return "\1" .. kind
        end)
        pat = _gsub(pat, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        pat = _gsub(pat, "\1s", "(.+)")
        pat = _gsub(pat, "\1d", "(%%d+)")
        local e = { pat = "^" .. pat .. "$" }
        for i = 1, n do
            if order[i] == nameArg then e.nameAt = i end
            if order[i] == countArg then e.countAt = i end
        end
        LOOT_FORMATS[#LOOT_FORMATS + 1] = e
    end
    add("LOOT_ITEM_SELF_MULTIPLE", nil, 2)
    add("LOOT_ITEM_PUSHED_SELF_MULTIPLE", nil, 2)
    add("LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", nil, 2)
    add("LOOT_ITEM_SELF")
    add("LOOT_ITEM_PUSHED_SELF")
    add("LOOT_ITEM_BONUS_ROLL_SELF")
    add("LOOT_ITEM_MULTIPLE", 1, 3)
    add("LOOT_ITEM_PUSHED_MULTIPLE", 1, 3)
    add("LOOT_ITEM_BONUS_ROLL_MULTIPLE", 1, 3)
    add("LOOT_ITEM", 1)
    add("LOOT_ITEM_PUSHED", 1)
    add("LOOT_ITEM_BONUS_ROLL", 1)
end

local function ParseLooter(msg)
    for i = 1, #LOOT_FORMATS do
        local e = LOOT_FORMATS[i]
        local a, b, c = _match(msg, e.pat)
        if a then
            local count = e.countAt and _tonumber((_select(e.countAt, a, b, c))) or 1
            if not e.nameAt then return nil, count end
            local name = Plain((_select(e.nameAt, a, b, c)))
            if not name then return false end
            return name, count
        end
    end
    return false
end

local QUALITY_BY_HEX = {}
do
    local qc = _G.ITEM_QUALITY_COLORS
    if qc then
        for q = 0, 10 do
            local c = qc[q]
            if c and c.hex then QUALITY_BY_HEX[c.hex:sub(-6):lower()] = q end
        end
    end
end

local function LinkQuality(link, itemID)
    local q = _tonumber(_match(link, "|cnIQ(%d+):"))
    if q then return q end
    local hex = _match(link, "^|c%x%x(%x%x%x%x%x%x)")
    q = hex and QUALITY_BY_HEX[hex:lower()]
    if q then return q end
    q = itemID and _GetItemQualityByID and _GetItemQualityByID(itemID)
    return q or _select(3, _GetItemInfo(link))
end

local function MoneyPattern(fmt)
    if not fmt then return nil end
    fmt = _gsub(fmt, "([%.%[%]%(%)%+%-%?%^%$])", "%%%1")
    return (_gsub(fmt, "%%d", "([%%d%%p]+)"))
end
local PAT_MONEY = {
    { MoneyPattern(_G.GOLD_AMOUNT or "%d Gold"), 10000 },
    { MoneyPattern(_G.SILVER_AMOUNT or "%d Silver"), 100 },
    { MoneyPattern(_G.COPPER_AMOUNT or "%d Copper"), 1 },
}

local function UnitFullName(unit)
    local n, r = UnitName(unit)
    if not n or Secret(n) or Secret(r) or n == _G.UNKNOWNOBJECT then return nil end
    return (r and r ~= "") and (n .. "-" .. r) or n
end

-- Forever's loot lines write "Name Realm" where the roster says "Name-Realm", and a character name holds neither.
local function ShortName(name)
    return type(name) == "string" and _match(name, "^[^%s%-]+") or nil
end

local function FindIn(list, name)
    local short = ShortName(name)
    for i = 1, #list do
        if list[i].name == name then return list[i] end
    end
    for i = 1, #list do
        if short and ShortName(list[i].name) == short then return list[i] end
    end
end

local function FindPlayer(run, name) return FindIn(run.players, name) end

-- Runs saved before v = 1 held each looter twice (by roster name and by loot-line name) and a class ID in me.
function Repair(run)
    if run.v or type(run.players) ~= "table" then return end
    local kept = {}
    for i = 1, #run.players do
        local p = run.players[i]
        p.me = p.me == true or nil
        local into = FindIn(kept, p.name)
        if into then
            into.class = into.class or p.class
            for j = 1, #p.items do into.items[#into.items + 1] = p.items[j] end
        else
            kept[#kept + 1] = p
        end
    end
    run.players = kept
    run.v = 1
end

local function AddPlayer(run, name, class, me)
    local p = FindPlayer(run, name)
    if p then
        if class and not p.class then p.class = class end
        return p
    end
    if #run.players >= CAP_PLAYERS then return nil end
    p = { name = name, class = class, me = me or nil, items = {} }
    run.players[#run.players + 1] = p
    return p
end

local function EachMember(fn)
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if n == 0 then return end
    local raid = IsInRaid()
    for i = 1, raid and n or n - 1 do
        local unit = (raid and "raid" or "party") .. i
        if not UnitIsUnit(unit, "player") then fn(unit) end
    end
end

local function ClassOf(name)
    local class
    EachMember(function(unit)
        if not class and ShortName(UnitFullName(unit)) == ShortName(name) then class = _select(2, UnitClass(unit)) end
    end)
    return class
end

local function AddRoster(run)
    EachMember(function(unit)
        local name = UnitFullName(unit)
        if name then AddPlayer(run, name, (_select(2, UnitClass(unit)))) end
    end)
end

local function Open() return _G.LootProReports and _G.LootProReports.open end

local function Active()
    local run = Open()
    return run and not run.leftAt and not run.ghost and run or nil
end

local xpNow, xpMax, xpLevel
local function ReadXP()
    xpNow, xpMax, xpLevel = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
end

local function JournalInstance()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local EJ = C_EncounterJournal
    local jid = mapID and EJ and EJ.GetInstanceForGameMap and EJ.GetInstanceForGameMap(mapID)
    if not jid and mapID and _G.EJ_GetInstanceForMap then jid = _G.EJ_GetInstanceForMap(mapID) end
    return jid, mapID
end

local function ReadEncounters(jid, selected)
    local ids = {}
    for i = 1, 40 do
        local name, _, _, _, _, _, encounterID = EJ_GetEncounterInfoByIndex(i, (not selected) and jid or nil)
        if not name then break end
        if encounterID then ids[#ids + 1] = encounterID end
    end
    return ids
end

-- Some clients answer only for the journal's selected instance, so select it, unless the player has the journal open.
local function JournalBosses()
    local jid = JournalInstance()
    if not (jid and EJ_GetEncounterInfoByIndex) then return nil end
    local ids = ReadEncounters(jid)
    if #ids == 0 and EJ_SelectInstance and not (_G.EncounterJournal and _G.EncounterJournal:IsShown()) then
        EJ_SelectInstance(jid)
        ids = ReadEncounters(jid, true)
    end
    return #ids > 0 and ids or nil
end

local function BossList(run)
    if not run.bossIDs then run.bossIDs = JournalBosses() end
end

local LEDGER_CAP = 400

local function Floor()
    local c = cfg()
    return (c and c.minQuality) or 2
end

local function AddRow(run, p, link, itemID, q, count)
    for i = 1, #p.items do
        local it = p.items[i]
        if it.link == link then
            it.n = it.n + count
            return
        end
    end
    if run.rows >= CAP_ROWS then return end
    run.rows = run.rows + 1
    p.items[#p.items + 1] = { link = link, id = itemID, q = q, n = count }
end

-- Chat, the boss loot banner and the roll history can each report one item, so the count is the most any one source saw.
local function Credit(run, p, link, itemID, q, count, source)
    local ledger = run.ledger
    if not ledger then
        ledger = {}
        run.ledger, run.ledgerN = ledger, 0
    end
    local key = (ShortName(p.name) or "?") .. "|" .. tostring(itemID or link)
    local e = ledger[key]
    if not e then
        if run.ledgerN >= LEDGER_CAP then return end
        run.ledgerN = run.ledgerN + 1
        e = {}
        ledger[key] = e
    end
    local before = _max(e.chat or 0, e.enc or 0, e.roll or 0)
    e[source] = (e[source] or 0) + count
    local add = _max(e.chat or 0, e.enc or 0, e.roll or 0) - before
    if add <= 0 then return end
    if p.me then run.itemCount = run.itemCount + add end
    AddRow(run, p, link, itemID, q, add)
end

local function Receiver(run, name, class, link, itemID)
    if type(name) ~= "string" or type(link) ~= "string" or Secret(name) or Secret(link) then return nil end
    name = Plain(name)
    if not name then return nil end
    local q = LinkQuality(link, itemID)
    local p = FindPlayer(run, name)
    if not (p and p.me) and q and q < Floor() then return nil end
    if not p then
        p = AddPlayer(run, name, (type(class) == "string" and not Secret(class)) and class or ClassOf(name))
    end
    return p, q
end

local STATE_WORD, TYPE_WORD = {}, {}
do
    local S = Enum and Enum.EncounterLootDropRollState
    if S then
        local words = { NeedMainSpec = _G.NEED or "Need", NeedOffSpec = _G.NEED or "Need", Transmog = "Transmog",
                        Greed = _G.GREED or "Greed" }
        for field, word in pairs(words) do
            if S[field] then STATE_WORD[S[field]] = word end
        end
    end
    TYPE_WORD[1], TYPE_WORD[2] = _G.NEED or "Need", _G.GREED or "Greed"
end

local function RollKey(name, itemID) return (ShortName(name) or "?") .. "|" .. tostring(itemID) end

local function Won(run, name, class, link, word, roll)
    local itemID = type(link) == "string" and not Secret(link) and _tonumber(_match(link, "item:(%d+)")) or nil
    local p, q = Receiver(run, name, class, link, itemID)
    if not p then return end
    if word then
        local rolls = run.rolls or {}
        run.rolls = rolls
        rolls[RollKey(p.name, itemID)] = (type(roll) == "number" and not Secret(roll)) and (word .. " " .. roll) or word
    end
    Credit(run, p, link, itemID, q, 1, "roll")
end

local HistoryDrop = C_LootHistory and C_LootHistory.GetSortedInfoForDrop
local HistoryItem = C_LootHistory and C_LootHistory.GetItem
local HistoryPlayer = C_LootHistory and C_LootHistory.GetPlayerInfo
local HistoryCount = C_LootHistory and C_LootHistory.GetNumItems

-- Classic's history keeps finished rolls until it fills, so the ones already there when a run starts are marked read.
local function ClassicRolls(run, markOnly)
    if not (HistoryItem and HistoryPlayer and HistoryCount) then return end
    local seen = run.rollSeen or {}
    run.rollSeen = seen
    for hid = 1, HistoryCount() or 0 do
        local rollID, link, _, done, winnerIdx = HistoryItem(hid)
        local key = rollID and link and (tostring(rollID) .. ":" .. tostring(link))
        if key and done and not seen[key] then
            seen[key] = true
            if not markOnly and winnerIdx then
                local name, class, rollType, roll = HistoryPlayer(hid, winnerIdx)
                -- A disenchant roll's winner gets the materials, which their own loot line reports.
                if rollType ~= 3 then Won(run, name, class, link, TYPE_WORD[rollType], roll) end
            end
        end
    end
end

local DM = C_DamageMeter
local DM_KINDS = {}
do
    local T = Enum and Enum.DamageMeterType
    if T then
        DM_KINDS = { { T.DamageDone, "dmg" }, { T.HealingDone, "heal" }, { T.Interrupts, "ints" }, { T.Deaths, "dead" } }
    end
end

local function ReadSession(run, id)
    for k = 1, #DM_KINDS do
        local field = DM_KINDS[k][2]
        local ok, session = pcall(DM.GetCombatSessionFromID, id, DM_KINDS[k][1])
        local sources = ok and type(session) == "table" and session.combatSources
        for j = 1, type(sources) == "table" and #sources or 0 do
            local src = sources[j]
            local p
            if src.isLocalPlayer == true then
                p = run.players[1]
            elseif type(src.name) == "string" and not Secret(src.name) then
                p = FindPlayer(run, Plain(src.name))
            end
            local amt = src.totalAmount
            if p and type(amt) == "number" and not Secret(amt) then
                -- The meter lists each death as its own entry, so an entry counts one death whatever its amount.
                if field == "dead" and type(src.deathRecapID) == "number" and src.deathRecapID ~= 0 then amt = 1 end
                p[field] = (p[field] or 0) + amt
                run.stats = true
            end
        end
    end
end

-- Readings are secret in combat, and the newest fight can still grow until the run ends.
local function ReadMeter(run, mode)
    if not (DM and DM.GetAvailableCombatSessions and DM.GetCombatSessionFromID and #DM_KINDS > 0) then return end
    if InCombatLockdown() then
        if mode == "mark" then run.dmLate = true end
        return
    end
    if run.dmLate and mode == "run" then mode = "mark" end
    run.dmLate = nil
    local ok, list = pcall(DM.GetAvailableCombatSessions)
    if not ok or type(list) ~= "table" then return end
    local top = 0
    for i = 1, #list do
        local id = type(list[i]) == "table" and list[i].sessionID
        if type(id) == "number" and not Secret(id) and id > top then top = id end
    end
    -- Session IDs start over after a relog, so a newest ID below the last one seen means the old ones are gone.
    if not run.dmSeen or (run.dmTop and top < run.dmTop) then run.dmSeen = {} end
    run.dmTop = top
    local seen = run.dmSeen
    for i = 1, #list do
        local id = type(list[i]) == "table" and list[i].sessionID
        if type(id) == "number" and not Secret(id) and not seen[id] and (mode ~= "run" or id < top) then
            seen[id] = true
            if mode ~= "mark" then pcall(ReadSession, run, id) end
        end
    end
end

local function DelveState()
    local P = C_PartyInfo
    if not (P and P.IsDelveInProgress) then return false, false end
    local okA, active = pcall(P.IsDelveInProgress)
    local okB, done = pcall(P.IsDelveComplete)
    return okA and active == true, okB and done == true
end

local function Killed(run, id)
    for i = 1, #run.bosses do
        if run.bosses[i].id == id then return true end
    end
end

local function CheckComplete(run)
    if run.complete then return end
    BossList(run)
    local ids = run.bossIDs
    if not ids then return end
    -- Some dungeons have optional bosses, so the last boss in the journal dying also ends the run.
    if Killed(run, ids[#ids]) then
        run.complete = "bosses"
        return
    end
    for i = 1, #ids do
        if not Killed(run, ids[i]) then return end
    end
    run.complete = "bosses"
end

-- A run closed at login long after it ended gets no notice: the player has moved on.
local NOTICE_LATE = 900

local function Notice(run)
    local c = cfg()
    if not (c and ns.ReportsWindow) or _time() - run.finish > NOTICE_LATE then return end
    ns.ReportsWindow.Notify(run, c.notice)
end

local graceGen = 0

local function End(run, finish)
    local s = Store()
    if s.open == run then s.open = nil end
    graceGen = graceGen + 1
    if not run.complete and #run.bosses == 0 then
        if ns.ReportsWindow then ns.ReportsWindow.Refresh() end
        return
    end
    if not run.leftAt then ReadMeter(run, "end") end
    run.finish = finish or _time()
    run.bossTotal = run.bossIDs and #run.bossIDs or nil
    run.bossIDs, run.leftAt, run.ghost, run.seen, run.key = nil, nil, nil, nil, nil
    run.ledger, run.ledgerN, run.dmSeen, run.dmTop, run.dmLate, run.rollSeen, run.dropSeen = nil, nil, nil, nil, nil, nil, nil
    table.insert(s.runs, 1, run)
    local keep = (cfg() and cfg().keep) or 10
    for i = #s.runs, keep + 1, -1 do s.runs[i] = nil end
    Notice(run)
    if ns.ReportsWindow then ns.ReportsWindow.Refresh() end
end

local function Start(kind, name, diffID, diffName, instanceID, key)
    ReadXP()
    local run = {
        key = key, kind = kind, name = name, diff = diffName, diffID = diffID, instanceID = instanceID,
        v = 1, start = _time(), level = xpLevel, levelEnd = xpLevel, xp = 0, copper = 0, deaths = 0,
        itemCount = 0, grayCount = 0, grayValue = 0, rows = 0, bosses = {}, players = {},
    }
    AddPlayer(run, UnitFullName("player") or "?", _select(2, UnitClass("player")), true)
    AddRoster(run)
    Store().open = run
    BossList(run)
    ReadMeter(run, "mark")
    ClassicRolls(run, true)
end

local Evaluate

local function ArmGrace(run)
    graceGen = graceGen + 1
    local gen = graceGen
    local wait = _max(run.leftAt + GRACE - _time(), 0) + 1
    if _After then
        _After(wait, function()
            if gen == graceGen then Evaluate() end
        end)
    end
end

local loaded, zoning, zoneAt = false, 0, nil

function Evaluate()
    local c = cfg()
    if not (c and addon:IsReady()) then return end
    local now = _time()
    local run = Open()
    local inInst, iType = IsInInstance()
    local name, _, diffID, diffName, _, _, _, instanceID = GetInstanceInfo()
    local key = inInst and instanceID and (instanceID .. ":" .. (diffID or 0)) or nil

    if not loaded then
        loaded = true
        ReadXP()
        -- A logout stamps the run. Back within the grace window resumes it, later ends it where it stopped.
        if run and run.seen then
            if now - run.seen >= GRACE then
                End(run, run.leftAt or run.seen)
                run = nil
            else
                -- A ghost's corpse run never ends the run, so only a living player left at the logout.
                if key ~= run.key and not run.leftAt and not UnitIsDeadOrGhost("player") then
                    run.leftAt = run.seen
                    ReadMeter(run, "end")
                end
                run.seen = nil
            end
        end
    end

    if run then
        if key and key == run.key then
            if run.leftAt then ReadMeter(run, "mark") end
            run.leftAt, run.ghost = nil, nil
            return
        end
        if inInst then
            End(run, run.leftAt or now)
        elseif run.complete then
            if zoning == 0 then End(run, run.leftAt or ((zoneAt and now - zoneAt <= 5) and zoneAt) or now) end
            return
        elseif UnitIsDeadOrGhost("player") then
            -- A released ghost lands outside on a corpse run, which never ends the run.
            run.ghost = true
            return
        else
            run.ghost = nil
            if not run.leftAt then
                -- A finder group drops you at the door, so a requeue into the same dungeon starts a new run.
                if #run.players > 1 and not IsInGroup() then
                    End(run, now)
                    return
                end
                run.leftAt = now
                -- Fights outside the instance are not the run's, so its meter is closed at the door.
                ReadMeter(run, "end")
            end
            if now - run.leftAt >= GRACE then
                End(run, run.leftAt)
            else
                ArmGrace(run)
            end
            return
        end
    end

    local kind = inInst and KIND_BY_TYPE[iType]
    if inInst and DelveState() then kind = "delves" end
    if kind and c.enabled and c[kind] and key then
        Start(kind, name, diffID, diffName, instanceID, key)
    end
end

local function OnLoot(msg)
    local run = Active()
    if not run or type(msg) ~= "string" or Secret(msg) then return end
    local looter, count = ParseLooter(msg)
    if looter == false then return end
    local link = _match(msg, "(|c[^|]*|Hitem:.-|h|r)") or _match(msg, "(|Hitem:.-|h%[.-%]|h)")
    if not link then return end
    local itemID = _tonumber(_match(link, "item:(%d+)"))
    local q = LinkQuality(link, itemID)
    local p
    if looter then
        if q and q < Floor() then return end
        p = FindPlayer(run, looter)
        if not (p and p.class) then p = AddPlayer(run, looter, ClassOf(looter)) end
    else
        p = run.players[1]
        if q == 0 then
            run.itemCount = run.itemCount + count
            run.grayCount = run.grayCount + count
            run.grayValue = run.grayValue + (_select(11, _GetItemInfo(link)) or 0) * count
            return
        end
    end
    if p then Credit(run, p, link, itemID, q, count, "chat") end
end

local function OnMoney(msg)
    local run = Active()
    if not run or type(msg) ~= "string" or Secret(msg) then return end
    local copper = 0
    for i = 1, #PAT_MONEY do
        local pat = PAT_MONEY[i]
        local amt = pat[1] and _match(msg, pat[1])
        if amt then copper = copper + (_tonumber((_gsub(amt, "%D", ""))) or 0) * pat[2] end
    end
    run.copper = run.copper + copper
end

local handlers = {}

function handlers.PLAYER_ENTERING_WORLD()
    -- The instance can read stale for a moment after a loading screen, so a finished run waits for the second look.
    zoneAt = _time()
    if not _After then return Evaluate() end
    zoning = zoning + 1
    _After(2, function()
        zoning = zoning - 1
        Evaluate()
    end)
    Evaluate()
end
handlers.ZONE_CHANGED_NEW_AREA = Evaluate
handlers.PLAYER_ALIVE = Evaluate
handlers.PLAYER_UNGHOST = Evaluate
handlers.CHAT_MSG_LOOT = OnLoot
handlers.CHAT_MSG_MONEY = OnMoney

function handlers.PLAYER_LOGOUT()
    local run = Open()
    if run then run.seen = _time() end
end

function handlers.ENCOUNTER_END(encounterID, encounterName, _, _, success)
    local run = Active()
    if not run or success ~= 1 or Secret(encounterID) or Killed(run, encounterID) then return end
    if #run.bosses < CAP_BOSSES then
        run.bosses[#run.bosses + 1] = { id = encounterID, name = Plain(encounterName), t = _time() }
    end
    CheckComplete(run)
end

local function Completed(how)
    local run = Active()
    if run and not run.complete then run.complete = how end
end
function handlers.LFG_COMPLETION_REWARD() Completed("lfg") end

function handlers.CHALLENGE_MODE_COMPLETED()
    local run = Active()
    if not run then return end
    Completed("key")
    local CM = C_ChallengeMode
    local ok, info = pcall(CM and CM.GetChallengeCompletionInfo)
    if not ok or type(info) ~= "table" or type(info.level) ~= "number" or Secret(info.level) then return end
    local m = { level = info.level, onTime = info.onTime == true, up = info.keystoneUpgradeLevels, ms = info.time }
    if CM.GetMapUIInfo and info.mapChallengeModeID then
        local okMap, _, _, limit = pcall(CM.GetMapUIInfo, info.mapChallengeModeID)
        if okMap and type(limit) == "number" then m.limit = limit end
    end
    run.mplus = m
end

function handlers.SCENARIO_COMPLETED()
    local run = Active()
    if run and run.kind == "delves" then Completed("scenario") end
end

function handlers.SCENARIO_CRITERIA_UPDATE()
    local run = Active()
    if run and run.kind == "delves" and not run.complete and _select(2, DelveState()) then run.complete = "delve" end
end

function handlers.ENCOUNTER_LOOT_RECEIVED(_, itemID, link, quantity, playerName, className)
    local run = Active()
    if not run then return end
    if Secret(itemID) or type(itemID) ~= "number" then itemID = nil end
    local p, q = Receiver(run, playerName, className, link, itemID)
    if not p then return end
    local n = (type(quantity) == "number" and not Secret(quantity) and quantity > 0) and quantity or 1
    Credit(run, p, link, itemID or _tonumber(_match(link, "item:(%d+)")), q, n, "enc")
end

-- A drop's history updates with every roll, so each finished drop is read once.
function handlers.LOOT_HISTORY_UPDATE_DROP(encounterID, listID)
    local run = Active()
    if not (run and HistoryDrop) or Secret(encounterID) or Secret(listID) then return end
    local key = tostring(encounterID) .. ":" .. tostring(listID)
    if run.dropSeen and run.dropSeen[key] then return end
    local ok, drop = pcall(HistoryDrop, encounterID, listID)
    local w = ok and type(drop) == "table" and drop.winner
    if type(w) ~= "table" then return end
    run.dropSeen = run.dropSeen or {}
    run.dropSeen[key] = true
    local state = w.state
    Won(run, w.playerName, w.playerClass, drop.itemHyperlink, not Secret(state) and STATE_WORD[state] or nil, w.roll)
end

function handlers.LOOT_HISTORY_ROLL_COMPLETE()
    local run = Active()
    if run then ClassicRolls(run) end
end
handlers.LOOT_ROLLS_COMPLETE = handlers.LOOT_HISTORY_ROLL_COMPLETE

function handlers.PLAYER_REGEN_ENABLED()
    if not (Active() and _After) then return end
    _After(1, function()
        local run = Active()
        if run then ReadMeter(run, "run") end
    end)
end

-- A key changes the difficulty once it starts, so a run with no kill yet starts over at the key.
function handlers.CHALLENGE_MODE_START()
    local run = Active()
    if run and #run.bosses == 0 then
        Store().open = nil
        Evaluate()
    end
end

function handlers.PLAYER_XP_UPDATE(unit)
    if unit and unit ~= "player" then return end
    local now, mx, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    local run = Active()
    if xpLevel and level < xpLevel then level = xpLevel end
    -- UnitLevel can still read the old level when the bar wraps on a ding.
    local wrapped = xpNow and xpLevel and level == xpLevel and now < xpNow
    if run and xpNow then
        local gain = 0
        if wrapped or level > xpLevel then
            gain = (xpMax - xpNow) + now
        elseif level == xpLevel then
            gain = now - xpNow
        end
        if gain > 0 then run.xp = run.xp + gain end
    end
    if wrapped then level = level + 1 end
    if run then run.levelEnd = level end
    xpNow, xpMax, xpLevel = now, mx, level
end

function handlers.PLAYER_LEVEL_UP(level)
    local run = Active()
    if run and type(level) == "number" then run.levelEnd = level end
end

function handlers.PLAYER_DEAD()
    local run = Active()
    if run then run.deaths = run.deaths + 1 end
end

function handlers.GROUP_ROSTER_UPDATE()
    local run = Open()
    if not run then return end
    if not run.leftAt and not run.ghost then
        AddRoster(run)
    elseif #run.players > 1 and not IsInGroup() then
        End(run, run.leftAt or _time())
    end
end

-- A reset of the instance you left means coming back starts a new run.
local PAT_RESET = _G.INSTANCE_RESET_SUCCESS and ("^" .. _gsub(_gsub(_G.INSTANCE_RESET_SUCCESS,
    "([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"), "%%s", "(.+)") .. "$")
function handlers.CHAT_MSG_SYSTEM(msg)
    local run = Open()
    if not (run and PAT_RESET and (run.leftAt or run.ghost)) or type(msg) ~= "string" or Secret(msg) then return end
    if _match(msg, PAT_RESET) == run.name then End(run, run.leftAt or _time()) end
end

local frame = CreateFrame("Frame")
for event in pairs(handlers) do
    -- Classic clients lack some of these events, and registering an unknown one throws.
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, ...)
    handlers[event](...)
end)

local function ClassHex(class)
    local cc = class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
    return cc and cc.colorStr and ("|c" .. cc.colorStr) or "|cFFFFFFFF"
end

local function Out(text) print(text) end

local function PrintRun(run, live)
    local dur = (run.finish or _time()) - run.start
    Out(_format("|cFFAAAAFF[LootPro]|r |cFFFFD100%s|r (%s), %s, %s%s", run.name or "?", run.diff or "?",
        _date("%b %d %H:%M", run.start), addon:RecapFormatDuration(dur), live and ", in progress" or ""))
    local names = {}
    for i = 1, #run.bosses do names[i] = run.bosses[i].name or "?" end
    Out(_format("  Bosses %d%s: %s", #run.bosses, run.bossTotal and ("/" .. run.bossTotal) or "",
        #names > 0 and table.concat(names, ", ") or "none"))
    local xp = run.xp > 0 and _format("%d", run.xp) or "0"
    if run.levelEnd and run.level and run.levelEnd > run.level then
        xp = xp .. _format(" (Level %d -> %d)", run.level, run.levelEnd)
    end
    Out(_format("  Gold %s, Items %d, XP %s, Deaths %d%s", addon:RecapFormatMoney(run.copper), run.itemCount, xp,
        run.deaths, run.complete and "" or ", not finished"))
    if run.grayCount > 0 then
        Out(_format("  Gray items %d, worth %s", run.grayCount, addon:RecapFormatMoney(run.grayValue)))
    end
    for i = 1, #run.players do
        local p = run.players[i]
        local label = ClassHex(p.class) .. (p.me == true and "You" or p.name) .. "|r"
        if #p.items == 0 then
            Out("  " .. label .. ": no loot")
        else
            local line = {}
            for j = 1, #p.items do
                local it = p.items[j]
                line[#line + 1] = it.n > 1 and (it.link .. "x" .. it.n) or it.link
                if #line == 6 or j == #p.items then
                    Out("  " .. label .. ": " .. table.concat(line, ", "))
                    line = {}
                end
            end
        end
    end
end

local sample

function Reports.Sample()
    if sample then return sample end
    local now = _time()
    local function it(id, name, q, n)
        local hex = ({ [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee" })[q] or "ffffffff"
        return { link = ("|c%s|Hitem:%d::::::::::::::::|h[%s]|h|r"):format(hex, id, name), id = id, q = q, n = n or 1 }
    end
    sample = {
        v = 1, kind = "dungeons", name = "The Deadmines", diff = "Normal", diffID = 1, start = now - 1830, finish = now,
        level = 18, levelEnd = 19, xp = 9420, copper = 18734, deaths = 1, itemCount = 23, grayCount = 9,
        grayValue = 3150, rows = 0, bossTotal = 5, complete = "bosses",
        bosses = {
            { id = 1, name = "Glubtok", t = now - 1500 }, { id = 2, name = "Helix Gearbreaker", t = now - 1200 },
            { id = 3, name = "Foe Reaper 5000", t = now - 900 }, { id = 4, name = "Admiral Ripsnarl", t = now - 600 },
            { id = 5, name = "Captain Cookie", t = now - 300 },
        },
        players = {
            { name = UnitName("player") or "You", class = _select(2, UnitClass("player")), me = true,
              items = { it(5191, "Cruel Barb", 3), it(2589, "Linen Cloth", 1, 6) } },
            { name = "Brannoc", class = "WARRIOR", items = { it(5196, "Smite's Reaver", 3) } },
            { name = "Elowyn", class = "PRIEST", items = { it(5193, "Cape of the Brotherhood", 3),
              it(10403, "Blackened Defias Belt", 2) } },
            { name = "Tamsin", class = "HUNTER", items = {} },
            { name = "Orrik", class = "SHAMAN", items = { it(5192, "Thief's Blade", 3) } },
        },
        rolls = { ["Brannoc|5196"] = (_G.NEED or "Need") .. " 74", ["Orrik|5192"] = (_G.GREED or "Greed") .. " 51" },
    }
    if DM then
        sample.stats = true
        local numbers = { { 412000, 18500, 3, 0 }, { 655000, 0, 5, 1 }, { 98000, 702000, 0, 0 }, { 580000, 0, 2, 1 },
            { 301000, 96000, 4, 0 } }
        for i, p in ipairs(sample.players) do
            p.dmg, p.heal, p.ints, p.dead = numbers[i][1], numbers[i][2], numbers[i][3], numbers[i][4]
        end
    end
    return sample
end

-- Notices set to Off still show Test Mode's sample, as a popup.
function addon.ReportsTest(on)
    if not ns.ReportsWindow then return end
    if not on then
        ns.ReportsWindow.ClearSample()
        return
    end
    local c = cfg()
    local mode = c and c.notice
    if mode ~= "chat" then mode = "popup" end
    ns.ReportsWindow.Notify(Reports.Sample(), mode, true)
end

function Reports.RollFor(run, p, it)
    return run.rolls and run.rolls[RollKey(p.name, it.id)]
end

function Reports.Runs()
    local s = Store()
    return s.runs, s.open
end

function Reports.Delete(run)
    local s = Store()
    for i = #s.runs, 1, -1 do
        if s.runs[i] == run then table.remove(s.runs, i) end
    end
end

function Reports.Slash(arg)
    local s = Store()
    if arg == "debug" then
        local jid, mapID = JournalInstance()
        local ids = JournalBosses()
        local inInst, iType = IsInInstance()
        local name, _, diffID, _, _, _, _, instanceID, _, lfgID = GetInstanceInfo()
        Out(_format("|cFFAAAAFF[LootPro]|r %s, type %s, instance %s, difficulty %s, lfg %s, map %s, journal %s",
            tostring(name), tostring(inInst and iType), tostring(instanceID), tostring(diffID), tostring(lfgID),
            tostring(mapID), tostring(jid)))
        Out("  Journal bosses: " .. (ids and table.concat(ids, ", ") or "none"))
        local run = s.open
        if run then
            local kills = {}
            for i = 1, #run.bosses do kills[i] = tostring(run.bosses[i].id) end
            Out(_format("  Open run: %s, kills %s, complete %s, left %s, ghost %s", tostring(run.name),
                #kills > 0 and table.concat(kills, ", ") or "none", tostring(run.complete), tostring(run.leftAt),
                tostring(run.ghost)))
        else
            Out("  No open run.")
        end
        return
    end
    if arg == "list" then
        if #s.runs == 0 then
            Out("|cFFAAAAFF[LootPro]|r No instance reports yet.")
        end
        for i = 1, #s.runs do
            local r = s.runs[i]
            Out(_format("  %d. %s (%s), %s, %s", i, r.name or "?", r.diff or "?", _date("%b %d %H:%M", r.start),
                addon:RecapFormatDuration((r.finish or r.start) - r.start)))
        end
        return
    end
    local n = _tonumber(arg)
    if arg == "" or n then
        if n and not s.runs[n] then
            Out("|cFFFF6060[LootPro]|r No report " .. n .. ". Type /lp report list to see them.")
            return
        end
        ns.ReportsWindow.Show(n)
        return
    end
    n = _tonumber(_match(arg, "^print%s*(%d*)$") or "")
    if n then
        if s.runs[n] then PrintRun(s.runs[n]) else Out("|cFFFF6060[LootPro]|r No report " .. n .. ".") end
        return
    end
    if arg ~= "print" then
        Out("|cFFFF6060[LootPro]|r Unknown report command. Try /lp report, /lp report list, /lp report <n> or /lp report print.")
        return
    end
    if s.open then
        PrintRun(s.open, true)
    elseif s.runs[1] then
        PrintRun(s.runs[1])
    else
        Out("|cFFAAAAFF[LootPro]|r No instance reports yet. Loot Pro saves one when you leave a dungeon or raid run.")
    end
end

