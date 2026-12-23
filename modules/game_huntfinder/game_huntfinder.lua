-- Hunt Finder: janela com as hunts e os bosses do servidor.
--
-- O client não guarda lista nenhuma: ao abrir, pede ao servidor (extended opcode 240) e desenha um cartão por entrada.
-- As hunts e os bosses ficam em data/hunt_finder/ do Canary (scripts/creaturescripts/player/hunt_finder.lua).
--
-- Mensagens (campos separados por TAB):
--   cliente -> servidor: "list"  |  "go\t<id>"
--   servidor -> cliente: "reset", "hunt\t...", "boss\t...", "done", "go\tok\t<nome>", "go\terr\t<mensagem>"

local OPCODE = 240
local SEP = '\t'
local LEVEL_STEP = 50
local STATUS_SECONDS = 5

-- O motor desenha cada byte do texto como um caractere (Latin-1) e não entende UTF-8: sem esta conversão, "í" sai
-- como dois símbolos. Todo texto com acento (do servidor ou escrito aqui) passa por T() antes de ir para a tela.
local function T(text)
    text = tostring(text or '')
    return (text:gsub('[\194\195][\128-\191]', function(pair)
        local first, second = pair:byte(1, 2)
        return string.char((first % 32) * 64 + (second % 64))
    end))
end

local huntFinderButton = nil
local statusEvent = nil
local loading = false

local state = {
    tab = 'hunt', -- 'hunt' | 'boss'
    level = 1,
    vocation = 'knight',
    group = 0, -- 0 qualquer, 1 solo, 2 dupla, 4 grupo de 4
    sort = 'level',
    query = '',
    hunts = {},
    bosses = {}
}

local radios = {} -- grupos de UIRadioGroup, pelo nome do filtro

-- vocação do jogo (id do servidor) -> filtro da janela
local VOCATION_FILTER = {
    [1] = 'sorcerer', [5] = 'sorcerer',
    [2] = 'druid', [6] = 'druid',
    [3] = 'paladin', [7] = 'paladin',
    [4] = 'knight', [8] = 'knight',
    [9] = 'monk', [10] = 'monk'
}

local VOCATIONS = {
    { 'knight', 'Knight' }, { 'paladin', 'Paladin' }, { 'sorcerer', 'Sorcerer' }, { 'druid', 'Druid' }, { 'monk', 'Monk' }
}
local GROUPS = { { 0, 'Qualquer' }, { 1, 'Solo' }, { 2, 'Dupla' }, { 4, 'Grupo de 4' } }
local SORTS = { { 'level', T('Nível') }, { 'xp', T('Experiência') }, { 'loot', 'Loot' }, { 'name', 'Nome' } }

huntFinderController = Controller:new()
huntFinderController:setUI('game_huntfinder')

local function child(id)
    return huntFinderController.ui:recursiveGetChildById(id)
end

-- ----------------------------------------------------------------------------------------------- formatação

local function formatAmount(n)
    n = tonumber(n) or 0
    if n >= 1000000 then
        local value = n / 1000000
        local text = value == math.floor(value) and string.format('%d', value) or string.format('%.1f', value)
        return text .. 'kk'
    elseif n >= 1000 then
        return math.floor(n / 1000 + 0.5) .. 'k'
    end
    return tostring(n)
end

local function formatRemaining(seconds)
    seconds = tonumber(seconds) or 0
    local hours = math.floor(seconds / 3600)
    local minutes = math.ceil((seconds % 3600) / 60)
    if hours > 0 then
        return string.format('%dh %02dmin', hours, minutes)
    end
    return string.format('%dmin', math.max(1, minutes))
end

local function setStatus(text, isError)
    local ui = huntFinderController.ui
    if not ui then
        return
    end
    ui.statusLabel:setText(T(text))
    ui.statusLabel:setColor(isError and '#E06060' or '#60F860')
    if statusEvent then
        removeEvent(statusEvent)
        statusEvent = nil
    end
    if text and text ~= '' then
        statusEvent = scheduleEvent(function()
            if huntFinderController.ui then
                huntFinderController.ui.statusLabel:setText('')
            end
        end, STATUS_SECONDS * 1000)
    end
end

-- ----------------------------------------------------------------------------------------------- cartões

local function outfitOf(token)
    local extra = token:match('^ex(%d+)$')
    if extra then
        return { type = 0, auxType = tonumber(extra) }
    end
    return { type = tonumber(token) }
end

local function fillArt(card, looks)
    local art = card:getChildById('art')
    local tokens = {}
    for token in (looks or ''):gmatch('[^,]+') do
        tokens[#tokens + 1] = token
    end
    local count = #tokens
    if count == 0 then
        return
    end
    local size = count == 1 and 64 or (count == 2 and 56 or 44)
    local step = count > 1 and (size - 4) or 0
    local totalWidth = size + step * (count - 1)
    local left = math.floor((art:getWidth() - totalWidth) / 2)
    for index, token in ipairs(tokens) do
        local creature = g_ui.createWidget('HuntCreature', art)
        creature:setSize({ width = size, height = size })
        creature:addAnchor(AnchorTop, 'parent', AnchorTop)
        creature:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        creature:setMarginTop(math.floor((art:getHeight() - size) / 2) + 4)
        creature:setMarginLeft(left + step * (index - 1))
        creature:setOutfit(outfitOf(token))
    end
end

local function goTo(id)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, 'go' .. SEP .. id)
    end
end

local function createCard(parent, entry, kind)
    local card = g_ui.createWidget('HuntCard', parent)
    card:setText(entry.name)
    fillArt(card, entry.looks)

    local rows
    if kind == 'hunt' then
        rows = {
            { T('Nível'), entry.level .. '+' }, { 'XP/Hora', formatAmount(entry.xp) },
            { 'Loot/Hora', formatAmount(entry.loot) }, { 'Local', entry.where }
        }
    else
        rows = {
            { T('Nível'), entry.level .. '+' },
            { 'Jogadores', entry.players == 1 and 'solo' or (T('até ') .. entry.players) },
            { 'Cooldown', entry.cooldown .. 'h' }, { 'Local', entry.where }
        }
    end
    for index, row in ipairs(rows) do
        card:getChildById('key' .. index):setText(row[1])
        card:getChildById('value' .. index):setText(row[2])
    end

    local info = card:getChildById('info')
    if entry.note and entry.note ~= '' then
        info:setVisible(true)
        info:setTooltip(entry.note)
    end

    local go, extra = card:getChildById('go'), card:getChildById('extra')
    local locked = kind == 'boss' and entry.remaining > 0
    go:setEnabled(not locked)
    go.onClick = function()
        goTo(entry.id)
    end
    if kind == 'hunt' then
        extra:setText('Rastrear rota')
        extra:setTooltip('Em breve.')
    else
        extra:setText(locked and formatRemaining(entry.remaining) or T('Disponível'))
    end
    return card
end

-- ----------------------------------------------------------------------------------------------- filtros

local function sortList(list)
    local key = state.sort
    table.sort(list, function(a, b)
        if key == 'name' then
            return a.name:lower() < b.name:lower()
        elseif key == 'xp' or key == 'loot' then
            local x, y = a[key] or 0, b[key] or 0
            if x ~= y then
                return x > y
            end
        end
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.name:lower() < b.name:lower()
    end)
end

local function visibleEntries()
    local query = state.query:lower()
    local source = state.tab == 'hunt' and state.hunts or state.bosses
    local list = {}
    for _, entry in ipairs(source) do
        local ok = entry.level <= state.level
        if ok and state.tab == 'hunt' then
            ok = entry.vocations[state.vocation] == true and (state.group == 0 or entry.group == state.group)
        end
        if ok and query ~= '' then
            ok = entry.name:lower():find(query, 1, true) ~= nil or (entry.search or ''):find(query, 1, true) ~= nil
        end
        if ok then
            list[#list + 1] = entry
        end
    end
    sortList(list)
    return list
end

local function render()
    local ui = huntFinderController.ui
    if not ui then
        return
    end
    ui.tabHunt:setOn(state.tab == 'hunt')
    ui.tabBoss:setOn(state.tab == 'boss')
    child('levelValue'):setText(tostring(state.level))
    child('vocFrame'):setVisible(state.tab == 'hunt')
    child('groupFrame'):setVisible(state.tab == 'hunt')

    ui.cards:destroyChildren()
    local list = visibleEntries()
    for _, entry in ipairs(list) do
        createCard(ui.cards, entry, state.tab)
    end
    ui.emptyLabel:setText(loading and 'Carregando...' or 'Nada encontrado com esses filtros.')
    ui.emptyLabel:setVisible(#list == 0)
end

local function buildRadios(frame, name, items, current)
    local options = frame:getChildById('options')
    options:destroyChildren()
    local group = UIRadioGroup.create()
    radios[name] = group
    for _, item in ipairs(items) do
        local button = g_ui.createWidget('TibiaTextRadioButton', options)
        button:setText(item[2])
        button.value = item[1]
        group:addWidget(button)
        if item[1] == current then
            group:selectWidget(button)
        end
    end
    group.onSelectionChange = function(_, selected)
        if selected then
            state[name] = selected.value
            render()
        end
    end
end

-- ----------------------------------------------------------------------------------------------- servidor

local function splitFields(text)
    local fields = {}
    for field in (text .. SEP):gmatch('(.-)' .. SEP) do
        fields[#fields + 1] = field
    end
    return fields
end

local function onOpcode(protocol, opcode, buffer)
    local fields = splitFields(buffer)
    local kind = fields[1]
    if kind == 'reset' then
        state.hunts, state.bosses = {}, {}
    elseif kind == 'hunt' then
        local vocations = {}
        for vocation in (fields[9] or ''):gmatch('[^,]+') do
            vocations[vocation] = true
        end
        table.insert(state.hunts, {
            id = fields[2], name = T(fields[3]), level = tonumber(fields[4]) or 1, xp = tonumber(fields[5]) or 0,
            loot = tonumber(fields[6]) or 0, where = T(fields[7]), group = tonumber(fields[8]) or 1,
            vocations = vocations, looks = fields[10], note = T(fields[11])
        })
    elseif kind == 'boss' then
        table.insert(state.bosses, {
            id = fields[2], name = T(fields[3]), level = tonumber(fields[4]) or 1, players = tonumber(fields[5]) or 1,
            cooldown = tonumber(fields[6]) or 0, where = T(fields[7]), looks = fields[8],
            remaining = tonumber(fields[9]) or 0
        })
    elseif kind == 'done' then
        loading = false
        render()
    elseif kind == 'go' then
        if fields[2] == 'ok' then
            hide()
            return
        end
        setStatus(fields[3] or 'Não foi possível viajar.', true)
    end
end

local function requestList()
    local protocol = g_game.getProtocolGame()
    loading = protocol ~= nil
    render()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE, 'list')
    end
end

-- ----------------------------------------------------------------------------------------------- janela

function hide()
    local ui = huntFinderController.ui
    if not ui then
        return
    end
    ui:hide()
    if huntFinderButton then
        huntFinderButton:setOn(false)
    end
end

function show()
    local ui = huntFinderController.ui
    if not ui or not g_game.isOnline() then
        return
    end
    local player = g_game.getLocalPlayer()
    if player then
        state.level = math.max(1, player:getLevel())
        state.vocation = VOCATION_FILTER[player:getVocation()] or state.vocation
        buildRadios(child('vocFrame'), 'vocation', VOCATIONS, state.vocation)
    end
    setStatus('')
    ui:show()
    ui:raise()
    ui:focus()
    if huntFinderButton then
        huntFinderButton:setOn(true)
    end
    requestList()
end

function toggle()
    local ui = huntFinderController.ui
    if ui and ui:isVisible() then
        hide()
    else
        show()
    end
end

-- botão de destaque: coluna dos botões especiais, com a moldura dourada de "novidade" sempre acesa
local function createButton()
    if huntFinderButton then
        huntFinderButton:destroy()
    end
    huntFinderButton = modules.game_mainpanel.addSpecialToggleButton('huntfinder', 'Hunt Finder',
        '/images/options/button_taskboard', toggle, false)
    huntFinderButton:setOn(false)
    local highlight = huntFinderButton:getChildById('highlight')
    if highlight then
        highlight:setVisible(true)
    end
end

function huntFinderController:onInit()
    local ui = self.ui
    ui:hide()

    child('levelFrame'):setText(T('Seu nível'))
    child('vocFrame'):setText(T('Vocação'))
    child('groupFrame'):setText('Tamanho do grupo')
    child('sortFrame'):setText('Ordenar por')

    buildRadios(child('vocFrame'), 'vocation', VOCATIONS, state.vocation)
    buildRadios(child('groupFrame'), 'group', GROUPS, state.group)
    buildRadios(child('sortFrame'), 'sort', SORTS, state.sort)

    ui.tabHunt.onClick = function()
        state.tab = 'hunt'
        render()
    end
    ui.tabBoss.onClick = function()
        state.tab = 'boss'
        render()
    end
    -- de 50 em 50, sempre em múltiplos de 50 (273 vai para 250 ou 300)
    child('levelDown').onClick = function()
        state.level = math.max(1, (math.ceil(state.level / LEVEL_STEP) - 1) * LEVEL_STEP)
        render()
    end
    child('levelUp').onClick = function()
        state.level = math.min(3000, (math.floor(state.level / LEVEL_STEP) + 1) * LEVEL_STEP)
        render()
    end
    child('search').onTextChange = function(_, text)
        state.query = text or ''
        render()
    end

    self:registerExtendedOpcode(OPCODE, onOpcode)
end

function huntFinderController:onGameStart()
    createButton()
end

function huntFinderController:onGameEnd()
    hide()
    if huntFinderButton then
        huntFinderButton:destroy()
        huntFinderButton = nil
    end
end

function huntFinderController:onTerminate()
    if statusEvent then
        removeEvent(statusEvent)
        statusEvent = nil
    end
    if huntFinderButton then
        huntFinderButton:destroy()
        huntFinderButton = nil
    end
    for _, group in pairs(radios) do
        group:destroy()
    end
    radios = {}
end
