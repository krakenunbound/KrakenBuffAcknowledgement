-- Kraken Buff Acknowledgement: choosing an in-character line.
--
-- The weighted pick is adapted from Manners by Sacha (MIT, see THIRD-PARTY-NOTICES.md):
-- every pool that fits the moment joins the draw at its weight (Lines.weight), a pool's
-- share is capped at SPREAD lines' worth so a big pool buys variety and not airtime, and
-- a line said in the last RECENT picks sits out while anything else fits.
--
-- Two moments:
--   Whisper  the automatic thank-you. Lines.whisper's pools, which never imply a buff
--            is being given back, plus KBA's own gift feelings (Static.FeelingPools).
--   Cast     the line said when the buff-back button is pressed. Lines.cast's pools,
--            which may: "Back at ye", "{gift} for {buff}".

local _, Addon = ...
Addon.Voice = {}
local Voice = Addon.Voice

local SPREAD = 3
local RECENT = 12

-- KBA's pool keys to the keys Lines uses.
local KEY = {
    wild = "motw", waterwalk = "waterwalking", intellect = "intellect", fortitude = "fortitude",
    spirit = "spirit", might = "might", kings = "kings", wisdom = "wisdom", thorns = "thorns",
    breath = "breath", shadow = "shadow", light = "light", salvation = "salvation",
}
Voice.KEY = KEY

local function Plain(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    return value
end

local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return Plain(a), Plain(b)
end

local function ClassToken(value)
    value = Plain(value)
    if type(value) ~= "string" or #value > 20 or not value:find("^%u+$") then return nil end
    return value
end

-- The speaker: their people ("dwarf", "skyborne", or nil), side and class.
function Voice.Player()
    local _, race = Ask(UnitRace, "player")
    local faction = Ask(UnitFactionGroup, "player")
    if faction ~= "Alliance" and faction ~= "Horde" then faction = "Neutral" end
    local _, class = Ask(UnitClass, "player")
    local family = race and Addon.Lines.family[race]
    if not family and type(race) == "string" then
        local compact = race:gsub("[%s'_%-]", "")
        family = Addon.Lines.family[compact]
        if not family and (compact:lower():find("sky", 1, true) or compact:lower():find("wind", 1, true)) then
            family = "skyborne"
        end
    end
    return family, faction, ClassToken(class)
end

-- First name only: "Prime Arnold" is "Prime" in a sentence, "Anna-Realm" is "Anna".
function Voice.ShortName(name)
    name = Plain(name)
    if type(name) ~= "string" then return nil end
    return name:match("^([^%s%-]+)") or name
end

---------------------------------------------------------------- memory
local lately, latelyCount = {}, {}
local function Remember(text)
    lately[#lately + 1] = text
    latelyCount[text] = (latelyCount[text] or 0) + 1
    while #lately > RECENT do
        local old = table.remove(lately, 1)
        local left = latelyCount[old] - 1
        latelyCount[old] = left > 0 and left or nil
    end
end

-- How often buffs have passed between you and each person this session.
local met, people = {}, 0
function Voice.NoteReceived(name)
    if type(name) ~= "string" then return end
    if met[name] == nil then
        if people >= 500 then wipe(met); people = 0 end
        people = people + 1
    end
    met[name] = (met[name] or 0) + 1
end

local function Familiar(name)
    local n = name and met[name] or 0
    if n >= 4 then return "regular" end
    if n >= 2 then return "again" end
    return nil
end

-- Where you stand, for the place lines; nil when the client won't say.
local function Place()
    local ok, inside, what = pcall(IsInInstance)
    if not ok or Plain(inside) == nil then return nil end
    if inside then
        if what == "party" or what == "raid" then return "instance" end
        if what == "pvp" or what == "arena" then return "battle" end
        return nil
    end
    local okR, resting = pcall(IsResting)
    if not okR or Plain(resting) == nil then return nil end
    return resting and "city" or "wild"
end

local function Hour()
    local hour = Ask(GetGameTime)
    if type(hour) ~= "number" then return nil end
    if hour >= 5 and hour <= 10 then return "morning" end
    if hour >= 22 or hour <= 4 then return "night" end
    return nil
end

local function Home(family)
    local maps = family and Addon.Lines.home[family]
    if not maps or type(C_Map) ~= "table" then return false end
    local id = Ask(C_Map.GetBestMapForUnit, "player")
    return type(id) == "number" and maps[id] == true
end

---------------------------------------------------------------- the draw
local function Swap(text, token, value)
    if not value then return text end
    return (text:gsub(token:gsub("%p", "%%%0"), (value:gsub("%%", "%%%%"))))
end

local function NewDraw(fill, budget, about, buffKey)
    local draw = { lines = {}, texts = {}, weights = {}, tags = {}, total = 0 }
    function draw.add(pool, share, tag)
        if type(pool) == "string" then pool = { pool } end
        if type(pool) ~= "table" or type(share) ~= "number" or share <= 0 then return end
        local first = #draw.lines + 1
        for _, text in ipairs(pool) do
            local usable = type(text) == "string"
                and (fill.name or not text:find("{name}", 1, true))
                and (fill.buff or not text:find("{buff}", 1, true))
                and (fill.gift or not text:find("{gift}", 1, true))
                and (not about or about[text] == nil or about[text] == buffKey)
            if usable then
                local said = Swap(Swap(Swap(text, "{name}", fill.name), "{buff}", fill.buff), "{gift}", fill.gift)
                said = said:gsub("[\r\n|]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
                if said ~= "" and (not budget or #said <= budget) then
                    local i = #draw.lines + 1
                    draw.lines[i], draw.texts[i], draw.tags[i] = said, text, tag
                end
            end
        end
        local fits = #draw.lines - first + 1
        if fits == 0 then return end
        local each = share * math.min(fits, SPREAD) / fits
        for i = first, #draw.lines do
            draw.weights[i] = each
            draw.total = draw.total + each
        end
    end
    function draw.roll()
        if draw.total <= 0 then return nil end
        local fresh = 0
        for i = 1, #draw.lines do
            if not latelyCount[draw.texts[i]] then fresh = fresh + draw.weights[i] end
        end
        local total = draw.total
        if fresh > 0 and fresh < total then
            for i = 1, #draw.lines do
                if latelyCount[draw.texts[i]] then draw.weights[i] = 0 end
            end
            total = fresh
        end
        local roll = math.random() * total
        for i = 1, #draw.lines do
            roll = roll - draw.weights[i]
            if roll < 0 then
                Remember(draw.texts[i])
                return draw.lines[i], draw.tags[i]
            end
        end
        for i = #draw.lines, 1, -1 do
            if draw.weights[i] > 0 then Remember(draw.texts[i]); return draw.lines[i], draw.tags[i] end
        end
    end
    return draw
end

-- The thank-you whisper. ctx: name (their full name), poolKey (KBA's gift key, e.g.
-- "wild"), feelings (KBA's own lines for that gift, or nil). Returns the line and
-- which pool it came from.
function Voice.Whisper(ctx)
    ctx = ctx or {}
    local L, W = Addon.Lines, Addon.Lines.whisper
    local weight = L.weight
    local family, faction, class = Voice.Player()
    local draw = NewDraw({ name = Voice.ShortName(ctx.name) })
    draw.add(W.race[family], weight.race, "race")
    draw.add(W.class[class], weight.class, "class")
    draw.add(W.faction[faction], weight.faction, "faction")
    draw.add(W.general, weight.general, "general")
    draw.add(W.gift[KEY[ctx.poolKey]], weight.gift, "gift")
    draw.add(W.history[Familiar(ctx.name)], weight.history, "history")
    draw.add(ctx.feelings, weight.feeling, "feeling")
    local line, tag = draw.roll()
    -- KBA's own gift lines keep their occasional racial flourish.
    if line and tag == "feeling" and Addon.Persona and Addon.Persona.Decorate then
        line = Addon.Persona.Decorate(line)
    end
    return line, tag
end

-- The line said with the buff-back. ctx: name, class (theirs, may be nil), buffKey and
-- buffName (the spell going out), giftKey and giftName (what they gave you), kin
-- (true when they are known to be of your people). budget: the room left in the macro.
function Voice.Cast(ctx, budget)
    ctx = ctx or {}
    local L, C = Addon.Lines, Addon.Lines.cast
    local weight = L.weight
    local family, faction, class = Voice.Player()
    local gift = ctx.giftName
    -- "Your Fortitude for my Fortitude" is no trade.
    if gift and (gift == ctx.buffName or (ctx.giftKey and KEY[ctx.giftKey] == ctx.buffKey)) then gift = nil end
    local draw = NewDraw({ name = Voice.ShortName(ctx.name), buff = ctx.buffName, gift = gift }, budget, C.about, ctx.buffKey)

    local race = C.race[family]
    local place = Place()
    local home = place == "city" and Home(family)
    if race then
        local outsider = not ctx.kin and not home and race.outsider
        draw.add(race.thanks, weight.race, "race")
        if outsider then draw.add(outsider, weight.race / 3, "race") end
        if ctx.kin then draw.add(race.kin or C.kin, weight.kin, "kin") end
    end
    draw.add(C.faction[faction], weight.faction, "faction")
    draw.add(C.general, weight.general, "general")
    draw.add(C.class[class], weight.class, "class")
    -- Returning a favour, the pools that don't say thank you weigh half.
    local aside = 0.5
    draw.add(ctx.buffKey and C.spell[ctx.buffKey], weight.spell * aside, "spell")
    if gift then
        draw.add(C.trade, weight.trade, "trade")
        draw.add(C.gift[KEY[ctx.giftKey]], weight.gift, "trade")
    end
    draw.add(C.history[Familiar(ctx.name)], weight.history, "history")
    if home and race and race.city then
        draw.add(race.city, weight.home, "home")
    else
        draw.add(C.place[place], weight.place * aside, "place")
    end
    local hour = Hour()
    draw.add(C.time[hour], weight.time * aside, "time")
    draw.add(race and hour and race[hour], weight.hour, "hour")
    local theirs = ClassToken(ctx.class)
    if theirs then
        local them = theirs == class and (C.same[class] or C.target.sameclass) or C.target[theirs]
        local onto = ctx.buffKey and C.onto[ctx.buffKey] and C.onto[ctx.buffKey][theirs]
        draw.add(them, weight.target * aside, "target")
        draw.add(onto, weight.target * aside, "target")
    end
    return draw.roll()
end

-- The whisper sent once your buff has reached them: what you gave, in words that make
-- sense to them. ctx as for Voice.Cast. Mostly KBA's own lines about the buff
-- (Lines.bestow), some of Manners' lines about the spell going out, and a trade line
-- when the two buffs differ; sometimes a farewell in your people's voice after it.
local WHISPER_LIMIT = 255
function Voice.Bestow(ctx)
    ctx = ctx or {}
    local L, C = Addon.Lines, Addon.Lines.cast
    local weight = L.weight
    local family = Voice.Player()
    local gift = ctx.giftName
    if gift and (gift == ctx.buffName or (ctx.giftKey and KEY[ctx.giftKey] == ctx.buffKey)) then gift = nil end
    local draw = NewDraw({ name = Voice.ShortName(ctx.name), buff = ctx.buffName, gift = gift }, WHISPER_LIMIT, C.about, ctx.buffKey)
    draw.add(ctx.buffKey and L.bestow[ctx.buffKey], weight.bestow, "bestow")
    draw.add(ctx.buffKey and C.spell[ctx.buffKey], 4, "spell")
    if gift then draw.add(C.trade, weight.trade, "trade") end
    local line, tag = draw.roll()
    if not line then return nil end
    local closers = family and L.closers[family]
    if closers and #closers > 0 and math.random(1, 100) <= weight.closer then
        local closer = closers[math.random(1, #closers)]
        if #line + 1 + #closer <= WHISPER_LIMIT then line = line .. " " .. closer end
    end
    return line, tag
end

-- How many lines each moment can draw on, for /kba status.
function Voice.Count()
    local function walk(t, seen)
        local n = 0
        for k, v in pairs(t) do
            if type(v) == "string" then
                if type(k) == "number" and not seen[v] then seen[v] = true; n = n + 1 end
            elseif type(v) == "table" then
                n = n + walk(v, seen)
            end
        end
        return n
    end
    local cast = {}
    for k, v in pairs(Addon.Lines.cast) do if k ~= "about" then cast[k] = v end end
    return walk(Addon.Lines.whisper, {}), walk(cast, {})
end
