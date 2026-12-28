-- Ravyria: Teleports button and window (modules/game_teleports)
local passed, failed = 0, 0
local function eq(got, expected, what)
    if got ~= expected then
        error((what or 'value') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(got), 2)
    end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        g_logger.info('LUATEST PASS ' .. name)
    else
        failed = failed + 1
        g_logger.info('LUATEST FAIL ' .. name .. ' ' .. tostring(err))
    end
end
local steps = {}
local function step(fn, delay) steps[#steps + 1] = { fn = fn, delay = delay or 200 } end

local RECORD = 'zz_ravyria_teleports.txt'
local sent = {}
local realProtocol = g_game.getProtocolGame

local function teleports() return modules.game_teleports end
local function window() return rootWidget:recursiveGetChildById('teleportsWindow') end
local function visibleCards()
    local amount = 0
    for _, card in ipairs(window().listPage.list:getChildren()) do
        if card:isExplicitlyVisible() then amount = amount + 1 end
    end
    return amount
end
local function answer(text) ProtocolGame.onExtendedOpcode(nil, 233, text) end

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    modules.game_interface.show()
end, 1000)

step(function()
    local file = assert(io.open(g_resources.getWorkDir() .. 'records/' .. RECORD, 'w'))
    file:write('< 100 000F\n< 200000 1D\n')
    file:close()
    g_game.playRecord(RECORD)
end, 1500)

step(function()
    test('data: creatures, items and imbuements of every hunt exist', function()
        local env = teleports()
        local ids = {}
        for _, hunt in ipairs(env.TELEPORT_HUNTS) do
            assert(not ids[hunt.id], 'repeated id ' .. hunt.id)
            ids[hunt.id] = true
            assert(#hunt.creatures > 0, hunt.name)
            for _, name in ipairs(hunt.creatures) do assert(env.TELEPORT_CREATURES[name], name) end
            for _, name in ipairs(hunt.imbuements or {}) do assert(env.TELEPORT_IMBUEMENT_ICONS[name], name) end
            for _, id in ipairs(hunt.supplies or {}) do assert(env.TELEPORT_ITEMS[id], id) end
            for _, id in ipairs(hunt.loot or {}) do assert(env.TELEPORT_ITEMS[id], id) end
        end
        for _, boss in ipairs(env.TELEPORT_BOSSES) do
            assert(not ids[boss.id], 'repeated id ' .. boss.id)
            ids[boss.id] = true
            assert(#boss.creatures > 0, boss.name)
            for _, name in ipairs(boss.creatures) do eq(#env.TELEPORT_CREATURES[name].damage, 7, name) end
            for _, id in ipairs(boss.loot or {}) do assert(env.TELEPORT_ITEMS[id], id) end
        end
    end)
    g_game.getProtocolGame = function()
        return { sendExtendedOpcode = function(_, opcode, buffer) sent[#sent + 1] = opcode .. ' ' .. buffer end }
    end
    g_game.getLocalPlayer():setLevel(100, 0)
    test('the button is under the Store and opens the window', function()
        local store = modules.game_mainpanel.optionsController.ui.onPanel.store
        eq(store:getChildByIndex(2):getId(), 'teleportsButton')
        teleports().toggle()
        eq(window():isVisible(), true)
    end)
end, 4000)

step(function()
    test('two tabs of the same width, Hunts first', function()
        local kinds = window().listPage.kinds
        eq(kinds:getActiveTab(), 'hunts')
        eq(#kinds:getTabs(), 2)
        assert(math.abs(kinds.hunts:getWidth() - kinds.bosses:getWidth()) <= 1)
    end)
    test('one card for each hunt', function() eq(visibleCards(), #teleports().TELEPORT_HUNTS) end)
    window().listPage.kinds:selectTab('bosses')
end)
step(function()
    test('one card for each boss, with the class instead of the vocation and team', function()
        eq(visibleCards(), #teleports().TELEPORT_BOSSES)
        local filters = window().listPage.filters
        eq(filters.class:isVisible(), true)
        eq(filters.vocation:isVisible(), false)
        eq(filters.team:isVisible(), false)
    end)
    window().listPage.filters.class:setCurrentOption('Nemesis')
end)
step(function()
    test('class filter', function()
        local expected = 0
        for _, boss in ipairs(teleports().TELEPORT_BOSSES) do
            for _, name in ipairs(boss.creatures) do
                if teleports().TELEPORT_CREATURES[name].class then
                    if teleports().TELEPORT_CREATURES[name].class == 'Nemesis' then expected = expected + 1 end
                    break
                end
            end
        end
        assert(expected > 0)
        eq(visibleCards(), expected)
    end)
    window().listPage.kinds:selectTab('hunts')
    window().listPage.filters.search:setText('  DRAGON lord')
end)
step(function()
    test('search by creature', function()
        local expected = 0
        for _, hunt in ipairs(teleports().TELEPORT_HUNTS) do
            local text = (hunt.name .. '|' .. hunt.place .. '|' .. table.concat(hunt.creatures, '|')):lower()
            if text:find('dragon lord', 1, true) then expected = expected + 1 end
        end
        assert(expected > 0)
        eq(visibleCards(), expected)
    end)
    window().listPage.filters.search:setText('')
    window().listPage.filters.level:setCurrentIndex(2)
    window().listPage.filters.vocation:setCurrentOption('EM')
end)
step(function()
    test('level and vocation filters', function()
        local expected = 0
        for _, hunt in ipairs(teleports().TELEPORT_HUNTS) do
            if hunt.level <= 49 and hunt.vocations:find('EM') then expected = expected + 1 end
        end
        eq(visibleCards(), expected)
    end)
    test('the Teleport button works at any level (REQUIRE_LEVEL is off)', function()
        for _, card in ipairs(window().listPage.list:getChildren()) do
            eq(card.go:isEnabled(), true, card.name:getText())
        end
    end)
    test('page of a hunt, request and answers', function()
        local hunt = teleports().TELEPORT_HUNTS[1]
        teleports().showHunt(hunt)
        eq(#window().infoPage.creatures:getChildren(), #hunt.creatures)
        eq(window().infoPage:isVisible(), true)
        window().goButton.onClick()
        eq(sent[#sent], '233 go:' .. hunt.id)
        answer('fight')
        eq(window():isVisible(), true)
        assert(window().status:getText() ~= '')
        teleports().back()
        eq(window().listPage:isVisible(), true)
        answer('ok:' .. hunt.id)
        eq(window():isVisible(), false)
    end)
    for _, hunt in ipairs(teleports().TELEPORT_HUNTS) do
        test('page ' .. hunt.id, function()
            teleports().show()
            teleports().showHunt(hunt)
        end)
    end
    for _, boss in ipairs(teleports().TELEPORT_BOSSES) do
        test('boss ' .. boss.id, function()
            teleports().show()
            teleports().showHunt(boss)
            eq(window().infoPage.boss:isVisible(), true)
            eq(window().infoPage.hunt:isVisible(), false)
            window().goButton.onClick()
            eq(sent[#sent], '233 go:' .. boss.id)
        end)
    end
    teleports().hide()
    g_game.getProtocolGame = realProtocol
end)

function init()
    local function run(index)
        if index > #steps then
            os.remove(g_resources.getWorkDir() .. 'records/' .. RECORD)
            g_logger.info(string.format('LUATEST SUMMARY passed=%d failed=%d', passed, failed))
            scheduleEvent(function() g_app.exit() end, 300)
            return
        end
        test('step ' .. index, steps[index].fn)
        scheduleEvent(function() run(index + 1) end, steps[index].delay)
    end
    scheduleEvent(function() run(1) end, 2500)
end
