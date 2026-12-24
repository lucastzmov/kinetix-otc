-- Ravyria: the fixes of RAVYRIA_TAREFAS.md in the interface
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
local received = {}
local steps = {}
local function step(fn, delay) steps[#steps + 1] = { fn = fn, delay = delay or 200 } end

local RECORD = 'zz_ravyria_lista.txt'

step(function()
    g_game.setClientVersion(g_game.getFixedClientVersion())
    g_game.setProtocolVersion(1540)
    g_modules.ensureModuleLoaded('game_interface')
    if EnterGame and EnterGame.hide then EnterGame.hide() end
    modules.game_interface.show()
end, 1000)

step(function()
    local file = assert(io.open(g_resources.getWorkDir() .. 'records/' .. RECORD, 'w'))
    -- the news packet (0x98: u32 1, u8 1) and the shop of the Task Board (0x5B: one offer of two items)
    file:write('< 100 000F\n< 700 980100000001\n< 800 5B020103010041010042E30B0000DB0B00006400000000\n< 200000 1D\n')
    file:close()
    connect(g_game, {
        onGameNews = function(newsId, highlight) received.news = { newsId, highlight } end,
        onTaskHuntingShopData = function(offers) received.offers = offers end
    })
    g_game.playRecord(RECORD)
end, 1500)


step(function()
    test('session on the screen', function() assert(g_game.isOnline(), 'offline') end)

    test('the profile of the character is saved when the option changes, and the bot is refreshed', function()
        local profiles, options = modules.client_profiles, modules.client_options
        local before, refreshed = options.getOption('profile'), 0
        local refresh = modules.game_bot.refresh
        modules.game_bot.refresh = function() refreshed = refreshed + 1 end
        local ok, err = pcall(function()
            options.setOption('profile', 4)
            eq(profiles.getProfileFromSettings(), 4, 'profile of the character')
            profiles.collectiveReload()
            eq(refreshed, 1, 'refresh of the bot')
        end)
        options.setOption('profile', before)
        modules.game_bot.refresh = refresh
        assert(ok, err)
    end)

    test('Boss Cooldowns: Esc leaves the search', function()
        local analyser = modules.game_analyser
        local search = analyser.BossCooldown.window.contentsPanel.searchText
        search:getParent():focusChild(search, KeyboardFocusReason)
        eq(search:getParent():getFocusedChild(), search, 'before')
        search.onKeyPress(search, KeyEscape, 0)
        eq(search:getParent():getFocusedChild(), nil, 'after')
    end)

    test('Loot Analyser: the value of an item without a given price', function()
        local loot = modules.game_analyser.LootAnalyser
        local items = loot.lootedItems
        loot.lootedItems = { [3043] = { count = 2, name = 'crystal coin', basePrice = 0 },
            [3031] = { count = 1, name = 'gold coin', basePrice = 5 } }
        local ok, err = pcall(function()
            loot:updateBasePriceFromLootedItems(3043)
            loot:updateBasePriceFromLootedItems(3031)
            eq(loot.lootedItems[3043].basePrice, 10000)
            eq(loot.lootedItems[3031].basePrice, 1)
        end)
        loot.lootedItems = items
        assert(ok, err)
    end)

    test('action bars: data that cannot be saved only goes to the log', function()
        local encode = json.encode
        json.encode = function() error('refused') end
        local ok, err = pcall(modules.game_actionbar.ApiJson.saveData)
        json.encode = encode
        assert(ok, err)
    end)

    test('packets: the game news and the two items of a Task Board offer reach the Lua', function()
        assert(received.news, 'no news'); eq(received.news[1], 1); eq(received.news[2], true)
        assert(received.offers, 'no offers')
        eq(received.offers[1].itemId, '3043'); eq(received.offers[1].secondItemId, '3035')
        eq(received.offers[1].price, '100')
    end)

    test('interface scales: at most two decimal places in the text', function()
        local density = g_window.getDisplayDensity
        g_window.getDisplayDensity = function() return 1.0419334173203 end
        local options = modules.client_options
        local ok, err = pcall(function()
            for _, id in ipairs({ 'creatureInformationScale', 'staticTextScale', 'animatedTextScale' }) do
                local before = options.getOption(id)
                options.setOption(id, 0, true)
                local text = options.panels.interface:recursiveGetChildById(id):getText()
                options.setOption(id, before, true)
                assert(text:find('1.04x', 1, true), text)
            end
        end)
        g_window.getDisplayDensity = density
        assert(ok, err)
    end)

    test('table.popvalue', function()
        local list = { 'a', 'b', 'c' }
        eq(table.popvalue(list, 'b'), true); eq(table.concat(list), 'ac')
        eq(table.popvalue(list), true); eq(table.concat(list), 'a')
        eq(table.popvalue(list, 'z'), false)
    end)

    test('names of the hotkeys: whole when they fit, cut to the column when they do not', function()
        local options = modules.client_options
        local label = g_ui.createWidget('KeybindsTableColumn', rootWidget)
        local cut = 0
        for _, keybind in pairs(Keybind.defaultKeybinds) do
            local name = tr(keybind.category) .. ': ' .. tr(keybind.action)
            local length = options.fitKeybindName(name)
            if length < #name then cut = cut + 1 end
            label:setText(name:sub(1, length) .. (length < #name and '...' or ''))
            assert(label:getTextSize().width <= 284, name)
        end
        label:destroy()
        assert(cut < 10, cut .. ' names cut')
    end)

    test('Task Board: an offer of two items shows both', function()
        local board = modules.game_taskboard.TaskBoardController
        local item = board:parseShopItem({ id = '0', offerType = '3', title = 'Pair', itemId = '3043',
            secondItemId = '3035', price = '1' })
        eq(item.itemId, 3043); eq(item.secondItemId, 3035)
        eq(board:parseShopItem({ id = '0', offerType = '0', itemId = '3043', secondItemId = '3035' }).secondItemId, 0)
    end)

    test('Game news: the Compendium button is highlighted until the window opens, once for the same news', function()
        local compendium = modules.game_compendium
        local button
        for _, widget in ipairs(rootWidget:recursiveGetChildren()) do
            if widget:getId() == 'compendiumButton' and widget:getChildById('highlight') then button = widget end
        end
        assert(button, 'no button')
        local highlight = button:getChildById('highlight')
        local seen = g_settings.getString('compendiumSeenNews')
        g_settings.set('compendiumSeenNews', '0')
        signalcall(g_game.onGameNews, 1, true)
        eq(highlight:isExplicitlyVisible(), true, 'news')
        compendium.show()
        eq(highlight:isExplicitlyVisible(), false, 'opened')
        compendium.hide()
        signalcall(g_game.onGameNews, 1, true)
        eq(highlight:isExplicitlyVisible(), false, 'same news')
        signalcall(g_game.onGameNews, 1, false)
        eq(compendium.compendiumController and compendium.compendiumController.ui:isVisible(), true, 'opens')
        compendium.hide()
        g_settings.set('compendiumSeenNews', seen)
    end)
end)

step(function()
    local board = modules.game_taskboard.TaskBoardController
    board:show()
    board:onShopData({ { id = '0', offerType = '3', title = 'Pair', description = '', price = '1', bought = '0',
        itemId = '3043', secondItemId = '3035', status = '0' } })
end)
step(function()
    test('Task Board: the two items stay inside the preview, side by side', function()
        local preview = modules.game_taskboard.TaskBoardController:getPanel('shop').list:getChildByIndex(1).preview
        eq(preview.item:getItemId(), 3043); eq(preview.secondItem:getItemId(), 3035)
        eq(preview.secondItem:isExplicitlyVisible(), true, 'second item')
        eq(preview.item:getX() - preview:getX(), 0, 'x'); eq(preview.item:getY() - preview:getY(), 0, 'y')
    end)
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
