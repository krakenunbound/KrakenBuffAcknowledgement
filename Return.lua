-- Kraken Buff Acknowledgement: buff them back with one click.
--
-- Blizzard does not let an addon cast on its own: casting is protected and runs only
-- from a hardware event. So when somebody buffs you, this file works out which of your
-- buffs to give back and parks it on a secure button. One click (or the key bound in
-- Options > Keybindings) targets them, casts it, says an in-character line, and hands
-- your own target back.
--
-- The button's shape on WoW Forever is the one Manners by Sacha verified there (MIT, see
-- THIRD-PARTY-NOTICES.md): a SecureActionButtonTemplate registered for "AnyDown" with
-- pressAndHoldAction (registered for down without it, the click arrives and casts
-- nothing), and a macro of /target <First Surname>, /cast <spell>, then
-- /targetlasttarget, since [@name] conditionals don't resolve on that client.
--
-- A secure button's attributes, position and visibility are locked during combat. The
-- macro is armed out of combat and re-armed just before each press (PreClick); in a
-- fight the button keeps whatever it was armed with until the fight ends.

local _, Addon = ...
Addon.Return = {}
local Return = Addon.Return

local MACRO_LIMIT = 255
local MAX_QUEUE = 5
local SETTLE = 1.5

-- What each class can give back on WoW Forever, best first. `mana`: only for classes
-- with mana. `melee`: only for classes known to fight in melee (whoever buffed you is
-- almost always a caster, so it's never offered when their class is unknown).
local BUFFS = {
    MAGE = {
        { key = "intellect", ranks = { 1459, 1460, 1461, 10156, 10157 }, mana = true },
    },
    PRIEST = {
        { key = "fortitude", ranks = { 1243, 1244, 1245, 2791, 10937, 10938 } },
        { key = "spirit", ranks = { 14752, 14818, 14819, 27841 }, mana = true },
        { key = "shadow", ranks = { 976, 10957, 10958 } },
    },
    DRUID = {
        { key = "motw", ranks = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 } },
        { key = "thorns", ranks = { 467, 782, 1075, 8914, 9756, 9910 }, melee = true },
    },
    PALADIN = {
        { key = "kings", ranks = { 20217 } },
        { key = "wisdom", ranks = { 19742, 19850, 19852, 19853, 19854, 25290 }, mana = true },
        { key = "might", ranks = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, melee = true },
        { key = "light", ranks = { 19977, 19978, 19979 } },
    },
}
Return.BUFFS = BUFFS
local NO_MANA = { WARRIOR = true, ROGUE = true }
local MELEE = { WARRIOR = true, ROGUE = true, PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = true }

local queue = {}       -- { name, short, guid, class, giftKey, giftName, at, expires, tries }
local current          -- the entry the button is armed for
local pending          -- { entry, at } after a left press, until the cast is seen
local dirty = false    -- re-arm wanted once the fight ends
local button, art

local function Plain(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    return value
end

local function Say(msg)
    print("|cFF00FF00Kraken Buff Acknowledgement:|r " .. msg)
end

local function Settings() return DB_BuffResponder or {} end

local function InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

---------------------------------------------------------------- spells
local function Known(id)
    for _, fn in ipairs({ IsPlayerSpell, IsSpellKnown, C_SpellBook and C_SpellBook.IsSpellKnown }) do
        if type(fn) == "function" then
            local ok, known = pcall(fn, id)
            if ok and Plain(known) == true then return true end
        end
    end
    return false
end

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and type(Plain(name)) == "string" then return name end
    end
    if type(GetSpellInfo) == "function" then
        local ok, name = pcall(GetSpellInfo, id)
        if ok and type(Plain(name)) == "string" then return name end
    end
end

local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, icon = pcall(C_Spell.GetSpellTexture, id)
        if ok and Plain(icon) then return icon end
    end
    if type(GetSpellTexture) == "function" then
        local ok, icon = pcall(GetSpellTexture, id)
        if ok and Plain(icon) then return icon end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function PlayerClass()
    local ok, _, class = pcall(UnitClass, "player")
    return ok and Plain(class) or nil
end

-- The highest known rank of a buff, or nil when you don't know it at all.
local function KnownRank(buff)
    for i = #buff.ranks, 1, -1 do
        if Known(buff.ranks[i]) then return buff.ranks[i] end
    end
end

-- Whether `unit` (if readable) already wears this buff. nil when it can't be told.
local function Wears(unit, buff)
    if not unit or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    local ids = {}
    for _, id in ipairs(buff.ranks) do ids[id] = true end
    for i = 1, 40 do
        local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok then return nil end
        if not data then return false end
        local id = Plain(data.spellId)
        if id == nil then return nil end
        if ids[id] then return true end
    end
    return false
end

-- The buff to give back to this person, as { key, id, name, icon }, or nil.
function Return.Choose(entry, unit)
    local list = BUFFS[PlayerClass() or ""]
    if not list then return nil end
    local theirs = entry.class
    for _, buff in ipairs(list) do
        local skip = (buff.mana and theirs and NO_MANA[theirs])
            or (buff.melee and not (theirs and MELEE[theirs]))
            or (entry.giftKey and Addon.Voice.KEY[entry.giftKey] == buff.key)
        if not skip then
            local id = KnownRank(buff)
            if id and Wears(unit, buff) ~= true then
                local name = SpellName(id)
                if name then return { key = buff.key, id = id, name = name, icon = SpellIcon(id), ranks = buff.ranks } end
            end
        end
    end
end

---------------------------------------------------------------- names
-- Only names that are safe inside macro text: letters (any script), spaces,
-- apostrophes and hyphens. Anything else is refused rather than escaped.
local function SafeName(name)
    name = Plain(name)
    if type(name) ~= "string" or name == "" or #name > 60 then return nil end
    if name:find("[%c/;\\%[%]|]") then return nil end
    return name
end

local function FindUnit(name)
    return Addon.Control and Addon.Control.FindUnitByName and Addon.Control.FindUnitByName(name)
end

---------------------------------------------------------------- arming
local function TargetIs(name)
    local unitName = Addon.Control and Addon.Control.FullPlayerName and Addon.Control.FullPlayerName("target")
    return unitName ~= nil and Addon.Control.SameName(unitName, name)
end

local function HasTarget()
    local ok, exists = pcall(UnitExists, "target")
    return ok and Plain(exists) == true
end

-- The macro for this entry: target, cast, an optional line, hand the target back.
function Return.BuildMacro(entry, buff, unit)
    local lines = { "/target " .. entry.name, "/cast " .. buff.name }
    local restore
    if not TargetIs(entry.name) then
        restore = HasTarget() and "/targetlasttarget" or "/cleartarget"
    end
    local used = #table.concat(lines, "\n") + (restore and #restore + 1 or 0)
    local say
    -- "/kba return say" only. The default is a whisper sent after the cast lands.
    if Settings().returnSay == "say" and unit then
        local inRange = true
        if C_Spell and C_Spell.IsSpellInRange then
            local ok, r = pcall(C_Spell.IsSpellInRange, buff.name, unit)
            if ok and Plain(r) == false then inRange = false end
        end
        local okDead, dead = pcall(UnitIsDeadOrGhost, unit)
        if inRange and not (okDead and Plain(dead) == true) then
            local prefix = "/s "
            local budget = MACRO_LIMIT - used - 1 - #prefix
            local line = Addon.Voice.Cast({
                name = entry.name, class = entry.class, buffKey = buff.key, buffName = buff.name,
                giftKey = entry.giftKey, giftName = entry.giftName, kin = entry.kin,
            }, budget)
            if line then say = prefix .. line end
        end
    end
    if say then lines[#lines + 1] = say end
    if restore then lines[#lines + 1] = restore end
    return table.concat(lines, "\n"), say
end

local function Silence()
    for _, attr in ipairs({ "type1", "macrotext1", "type", "macrotext" }) do button:SetAttribute(attr, nil) end
end

local Paint

local function Prune()
    local now = GetTime()
    for i = #queue, 1, -1 do
        if queue[i].expires <= now then table.remove(queue, i) end
    end
end

-- Puts the first entry that has something to give on the button. Out of combat only.
local function Arm()
    if not button then return end
    if InCombat() then dirty = true; return end
    dirty = false
    Prune()
    current = nil
    while queue[1] do
        local entry = queue[1]
        local unit = FindUnit(entry.name)
        local buff = Return.Choose(entry, unit)
        if buff then
            entry.buff = buff
            current = entry
            break
        end
        table.remove(queue, 1)
    end
    if not current or not Settings().returnEnabled or Settings().returnUnlocked then
        Silence()
        if Settings().returnUnlocked then button:Show() else button:Hide() end
        Paint()
        return
    end
    local macro, say = Return.BuildMacro(current, current.buff, FindUnit(current.name))
    current.macro, current.said = macro, say
    button:SetAttribute("type1", "macro")
    button:SetAttribute("macrotext1", macro)
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", macro)
    -- Every other button does nothing but skip (PostClick). "*type2" covers a right
    -- press with a modifier, which would otherwise fall through to the bare "type".
    for _, attr in ipairs({ "type2", "*type2", "type3", "*type3" }) do button:SetAttribute(attr, "kbaskip") end
    button:Show()
    Paint()
end
Return.Arm = Arm

---------------------------------------------------------------- offering
-- Called when KBA has worked out who buffed you. info: name, guid, spellId, spellName,
-- poolKey (KBA's gift key).
function Return.Offer(info)
    local db = Settings()
    if not db.returnEnabled or not BUFFS[PlayerClass() or ""] then return end
    local name = SafeName(info.name)
    if not name then return end
    for _, entry in ipairs(queue) do
        if Addon.Control.SameName(entry.name, name) then return end
    end
    local class
    if info.guid and type(GetPlayerInfoByGUID) == "function" then
        local ok, _, token = pcall(GetPlayerInfoByGUID, info.guid)
        if ok then class = Plain(token) end
    end
    local unit = FindUnit(name)
    if not class and unit then
        local ok, _, token = pcall(UnitClass, unit)
        if ok then class = Plain(token) end
    end
    local kin
    if unit then
        local ok, _, race = pcall(UnitRace, unit)
        local _, mine = pcall(UnitRace, "player")
        race = ok and Plain(race) or nil
        kin = race ~= nil and race == Plain(mine) or nil
    end
    local now = GetTime()
    local entry = {
        name = name, short = Addon.Voice.ShortName(name), guid = info.guid, class = class, kin = kin,
        giftKey = info.poolKey, giftName = Plain(info.spellName), at = now,
        expires = now + (tonumber(db.returnWindow) or 120), tries = 0,
    }
    if not Return.Choose(entry, unit) then return end
    if #queue >= MAX_QUEUE then table.remove(queue, 1) end
    queue[#queue + 1] = entry
    Arm()
end

function Return.Skip()
    if InCombat() then Say("Can't change the buff-back button during combat."); return end
    if current then
        for i, entry in ipairs(queue) do if entry == current then table.remove(queue, i); break end end
    end
    Arm()
end

function Return.Clear()
    wipe(queue)
    pending = nil
    if not InCombat() then Arm() else dirty = true end
end

---------------------------------------------------------------- pressing
-- Whether this person can be seen right now, alive, online and in range of the spell:
-- true, false, or nil when there's no unit to ask about.
local function Reachable(unit, buff)
    if not unit then return nil end
    local okC, connected = pcall(UnitIsConnected, unit)
    if okC and Plain(connected) == false then return false end
    local okD, dead = pcall(UnitIsDeadOrGhost, unit)
    if okD and Plain(dead) == true then return false end
    if buff and C_Spell and C_Spell.IsSpellInRange then
        local ok, r = pcall(C_Spell.IsSpellInRange, buff.name, unit)
        if ok and Plain(r) == false then return false end
    end
    return true
end

local function PreClick(self, mouse)
    if not current or mouse ~= "LeftButton" then return end
    current.seen = nil
    if InCombat() then return end
    -- Re-aim at the last moment: the target may have changed, and range decides the line.
    local unit = FindUnit(current.name)
    current.seen = Reachable(unit, current.buff)
    local buff = Return.Choose(current, unit) or current.buff
    current.buff = buff
    local macro, say = Return.BuildMacro(current, buff, unit)
    current.macro, current.said = macro, say
    self:SetAttribute("macrotext1", macro)
    self:SetAttribute("macrotext", macro)
end

local function Requeue(entry, why)
    entry.tries = (entry.tries or 0) + 1
    if entry.tries < 3 and entry.expires > GetTime() then
        table.insert(queue, 1, entry)
        Say(("Couldn't give %s to %s (%s). Click again to retry, right-click to skip.")
            :format(entry.buff and entry.buff.name or "a buff", entry.short or entry.name, why))
    end
    if InCombat() then dirty = true else Arm() end
end

local function PostClick(self, mouse)
    if not current then return end
    if mouse ~= "LeftButton" then
        if InCombat() then return end
        Return.Skip()
        return
    end
    local entry = current
    for i, e in ipairs(queue) do if e == entry then table.remove(queue, i); break end end
    pending = { entry = entry, at = GetTime() }
    local mine = pending
    C_Timer.After(SETTLE, function()
        if pending ~= mine then return end
        pending = nil
        Requeue(entry, "too far away or out of sight")
    end)
    if InCombat() then dirty = true else Arm() end
end

-- The buff reached them: say so, and whisper them what you gave.
local function Landed(entry, how)
    local who = entry.short or entry.name
    Addon.Control.Note(("Gave %s to %s%s."):format(entry.buff.name, who, how == "probably" and "" or " (confirmed)"))
    if Settings().returnSay ~= "whisper" then return end
    local line = Addon.Voice.Bestow({
        name = entry.name, class = entry.class, buffKey = entry.buff.key, buffName = entry.buff.name,
        giftKey = entry.giftKey, giftName = entry.giftName,
    })
    if line then Addon.Control.SendWhenFree(entry.name, entry.guid, line, 1.5 + math.random() * 1.5) end
end
Return.Landed = Landed

-- The game cast it at somebody else: our /target found nobody, so the spell went to
-- whoever was already targeted (or to you). No whisper; offer them again.
local function WrongTarget(entry, other)
    Say(("Your %s went to %s, not %s: the game couldn't target them (gone, or out of sight)."):format(
        entry.buff.name, other, entry.short or entry.name))
    Requeue(entry, "they couldn't be targeted")
end

local function NamesThem(target, entry)
    if Addon.Control.SameName(target, entry.name) then return true end
    -- The event may give the first name alone.
    return not target:find("[%s%-]") and Addon.Voice.ShortName(entry.name) == target
end

-- No name came with the cast: look at them. Their buff says it landed (or didn't);
-- if their buffs can't be read, trust that they were reachable when you pressed.
local function Verify(entry, attempt)
    local unit = FindUnit(entry.name)
    local buff = { ranks = entry.buff.ranks }
    local wears = unit and Wears(unit, buff)
    if wears == true then Landed(entry, "confirmed"); return end
    if wears == false then
        if attempt < 2 then C_Timer.After(1, function() Verify(entry, attempt + 1) end); return end
        Requeue(entry, "it didn't land on them")
        return
    end
    if entry.seen == true then
        Landed(entry, "probably")
    else
        Say(("Cast %s, but couldn't confirm it reached %s, so no whisper was sent."):format(
            entry.buff.name, entry.short or entry.name))
    end
end

function Return.HandleCast(event, unit, a2)
    if unit ~= "player" or not pending then return end
    local entry = pending.entry
    if event == "UNIT_SPELLCAST_FAILED" then
        pending = nil
        Requeue(entry, "the cast failed")
        return
    end
    if event ~= "UNIT_SPELLCAST_SENT" and event ~= "UNIT_SPELLCAST_SUCCEEDED" then return end
    pending = nil
    local target = event == "UNIT_SPELLCAST_SENT" and Plain(a2) or nil
    if type(target) == "string" and target ~= "" then
        if NamesThem(target, entry) then Landed(entry, "confirmed") else WrongTarget(entry, target) end
        return
    end
    C_Timer.After(1, function() Verify(entry, 1) end)
end

---------------------------------------------------------------- the button
Paint = function()
    if not art then return end
    local db = Settings()
    if db.returnUnlocked then
        art.icon:SetTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
        art.title:SetText("Buff-back button")
        art.sub:SetText("Drag to move. /kba button lock")
        return
    end
    if not current then return end
    art.icon:SetTexture(current.buff.icon)
    art.title:SetText(("%s for %s"):format(current.buff.name, current.short or current.name))
    local left = math.max(0, math.floor(current.expires - GetTime()))
    local more = #queue > 1 and (" (+%d)"):format(#queue - 1) or ""
    art.sub:SetText(("Click to return it. Right-click to skip. %ds%s"):format(left, more))
end

function Return.Initialize()
    if button then return end
    local db = Settings()
    button = CreateFrame("Button", "KBAReturnButton", UIParent, "SecureActionButtonTemplate")
    button:SetSize(44, 44)
    button:SetFrameStrata("MEDIUM")
    button:RegisterForClicks("AnyDown")
    button:SetAttribute("pressAndHoldAction", true)
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    local p = db.returnPoint
    if type(p) == "table" and p[1] then
        button:SetPoint(p[1], UIParent, p[3] or p[1], tonumber(p[4]) or 0, tonumber(p[5]) or 0)
    else
        button:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
    end

    art = CreateFrame("Frame", nil, button)
    art:SetAllPoints()
    art.icon = art:CreateTexture(nil, "ARTWORK")
    art.icon:SetAllPoints()
    art.border = art:CreateTexture(nil, "OVERLAY")
    art.border:SetPoint("TOPLEFT", -3, 3)
    art.border:SetPoint("BOTTOMRIGHT", 3, -3)
    art.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    art.border:SetBlendMode("ADD")
    art.border:SetVertexColor(0.3, 1, 0.3, 0.8)
    art.title = art:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    art.title:SetPoint("BOTTOMLEFT", button, "RIGHT", 8, 1)
    art.sub = art:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    art.sub:SetPoint("TOPLEFT", button, "RIGHT", 8, -2)

    button:SetScript("PreClick", PreClick)
    button:SetScript("PostClick", PostClick)
    button:SetScript("OnDragStart", function(self)
        if Settings().returnUnlocked and not InCombat() then self:StartMoving() end
    end)
    button:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if InCombat() then return end
        local point, _, relPoint, x, y = self:GetPoint(1)
        Settings().returnPoint = { point, "UIParent", relPoint, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) }
    end)
    button:SetScript("OnEnter", function(self)
        if not current or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Return the favour")
        GameTooltip:AddLine(("%s gave you %s."):format(current.short or current.name, current.giftName or "a buff"), 1, 1, 1, true)
        if current.said then
            GameTooltip:AddLine("You'll say: " .. current.said:gsub("^/s ", ""), 0.8, 0.8, 0.8, true)
        elseif Settings().returnSay == "whisper" then
            GameTooltip:AddLine("Once it lands, you'll whisper them what you gave.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button:Hide()

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("UNIT_SPELLCAST_SENT")
    events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    events:RegisterEvent("UNIT_SPELLCAST_FAILED")
    events:SetScript("OnEvent", function(_, event, ...)
        if event == "PLAYER_REGEN_ENABLED" then
            if dirty then Arm() end
        else
            Return.HandleCast(event, ...)
        end
    end)
    C_Timer.NewTicker(1, function()
        if not current and not dirty then return end
        if current and current.expires <= GetTime() and not InCombat() then Arm() else Paint() end
    end)
end

function Return.SetUnlocked(value)
    if InCombat() then Say("Can't move the button during combat."); return end
    Settings().returnUnlocked = value and true or nil
    Arm()
end

function Return.ResetPosition()
    if InCombat() then Say("Can't move the button during combat."); return end
    Settings().returnPoint = nil
    button:ClearAllPoints()
    button:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
end

-- /kba button test: offer your buff to your current target, as if they had buffed you.
function Return.Test()
    local name = Addon.Control.FullPlayerName("target")
    if not name or not UnitIsPlayer("target") or UnitIsUnit("target", "player") then
        Say("Target another player first, then /kba button test.")
        return
    end
    if not BUFFS[PlayerClass() or ""] then Say("Your class has no buff to give back."); return end
    local before = #queue
    Return.Offer({ name = name, guid = Plain(UnitGUID("target")) })
    if #queue == before then Say("Nothing to give " .. name .. " (they may already have your buff).") end
end

function Return.Status()
    return #queue, current and current.name, current and current.buff and current.buff.name
end

function Return.LastMacro()
    return current and current.macro
end

-- Bindings.xml's label under Options > Keybindings.
BINDING_HEADER_KBA = "Kraken Buff Acknowledgement"
_G["BINDING_NAME_CLICK KBAReturnButton:LeftButton"] = "Return the buff you were given"
