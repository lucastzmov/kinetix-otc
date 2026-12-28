-- Teleports: blue button under the Store and window with the hunts and bosses of the server (hunts.lua, bosses.lua), one
-- tab for each. A click on a card opens its page; "Teleport" asks the server to take the player there (canary
-- hunt_teleports.lua, extended opcode).

local OPCODE_TELEPORTS = 233
local BUTTON_ID = 'teleportsButton'
local REQUIRE_LEVEL = false -- off while the server is being tested; the same switch is in hunt_teleports.lua

local CARD_CREATURES = 4   -- creatures drawn on a card, the others are counted
local FIRST_CARDS = 12     -- made at once when the window opens; the others in the next frames
local CARDS_PER_FRAME = 6

local RIBBON_WIDTH, RIBBON_ENDS = 300, 170
local NEGATIVE_COLOR, VALUE_COLOR = '#D33C3C', '#FFFFFF'

local LEVEL_RANGES = { { 8, 49 }, { 50, 99 }, { 100, 199 }, { 200, 299 }, { 300, 499 }, { 500, 799 }, { 800 } }
local VOCATIONS = { 'EK', 'RP', 'MS', 'ED', 'EM' }
local TEAM_NAMES = { [1] = 'Solo', [2] = 'Duo', [5] = 'Team' }
local BOSS_HP_WIDTH = 110
local BOSS_CLASSES = { 'Bane', 'Archfoe', 'Nemesis' }
-- in the order of the damage in bosses.lua
local ELEMENTS = { 'Physical', 'Fire', 'Earth', 'Energy', 'Ice', 'Holy', 'Death' }
local ARRIVALS = {
    lever = 'You arrive in front of the lever. Some bosses only let you start the fight after you have done part of their quest.',
    portal = 'You arrive in front of the portal. Some bosses only let you in after you have done part of their quest.'
}

-- the bosses go after the hunts, in one list of cards
local ENTRIES = {}
for _, hunt in ipairs(TELEPORT_HUNTS) do
    ENTRIES[#ENTRIES + 1] = hunt
end
for _, boss in ipairs(TELEPORT_BOSSES) do
    boss.boss = true
    ENTRIES[#ENTRIES + 1] = boss
end

local window
local button
local current        -- hunt or boss of the open page
local cards = {}     -- in the order of ENTRIES
local buildEvent
local filterEvent

-- 3200000 -> 3.2kk, as players write it
local function shortNumber(value)
    if not value then
        return '-'
    end
    local sign, amount, suffix = value < 0 and '-' or '', math.abs(value), ''
    if amount >= 1000000 then
        amount, suffix = amount / 1000000, 'kk'
    elseif amount >= 1000 then
        amount, suffix = amount / 1000, 'k'
    end
    return sign .. (('%.2f'):format(amount):gsub('%.?0+$', '')) .. suffix
end

local function playerLevel()
    local player = g_game.getLocalPlayer()
    return player and player:getLevel() or 0
end

local function setValue(widget, label, value)
    widget.label:setText(label)
    widget.value:setText(value)
end

local function setProfit(widget, label, profit)
    setValue(widget, label, shortNumber(profit))
    widget.value:setColor((profit or 0) < 0 and NEGATIVE_COLOR or VALUE_COLOR)
end

local function showCreature(widget, name)
    local look = TELEPORT_CREATURES[name].look
    if look then
        widget:setOutfit({ type = look[1], head = look[2], body = look[3], legs = look[4], feet = look[5],
            addons = look[6] })
    else
        widget:setOutfit({ type = 0, auxType = TELEPORT_CREATURES[name].item })
    end
end

-- the ribbon has the first letter in red, as in the official ones
local function setTitle(text)
    local title = window.ribbon.title
    title:setColoredText(('{%s, #F75F5F}{%s, #FFFFFF}'):format(text:sub(1, 1), text:sub(2)))
    window.ribbon:setWidth(math.max(RIBBON_WIDTH, title:getTextSize().width + RIBBON_ENDS))
end

local function setStatus(text)
    window.status:setText(text or '')
end

local function updateGoButton(widget, hunt)
    local allowed = not REQUIRE_LEVEL or playerLevel() >= hunt.level
    widget:setEnabled(allowed)
    widget:setTooltip(allowed and '' or tr('You need level %s to go there.', hunt.level))
end

local function goTo(hunt)
    local protocol = g_game.getProtocolGame()
    if protocol then
        setStatus(tr('Teleporting...'))
        protocol:sendExtendedOpcode(OPCODE_TELEPORTS, 'go:' .. hunt.id)
    end
end

-- ------------------------------------------------------------------------------------------------------ list

local function bossesOpen()
    return window.listPage.kinds:getActiveTab() == 'bosses'
end

local function bossClass(boss)
    for _, name in ipairs(boss.creatures) do
        if TELEPORT_CREATURES[name].class then
            return TELEPORT_CREATURES[name].class
        end
    end
end

local function matches(hunt)
    local filters = window.listPage.filters
    if (hunt.boss == true) ~= bossesOpen() then
        return false
    end
    local range = LEVEL_RANGES[filters.level:getCurrentOption().data]
    if range and (hunt.level < range[1] or hunt.level > (range[2] or math.huge)) then
        return false
    end
    if hunt.boss then
        local class = filters.class:getCurrentOption().data
        if class and bossClass(hunt) ~= class then
            return false
        end
    else
        local vocation = filters.vocation:getCurrentOption().data
        if vocation and not hunt.vocations:find(vocation, 1, true) then
            return false
        end
        local team = filters.team:getCurrentOption().data
        if team and hunt.team ~= team then
            return false
        end
    end
    local text = filters.search:getText():lower():trim()
    if text == '' or hunt.name:lower():find(text, 1, true) or hunt.place:lower():find(text, 1, true) then
        return true
    end
    for _, name in ipairs(hunt.creatures) do
        if name:lower():find(text, 1, true) then
            return true
        end
    end
    return false
end

-- of the creature that gives the most, as the others of the list are its phases or helpers
local function bossXp(boss)
    local xp = 0
    for _, name in ipairs(boss.creatures) do
        xp = math.max(xp, TELEPORT_CREATURES[name].xp)
    end
    return shortNumber(xp > 0 and xp or nil)
end

local function createCard(hunt)
    local card = g_ui.createWidget('TeleportCard', window.listPage.list)
    card.name:setText(hunt.name)
    card.art:setTooltip(hunt.name)
    for index = 1, math.min(CARD_CREATURES, #hunt.creatures) do
        showCreature(g_ui.createWidget('TeleportCreature', card.art.creatures), hunt.creatures[index])
    end
    card.art.creatures:setWidth(56 * math.min(CARD_CREATURES, #hunt.creatures))
    if #hunt.creatures > CARD_CREATURES then
        card.art.more:setText('+' .. #hunt.creatures - CARD_CREATURES)
    end
    if hunt.boss then
        setValue(card.level, tr('Level'), hunt.level > 0 and hunt.level .. '+' or '-')
        setValue(card.xp, 'XP', bossXp(hunt))
        card.profit:setVisible(false)
        card.place:setWidth(card:getWidth() - 8)
    else
        setValue(card.level, tr('Level'), hunt.level .. '+')
        setValue(card.xp, tr('XP/h'), shortNumber(hunt.xp))
        setProfit(card.profit, tr('Loot/h'), hunt.profit)
    end
    card.place.label:setText('')
    card.place.value:setText(hunt.place)
    card.place.value:setTextAlign(AlignCenter)
    card.art.onClick = function() showHunt(hunt) end
    card.info.onClick = function() showHunt(hunt) end
    card.go.onClick = function() goTo(hunt) end
    updateGoButton(card.go, hunt)
    return card
end

local function applyFilters()
    filterEvent = nil
    local found = false
    for index, hunt in ipairs(ENTRIES) do
        local visible = matches(hunt)
        found = found or visible
        if cards[index] then
            cards[index]:setVisible(visible)
        end
    end
    window.listPage.nothing:setText(bossesOpen() and tr('No boss found.') or tr('No hunt found.'))
    window.listPage.nothing:setVisible(not found)
end

local function filtersChanged()
    if window and not filterEvent then
        filterEvent = addEvent(function()
            applyFilters()
            window.listPage:getChildById('listScrollBar'):setValue(0)
        end)
    end
end

local function buildCards(amount)
    for index = #cards + 1, math.min(#cards + amount, #ENTRIES) do
        cards[index] = createCard(ENTRIES[index])
        cards[index]:setVisible(matches(ENTRIES[index]))
    end
    buildEvent = #cards < #ENTRIES and scheduleEvent(function() buildCards(CARDS_PER_FRAME) end, 10) or nil
end

local function updateLevels()
    if not window then
        return
    end
    for index, card in ipairs(cards) do
        updateGoButton(card.go, ENTRIES[index])
    end
    if current then
        updateGoButton(window.goButton, current)
    end
end

-- ----------------------------------------------------------------------------------------------- page of a hunt

local function fillSection(section, entries, create)
    section.list:destroyChildren()
    for _, entry in ipairs(entries or {}) do
        create(section.list, entry)
    end
    section.empty:setVisible(section.list:getChildCount() == 0)
end

local function createItem(parent, id)
    local item = g_ui.createWidget('TeleportItem', parent)
    item:setItemId(id)
    item:setTooltip(TELEPORT_ITEMS[id])
end

local function createImbuement(parent, name)
    local icon = g_ui.createWidget('TeleportImbuement', parent)
    icon:setImageClip({ x = TELEPORT_IMBUEMENT_ICONS[name] * 64, y = 0, width = 64, height = 64 })
    icon:setTooltip(name)
end

local function showPage(hunt)
    current = hunt
    window.listPage:setVisible(hunt == nil)
    window.infoPage:setVisible(hunt ~= nil)
    window.infoPage.hunt:setVisible(hunt ~= nil and not hunt.boss)
    window.infoPage.boss:setVisible(hunt ~= nil and hunt.boss == true)
    window.backButton:setVisible(hunt ~= nil)
    window.goButton:setVisible(hunt ~= nil)
    setTitle(hunt and hunt.name or 'Teleports')
    setStatus()
end

local function fillBoss(page, boss)
    local summary = page.summary
    setValue(summary.level, tr('Minimum level'), boss.level > 0 and boss.level or '-')
    setValue(summary.place, 'Quest', boss.place)
    setValue(summary.xp, 'XP', bossXp(boss))
    setValue(summary.cooldown, tr('Cooldown'), boss.cooldown or '-')
    setValue(summary.players, tr('Players'), boss.players and '1 - ' .. boss.players or '-')
    if boss.players == 1 then
        summary.players.value:setText('1')
    end
    setValue(summary.class, tr('Class'), bossClass(boss) or '-')
    fillSection(page.loot, boss.loot, createItem)
    page.arrival.arrivalText:setText(tr(ARRIVALS[boss.arrival]))
end

local function fillDamage(list, damage)
    for index, element in ipairs(ELEMENTS) do
        local stat = g_ui.createWidget('TeleportStat', list)
        stat:setIcon('/images/game/bestiary/icons/monster-icon-' .. element:lower() .. '-resist')
        stat:setText(damage[index] .. '%')
        stat:setTooltip(tr('%s damage taken', tr(element)))
    end
end

local function fillHunt(page, hunt)
    local summary = page.summary
    setValue(summary.level, tr('Minimum level'), hunt.level)
    setValue(summary.place, tr('Location'), hunt.place)
    setValue(summary.xp, tr('XP/h'), shortNumber(hunt.xp))
    setProfit(summary.profit, tr('Profit/h'), hunt.profit)
    setValue(summary.team, tr('Team'), tr(TEAM_NAMES[hunt.team]))
    setValue(summary.vocations, tr('Vocations'), hunt.vocations)

    fillSection(page.imbuements, hunt.imbuements, createImbuement)
    fillSection(page.trinket, { hunt.trinket }, createItem)
    fillSection(page.supplies, hunt.supplies, createItem)
    fillSection(page.loot, hunt.loot, createItem)
    page.quest.questText:setText(hunt.quest or '-')
end

function showHunt(hunt)
    showPage(hunt)
    local page = window.infoPage

    page.creatures:destroyChildren()
    for _, name in ipairs(hunt.creatures) do
        local data = TELEPORT_CREATURES[name]
        local row = g_ui.createWidget(hunt.boss and 'TeleportBossRow' or 'TeleportCreatureRow', page.creatures)
        showCreature(row.slot.creature, name)
        row.name:setText(name)
        row.hp:setText(tr('%s HP', comma_value(data.hp)))
        row.xp:setText(tr('%s XP', comma_value(data.xp)))
        if hunt.boss then
            row.charm:setVisible(false)
            row.hp:setWidth(BOSS_HP_WIDTH)
            fillDamage(row.damage, data.damage)
        else
            row.charm:setText(tr('%s Charm', data.charm))
        end
    end

    if hunt.boss then
        fillBoss(page.boss, hunt)
    else
        fillHunt(page.hunt, hunt)
    end

    updateGoButton(window.goButton, hunt)
    window.goButton.onClick = function() goTo(hunt) end
end

-- ---------------------------------------------------------------------------------------------------- window

local function kindChanged()
    local filters, bosses = window.listPage.filters, bossesOpen()
    for _, id in ipairs({ 'vocationLabel', 'vocation', 'teamLabel', 'team' }) do
        filters[id]:setVisible(not bosses)
    end
    filters.search:mergeStyle({ placeholder = bosses and tr('Boss or creature') or tr('Hunt or creature') })
    filters.classLabel:setVisible(bosses)
    filters.class:setVisible(bosses)
    filtersChanged()
end

local function setupFilters()
    local filters = window.listPage.filters
    filters.level:addOption(tr('All'))
    for index, range in ipairs(LEVEL_RANGES) do
        filters.level:addOption(range[2] and range[1] .. ' - ' .. range[2] or range[1] .. '+', index)
    end
    filters.vocation:addOption(tr('All'))
    for _, vocation in ipairs(VOCATIONS) do
        filters.vocation:addOption(vocation, vocation)
    end
    filters.team:addOption(tr('All'))
    for _, team in ipairs({ 1, 2, 5 }) do
        filters.team:addOption(tr(TEAM_NAMES[team]), team)
    end
    filters.class:addOption(tr('All'))
    for _, class in ipairs(BOSS_CLASSES) do
        filters.class:addOption(class, class)
    end
    window.listPage.kinds:setActiveTab('hunts')
    window.listPage.kinds.onTabChange = kindChanged
    filters.class.onOptionChange = filtersChanged
    filters.level.onOptionChange = filtersChanged
    filters.vocation.onOptionChange = filtersChanged
    filters.team.onOptionChange = filtersChanged
    filters.search.onTextChange = filtersChanged
end

local function destroyWindow()
    removeEvent(buildEvent)
    removeEvent(filterEvent)
    buildEvent, filterEvent, current = nil, nil, nil
    cards = {}
    if window then
        window:destroy()
        window = nil
    end
end

function show()
    if not g_game.isOnline() then
        return
    end
    if not window then
        window = g_ui.displayUI('teleports')
        setupFilters()
        buildCards(FIRST_CARDS)
    end
    showPage(nil)
    window:show()
    window:raise()
    window:focus()
    button:setOn(true)
end

function hide()
    if window then
        window:hide()
    end
    if button then
        button:setOn(false)
    end
end

function toggle()
    if window and window:isVisible() then
        hide()
    else
        show()
    end
end

-- Esc and "Back": from the page of a hunt to the list, and from the list out of the window
function back()
    if current then
        showPage(nil)
    else
        hide()
    end
end

local function onAnswer(_, _, answer)
    if not window then
        return
    end
    local result, value = answer:match('^(%l+):?(%d*)$')
    if result == 'ok' then
        hide()
    elseif result == 'level' then
        setStatus(tr('You need level %s to go there.', value))
    elseif result == 'fight' then
        setStatus(tr('You cannot teleport while you are in a fight.'))
    elseif result == 'wait' then
        setStatus(tr('Wait a moment before you teleport again.'))
    else
        setStatus(tr('It is not possible to go there now.'))
    end
end

local function onGameEnd()
    destroyWindow()
    button:setOn(false)
end

function init()
    g_ui.importStyle('button')
    button = modules.game_mainpanel.addStoreButton(BUTTON_ID, tr('Open the hunts you can teleport to'),
        '/images/ui/buttons/button-blue-up', toggle)
    button:setStyle('TeleportsButton')
    button:setMarginTop(2)
    g_ui.createWidget('TeleportsButtonIcon', button)
    modules.game_mainpanel.reloadMainPanelSizes()

    ProtocolGame.registerExtendedOpcode(OPCODE_TELEPORTS, onAnswer)
    connect(g_game, { onGameEnd = onGameEnd })
    connect(LocalPlayer, { onLevelChange = updateLevels })
end

function terminate()
    disconnect(LocalPlayer, { onLevelChange = updateLevels })
    disconnect(g_game, { onGameEnd = onGameEnd })
    ProtocolGame.unregisterExtendedOpcode(OPCODE_TELEPORTS)
    destroyWindow()
    if button and not button:isDestroyed() then
        button:destroy()
    end
    button = nil
end
