local _, ns = ...
local addon = ns.addon
local Settings = ns.Settings
local ui = Settings.ui

local TIP = {
    enabled = "Replaces Blizzard's group roll windows with Loot Pro's: one bar per roll in a stack you can place anywhere, with the roll buttons, a countdown, and the details and highlights below. Unticking it gives the rolls back to Blizzard's windows at once.",
    grow = "Which way the stack grows from its anchor as more rolls come in. Unlock Windows to drag the anchor.",
    scale = "Scales the whole stack of roll windows.",
    width = "The width of each roll window.",
    spacing = "The gap between roll windows. Below 0 they overlap.",
    offset = "Moves each roll window sideways from the one before it, so a stack steps left or right.",
    buttonSize = "The size of the Need, Greed, Transmog and Pass buttons. Each roll window grows with them.",
    fontSize = "The size of the item's name, the countdown and the roll counts. The font and its outline follow the Loot Feed's, set on the Layout page. Each roll window grows to fit larger text.",
    texture = "The texture of the countdown bar, from your installed media.",
    background = "The color behind each roll window. Lower the opacity to see through it.",
    hideTransmog = "Removes the Transmog button to save space. Greed rolls Transmog instead on items that offer it, so you roll the same as before.",
    timeLeft = "Shows the seconds left to roll over the item's icon.",
    itemLevel = "Shows the item level in the corner of the item's icon.",
    prefix = "Puts a mark before the item's name: one when you can equip it, and another when it is an upgrade for you. Upgrades come from Loot Pro's upgrade check, and from Pawn when it is installed.",
    prefixEquip = "The mark before items you can equip. Enter or a click away keeps it, Escape undoes.",
    prefixUpgrade = "The mark before items that are an upgrade for you. Enter or a click away keeps it, Escape undoes.",
    hlUpgrade = "Gives the roll window a green border when the item is an upgrade for you, so you can tell at a glance whether to roll.",
    hlUpgradeClassic = "Gives the roll window a green border when the item is an upgrade for you, so you can tell at a glance whether to roll. On this game version upgrades come from Pawn, so it needs Pawn installed.",
    hlNewLook = "Gives the roll window a blue border when you have not collected the item's appearance yet.",
    urgent = "Turns the countdown bar and the border red as the roll runs out of time.",
    roleIcons = "Puts a tank, healer or damage icon before player names in the roll lists and the winner.",
    winIcon = "Puts the icon of the roll that won before the winner's name: Need, Greed, Transmog or Disenchant.",
    listWaiting = "Adds the players who have not chosen yet to the bottom of the roll window's tooltip.",
    afterRoll = "What a roll window does once you have rolled. A kept window trades its buttons for the roll's progress, then names the winner. Close it leaves the result to the chat.",
    minQuality = "Only items of this quality or better stay up after you roll. The rest close as soon as you choose.",
    showCounts = "Shows on each button how many players picked it. Point at a button to see who and what they rolled.",
    wonStay = "How long a roll you won stays up once the winner is known.",
    lostStay = "How long a roll you did not win stays up once the winner is known.",
    hlWatch = "Gives the roll window a gold border when the item is on your Watch list.",
    feedLine = "Adds a line to the loot feed when a roll's winner is named, such as \"Thalindra won [item] (Need 88)\". Only rolls whose window is still up when the winner is named get a line.",
    autoRoll = "Rolls for you on the items in the list below as soon as their roll starts, with the roll each one has. A Pass rule rolls without showing the window. Nothing is rolled under master loot.",
    autoNeed = "Lets a rule roll Need for you. While it is off, Need rules are skipped and you roll those yourself.",
    addRoll = "The roll an item you add below gets. Shift-click a button on a roll window to add that item with that roll, and again to remove it.",
    rules = "The items Loot Pro rolls on for you while Roll Automatically is on. Adding an item that is already here changes its roll.",
    ruleAdd = "Type an item ID or shift-click an item into the box and press Enter. It gets the roll chosen in Add As.",
}

local AFTER = {
    { value = "CLOSE", label = "Close it" },
    { value = "UNLESS_PASS", label = "Keep it unless I passed" },
    { value = "WINNER", label = "Keep it until the winner" },
}

local QUALITY = {
    { value = 2, label = "Uncommon+" },
    { value = 3, label = "Rare+" },
    { value = 4, label = "Epic+" },
}

local GROW = {
    { value = "UP", label = "Up" },
    { value = "DOWN", label = "Down" },
}

local OTHER = {
    XLoot = "XLoot's Group Loot module is drawing your roll windows, so Loot Pro's stay off. Disable that module in XLoot to use these.",
    ElvUI = "ElvUI's Loot Roll is drawing your roll windows, so Loot Pro's stay off. Turn off Loot Roll in ElvUI to use these.",
}

local WARN_HEIGHT = 32

local function gl() return LootProConfig.groupLoot end

local function apply()
    if ns.GroupLoot then ns.GroupLoot.Apply() end
end

local function seconds(v)
    return ("%ds"):format(math.floor(v + 0.5))
end

local function percent(v)
    return ("%d%%"):format(math.floor(v + 0.5))
end

local textureCache
-- LibSharedMedia refills the same list in place when a texture registers, so its length is compared too
local function textures()
    local LSM = LibStub("LibSharedMedia-3.0", true)
    local list = LSM and LSM:List("statusbar")
    if not textureCache or textureCache.list ~= list or textureCache.count ~= #(list or {}) then
        local opts = {}
        for i, name in ipairs(list or {}) do opts[i] = { value = name, label = name } end
        if #opts == 0 then opts[1] = { value = "Blizzard", label = "Blizzard" } end
        textureCache = { list = list, count = #(list or {}), opts = opts }
    end
    return textureCache.opts
end

local function setting(key)
    return function() return gl()[key] end, function(v)
        gl()[key] = v
        apply()
    end
end

local function slider(self, content, label, lo, hi, step, key, tip, format)
    local get, set = setting(key)
    return self:CreateSlider(content, label, lo, hi, step, get, set, tip, format).EnableTyping()
end

local function build(self, content)
    local stack = Settings.CardStack()
    local deps = {}
    local windows, warn
    local function usable() return gl().enabled and not ns.GroupLoot.OtherRollAddon() end
    local function dim(control, on)
        deps[#deps + 1] = { control = control, on = on or usable }
        return control
    end
    deps.sync = function()
        local other = ns.GroupLoot.OtherRollAddon()
        warn.text:SetText(other and OTHER[other] or "")
        warn:SetShown(other and true or false)
        for _, d in ipairs(deps) do self:SetDependent(d.control, d.on() and true or false) end
        windows:Layout()
        self:MeasureContent(content)
    end
    content._sync = deps.sync

    windows = stack(self:CreateGroup(content, "Roll Windows"))
    windows:Add(self:CreateCheckbox(content, "Use Loot Pro Roll Windows",
        function() return gl().enabled end,
        function(v)
            gl().enabled = v
            apply()
            if addon.isTesting and addon.GroupLootTest then addon.GroupLootTest(true) end
            deps.sync()
        end, TIP.enabled))
    warn = CreateFrame("Frame", nil, content)
    warn._euiFill = true
    warn:SetHeight(WARN_HEIGHT)
    warn.text = self:CreateText(warn, "", "hint")
    warn.text:SetTextColor(ui:Color("danger"))
    warn.text:SetPoint("LEFT")
    windows:Add(warn, { height = WARN_HEIGHT, dependent = true })

    local get, set = setting("grow")
    windows:Add(dim(self:CreateDropdown(content, "Grow", GROW, get, set, TIP.grow)))
    -- In percent, so a typed 110 means 110%. The saved scale stays a fraction.
    windows:Add(dim(self:CreateSlider(content, "Scale", 50, 200, 5,
        function() return math.floor((gl().scale or 1) * 100 + 0.5) end,
        function(v) ns.GroupLoot.SetScale(v / 100) end, TIP.scale, percent).EnableTyping()))
    windows:Add(dim(slider(self, content, "Width", 150, 700, 5, "width", TIP.width)))
    windows:Add(dim(slider(self, content, "Spacing", -25, 25, 1, "spacing", TIP.spacing)))
    windows:Add(dim(slider(self, content, "Offset", -25, 25, 1, "offset", TIP.offset)))
    windows:Add(dim(slider(self, content, "Button Size", 16, 48, 1, "buttonSize", TIP.buttonSize)))
    windows:Add(dim(slider(self, content, "Text Size", 8, 24, 1, "fontSize", TIP.fontSize)))
    get, set = setting("barTexture")
    windows:Add(dim(self:CreateDropdown(content, "Bar Texture", textures, get, set, TIP.texture)))
    windows:Add(dim(self:CreateColorPicker(content, "Background Color",
        function() return gl().background end,
        function(v)
            if type(v) ~= "table" then return end
            local c = gl().background
            c.r, c.g, c.b, c.a = v.r, v.g, v.b, v.a or c.a
            apply()
        end, TIP.background, true)))
    if addon.IS_RETAIL then
        get, set = setting("hideTransmog")
        windows:Add(dim(self:CreateCheckbox(content, "Hide Transmog Button", get, set, TIP.hideTransmog)))
    end

    local each = stack(self:CreateGroup(content, "On Each Roll"))
    get, set = setting("timeLeft")
    each:Add(dim(self:CreateCheckbox(content, "Show Time Remaining", get, set, TIP.timeLeft)))
    get, set = setting("itemLevel")
    each:Add(dim(self:CreateCheckbox(content, "Show Item Level", get, set, TIP.itemLevel)))
    get, set = setting("prefix")
    each:Add(dim(self:CreateCheckbox(content, "Equippable and Upgrade Prefix", get, function(v)
        set(v)
        deps.sync()
    end, TIP.prefix)))
    local prefixOn = function() return usable() and gl().prefix end
    each:Add(dim(self:CreateTextField(content, "Equippable Prefix",
        function() return gl().prefixEquip end,
        function(v) gl().prefixEquip = v end, TIP.prefixEquip, { maxLetters = 8 }), prefixOn), { dependent = true })
    each:Add(dim(self:CreateTextField(content, "Upgrade Prefix",
        function() return gl().prefixUpgrade end,
        function(v) gl().prefixUpgrade = v end, TIP.prefixUpgrade, { maxLetters = 8 }), prefixOn), { dependent = true })
    local keeps = function() return usable() and gl().afterRoll ~= "CLOSE" end
    get, set = setting("roleIcons")
    each:Add(dim(self:CreateCheckbox(content, "Role Icons", get, set, TIP.roleIcons)))
    get, set = setting("winIcon")
    each:Add(dim(self:CreateCheckbox(content, "Winning Roll Icon", get, set, TIP.winIcon), keeps))
    get, set = setting("listWaiting")
    each:Add(dim(self:CreateCheckbox(content, "List Waiting Players", get, set, TIP.listWaiting)))

    local marks = stack(self:CreateGroup(content, "Highlights"))
    get, set = setting("hlUpgrade")
    marks:Add(dim(self:CreateCheckbox(content, "Upgrades (green)", get, set,
        addon.IS_RETAIL and TIP.hlUpgrade or TIP.hlUpgradeClassic)))
    if addon.IS_RETAIL then
        get, set = setting("hlNewLook")
        marks:Add(dim(self:CreateCheckbox(content, "New Appearances (blue)", get, set, TIP.hlNewLook)))
    end
    get, set = setting("hlWatch")
    marks:Add(dim(self:CreateCheckbox(content, "Watched Items (gold)", get, set, TIP.hlWatch)))
    get, set = setting("urgent")
    marks:Add(dim(self:CreateCheckbox(content, "Urgent Timer Color", get, set, TIP.urgent)))

    local after = stack(self:CreateGroup(content, "After You Roll"))
    get, set = setting("afterRoll")
    after:Add(dim(self:CreateDropdown(content, "After You Roll", AFTER, get, function(v)
        set(v)
        deps.sync()
    end, TIP.afterRoll)))
    get, set = setting("minQuality")
    after:Add(dim(self:CreateDropdown(content, "Minimum Quality", QUALITY, get, set, TIP.minQuality), keeps), { dependent = true })
    get, set = setting("showCounts")
    after:Add(dim(self:CreateCheckbox(content, "Show Roll Counts", get, set, TIP.showCounts)))
    after:Add(dim(slider(self, content, "Won Rolls Stay", 5, 30, 1, "wonStay", TIP.wonStay, seconds), keeps))
    after:Add(dim(slider(self, content, "Lost Rolls Stay", 5, 30, 1, "lostStay", TIP.lostStay, seconds), keeps))
    get, set = setting("feedLine")
    after:Add(dim(self:CreateCheckbox(content, "Post Results to the Loot Feed", get, set, TIP.feedLine), keeps))

    local auto = stack(self:CreateGroup(content, "Auto Roll"))
    get, set = setting("autoRoll")
    auto:Add(dim(self:CreateCheckbox(content, "Roll Automatically", get, function(v)
        set(v)
        deps.sync()
    end, TIP.autoRoll)))
    get, set = setting("autoNeed")
    auto:Add(dim(self:CreateCheckbox(content, "Allow Auto-Need", get, set, TIP.autoNeed),
        function() return usable() and gl().autoRoll end), { dependent = true })
    get, set = setting("addRoll")
    auto:Add(self:CreateDropdown(content, "Add As", ns.GroupLoot.RULE_CHOICES, get, set, TIP.addRoll))
    Settings.ListCard(self, content, stack, {
        label = "Auto Roll Rules", tip = TIP.rules, addLabel = "Add Item", addTip = TIP.ruleAdd,
        cap = ns.GroupLoot.RULE_CAP, empty = "No rules yet. Add an item above, or shift-click a roll button.", watch = true,
        items = function() return ns.GroupLoot.Rules() end,
        add = function(text) return ns.GroupLoot.RuleAdd(text) end,
        remove = function(i) return ns.GroupLoot.RuleRemove(i) end,
        tag = function(e) return ns.GroupLoot.ROLL_NAMES[e.roll] end,
        messages = { item = "Rules need an item link or ID" },
    })

    deps.sync()
end

ui:RegisterTab({
    id      = "grouploot",
    title   = "Group Loot",
    order   = 35,
    icon    = Settings.Icon("icon-grouploot"),
    footer  = Settings.FeedFooter,
    build   = build,
    refresh = function(_, content)
        if content._sync then content._sync() end
    end,
})
