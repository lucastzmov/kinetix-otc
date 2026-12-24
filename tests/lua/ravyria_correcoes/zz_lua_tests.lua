-- Ravyria: custom hotkeys (Options > Hotkeys), XP Boost button of the status bar and the Apply error of Weapon Proficiency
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

local RECORD = 'zz_ravyria_correcoes.txt'
local real = {}
local calls = {}

local function press(action, data)
    local mode = Keybind.chatMode
    Keybind.newHotkey(action, data, '', '', mode)
    local id = #Keybind.hotkeys[mode][Keybind.currentPreset]
    local ok, err = pcall(Keybind.hotkeyCallback, id, mode)
    Keybind.removeHotkey(id, mode)
    assert(ok, err)
end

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
    test('session on the screen', function() assert(g_game.isOnline(), 'offline') end)
    local console, aim = modules.game_console, modules.game_spellaim
    real.sendHotkeyText, real.castSpell, real.setHotkeyText = console.sendHotkeyText, aim.castSpell, console.setHotkeyText
    console.sendHotkeyText = function(text) calls[#calls + 1] = 'say ' .. text end
    aim.castSpell = function(text) calls[#calls + 1] = 'cast ' .. text end

    test('Assign Spell casts the words, with the parameter', function()
        press(HOTKEY_ACTION.SPELL, { words = 'exura' })
        eq(calls[#calls], 'cast exura')
        press(HOTKEY_ACTION.SPELL, { words = 'exura sio', parameter = '"Ann"' })
        eq(calls[#calls], 'cast exura sio "Ann"')
    end)
    test('Assign Text sent automatically is said', function()
        press(HOTKEY_ACTION.TEXT_AUTO, { text = 'hi' })
        eq(calls[#calls], 'say hi')
    end)
    test('Assign Text goes to the entry line of the NPC dialog while it is open', function()
        local taken
        console.setHotkeyText = function(text) taken = text; return true end
        press(HOTKEY_ACTION.TEXT, { text = 'trade' })
        console.setHotkeyText = real.setHotkeyText
        eq(taken, 'trade')
    end)
    if not console.isChatEnabled() then console.toggleChat() end
    test('Assign Text with the chat on raises no error', function() press(HOTKEY_ACTION.TEXT, { text = 'chat on' }) end)
end)

step(function()
    local console = modules.game_console
    test('Assign Text waits in the chat field', function() eq(console.getConsole():getText(), 'chat on') end)
    console.getConsole():setText('')
    console.toggleChat()
    test('Assign Text with the chat off raises no error', function()
        eq(console.isChatEnabled(), false, 'chat')
        press(HOTKEY_ACTION.TEXT, { text = 'chat off' })
    end)
end)

step(function()
    local console = modules.game_console
    test('Assign Text turns the chat on and waits in the field', function()
        eq(console.isChatEnabled(), true, 'chat')
        eq(console.getConsole():getText(), 'chat off')
    end)
    console.getConsole():setText('')
    console.sendHotkeyText, modules.game_spellaim.castSpell = real.sendHotkeyText, real.castSpell

    test('XP Boost of the status bar opens the XP Boost offers', function()
        local buttons, asked = {}, {}
        for _, widget in ipairs(rootWidget:recursiveGetChildren()) do
            if widget:getId() == 'xpBoostBtn' and widget.onClick then buttons[#buttons + 1] = widget end
        end
        assert(#buttons > 0, 'no button')
        local request = g_game.requestStoreCategoryLink
        g_game.requestStoreCategoryLink = function(category) asked[#asked + 1] = category end
        local ok, err = pcall(function() for _, button in ipairs(buttons) do button.onClick(button) end end)
        g_game.requestStoreCategoryLink = request
        assert(ok, err)
        eq(#asked, #buttons, 'requests')
        for _, category in ipairs(asked) do eq(category, StoreCategoryLink.XpBoost, 'category') end
    end)
    test('XP Boost: both layouts of the bar have the right action', function()
        local text = g_resources.readFileContents('/styles/30-statsbar.otui')
        local _, count = text:gsub('openCategoryLink%(StoreCategoryLink%.XpBoost%)', '')
        eq(count, 2)
    end)
    modules.game_store.hide()

    local window = modules.game_proficiency.WeaponProficiency
    local apply, update, pending = window.applyPendingSelections, window.updateApplyButtonState, window.hasPendingChanges
    window.applyPendingSelections = function() error('refused') end
    window.updateApplyButtonState = function() end
    window.hasPendingChanges = function() return true end
    for _, name in ipairs({ 'onApplyClick', 'onOkClick' }) do
        test('Weapon Proficiency: a failure in ' .. name .. ' drops the pending choices', function()
            window.pendingSelections, window.pendingReset = { [1] = 2 }, true
            window[name](window)
            eq(next(window.pendingSelections), nil, 'choices')
            eq(window.pendingReset, false, 'reset')
        end)
    end
    window.applyPendingSelections, window.updateApplyButtonState, window.hasPendingChanges = apply, update, pending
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
