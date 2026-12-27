-- Welcome gift of the new characters (EXTENSION of our server, canary data/scripts/creaturescripts/player/
-- welcome_gift.lua): a box with a present stays over the last square of the game window until the player chooses
-- the exercise weapon. The window with the weapons is a modal dialog of the server.

local OPCODE_WELCOME_GIFT = 232

local MIN_SIZE = 24
local MARGIN = 5             -- from the right and the bottom of the map

-- the line of 1 px that runs along the border of the box: pieces that fade out behind the first one
local TICK = 30              -- ms
local LAP_TIME = 2400
local PIECES, PIECE_LENGTH = 14, 3
local LINE_COLOR = '#d9a6ff'

local button
local mapFrame
local pieces = {}
local lineEvent

-- the box has the size of a square and stays over the last one of the game window, whatever its size on the screen
local function updateGeometry()
    if not button or button:isDestroyed() then
        return
    end
    local interface = modules.game_interface
    local map = interface.getMapPanel()
    local right, bottom = MARGIN, MARGIN
    local height = map:getPaddingRect().height
    -- with the aspect ratio kept, the map can be smaller than its panel
    if mapFrame and not mapFrame:isDestroyed() and mapFrame:isVisible() then
        -- the frame goes 1 px around the map
        height = mapFrame:getHeight() - 2
        right = right + 1 + interface.getRightActionPanel():getX() - (mapFrame:getX() + mapFrame:getWidth())
        bottom = bottom + 1 + interface.getBottomSplitter():getY() - (mapFrame:getY() + mapFrame:getHeight())
    end
    local square = math.max(MIN_SIZE, math.floor(height / map:getVisibleDimension().height + 0.5))
    button:setSize({ width = square, height = square })
    button:setMarginRight(right)
    button:setMarginBottom(bottom)
end

local function later()
    addEvent(updateGeometry)
end

-- rectangle of a piece that ends `distance` pixels after the top left corner, clockwise; a piece stops at the corner
local function pieceRect(distance)
    local side = button:getWidth() - 1
    distance = distance % (4 * side)
    local edge = math.floor(distance / side)
    local last = math.floor(distance - edge * side)
    local first = math.max(0, last - PIECE_LENGTH + 1)
    local length = last - first + 1
    local x, y = button:getX(), button:getY()
    if edge == 0 then
        return { x = x + first, y = y, width = length, height = 1 }
    elseif edge == 1 then
        return { x = x + side, y = y + first, width = 1, height = length }
    elseif edge == 2 then
        return { x = x + side - last, y = y + side, width = length, height = 1 }
    end
    return { x = x, y = y + side - last, width = 1, height = length }
end

local function moveLine()
    local head = (g_clock.millis() % LAP_TIME) / LAP_TIME * 4 * (button:getWidth() - 1)
    for index, piece in ipairs(pieces) do
        piece:setRect(pieceRect(head - (index - 1) * PIECE_LENGTH))
    end
end

local function hide()
    removeEvent(lineEvent)
    lineEvent = nil
    if button and not button:isDestroyed() then
        button:hide()
    end
end

local function show()
    updateGeometry()
    button:show()
    if not lineEvent then
        moveLine()
        lineEvent = cycleEvent(moveLine, TICK)
    end
end

local function send(request)
    local protocol = g_game.getProtocolGame()
    if protocol then
        protocol:sendExtendedOpcode(OPCODE_WELCOME_GIFT, request)
    end
end

local function open()
    local locale = modules.client_locales.getCurrentLocale()
    send(locale and locale.name == 'pt' and 'open:pt' or 'open:en')
end

local function onStatus(_, _, status)
    if status == '1' and g_game.isOnline() then
        show()
    else
        hide()
    end
end

-- the request waits in the client until the server accepts extended opcodes
local function onGameStart()
    send('status')
end

function init()
    g_ui.importStyle('welcomegift')
    local interface = modules.game_interface
    local root = interface.getRootPanel()
    button = g_ui.createWidget('WelcomeGiftButton', root)
    -- right above the map, below the panels and the windows
    root:moveChildToIndex(button, root:getChildIndex(interface.getMapPanel()) + 1)
    button:setTooltip(tr('Welcome gift: click to choose your training weapon'))
    button.onClick = open
    for index = 1, PIECES do
        local piece = g_ui.createWidget('UIWidget', button)
        piece:setPhantom(true)
        piece:setFocusable(false)
        piece:setBackgroundColor(LINE_COLOR)
        piece:setOpacity(1 - (index - 1) / PIECES)
        pieces[index] = piece
    end
    -- an item dropped on the present falls on the map
    button.onDrop = function(_, widget, mousePos)
        local map = interface.getMapPanel()
        return map.onDrop and map:onDrop(widget, mousePos) or false
    end

    mapFrame = interface.getMapFrame()
    if mapFrame then
        connect(mapFrame, { onGeometryChange = later, onVisibilityChange = later })
    end
    -- the zoom changes the squares and not the frame
    connect(interface.getMapPanel(), { onGeometryChange = later, onZoomChange = later })
    ProtocolGame.registerExtendedOpcode(OPCODE_WELCOME_GIFT, onStatus)
    connect(g_game, { onGameStart = onGameStart, onGameEnd = hide })
    if g_game.isOnline() then
        onGameStart()
    end
end

function terminate()
    hide()
    disconnect(g_game, { onGameStart = onGameStart, onGameEnd = hide })
    disconnect(modules.game_interface.getMapPanel(), { onGeometryChange = later, onZoomChange = later })
    ProtocolGame.unregisterExtendedOpcode(OPCODE_WELCOME_GIFT)
    if mapFrame and not mapFrame:isDestroyed() then
        disconnect(mapFrame, { onGeometryChange = later, onVisibilityChange = later })
    end
    mapFrame = nil
    if button and not button:isDestroyed() then
        button:destroy()
    end
    pieces = {}
    button = nil
end
