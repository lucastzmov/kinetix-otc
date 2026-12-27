-- Map View: with Options > Interface > "Show Large Minimap", the minimap leaves the main right panel for a panel of its
-- own over the sidebars of one side, as wide as the ones that are open. The map fills that panel and its buttons lie on
-- it. The side is the option "Large Minimap on the Left Side", also changed by dragging the title to the other half of
-- the client; with no left sidebar open the map waits on the right. The bottom border changes the height. The extended view has no Map View: the map is a loose block there.

MapView = {}

local OPTION = 'showMapView'
local OPTION_LEFT = 'showMapViewLeft'
local SETTING_HEIGHT = 'mapViewHeight'
local SETTING_SURFACE = 'mapViewSurface'

local DEFAULT_HEIGHT, MIN_HEIGHT = 200, 140 -- the rose and the three buttons under it need the minimum
local SIDEBAR_RESERVE = 100 -- room always left for the sidebar windows
local TITLE_HEIGHT, FRAME, BORDER_HEIGHT = 15, 3, 5
local PANEL_WIDTH = 176 -- the block in the main right panel, with the size of minimap.otui
local COMPACT_MAP = { width = 108, height = 111 }
local SEA_FLOOR = 7

local COMPACT_CONTROLS = { 'minimapRose', 'layersSlider', 'fullMap', 'zoomIn', 'zoomOut' }
local MAP_CONTROLS = { 'mapRose', 'mapSurface', 'mapFull', 'mapLayerUp', 'mapLayerDown', 'mapCenter', 'mapZoomOut',
    'mapZoomIn' }

local panel = nil
local updateEvent = nil
local enabled = false
local extended = false
local leftSide = false
local shownSide = nil -- side the panel is anchored to
local docked = false

local function sidebars()
    local interface = modules.game_interface
    return interface.getMainRightPanel(), interface.getRightPanel(), interface.getRightExtraPanel(),
        interface.getLeftPanel(), interface.getLeftExtraPanel()
end

local function isLeftOpen()
    local _, _, _, left, leftExtra = sidebars()
    return left:isOn() or leftExtra:isOn()
end

local function reloadMainPanel()
    -- before the game the blocks are not visible and would get no height; the login sets the sizes
    if g_game.isOnline() and modules.game_mainpanel then
        modules.game_mainpanel.reloadMainPanelSizes(true)
    end
end

-- Surface View: the satellite pictures the Cyclopedia map uses, only for the surface floors. The Cyclopedia forgets the
-- loaded floors when it first opens, so they are checked again at each move of the camera.
local function refreshSurface()
    local minimap = getMiniMapUi()
    local surface = docked and g_settings.getBoolean(SETTING_SURFACE, false)
    local camera = minimap:getCameraPosition()
    if surface and camera and camera.z <= SEA_FLOOR and g_game.isOnline() and
        not g_satelliteMap.hasChunksForFloor(camera.z) then
        g_satelliteMap.loadFloors(string.format('/data/things/%d', g_game.getFixedClientVersion()), camera.z, SEA_FLOOR)
    end
    minimap:setSatelliteMode(surface)

    local shown = surface and camera and g_satelliteMap.hasChunksForView(camera.z)
    panel.title:setText(shown and tr('Surface View') or tr('Map View'))
end

local function layoutMap(large)
    local ui = mapController.ui
    for _, id in ipairs(COMPACT_CONTROLS) do
        ui:getChildById(id):setVisible(not large)
    end
    for _, id in ipairs(MAP_CONTROLS) do
        ui:getChildById(id):setVisible(large)
    end

    local border = ui.minimapBorder
    if large then
        border:setMarginTop(0)
        border:setMarginLeft(0)
        border:addAnchor(AnchorRight, 'parent', AnchorRight)
        border:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    else
        border:removeAnchor(AnchorRight)
        border:removeAnchor(AnchorBottom)
        border:setMarginTop(5)
        border:setMarginLeft(8)
        border:setSize(COMPACT_MAP)
    end
end

local function dock()
    local ui = mapController.ui
    local parent = ui:getParent()
    if parent then
        parent:removeChild(ui)
    end
    panel:addChild(ui)
    ui:breakAnchors()
    for _, edge in ipairs({ AnchorTop, AnchorLeft, AnchorRight, AnchorBottom }) do
        ui:addAnchor(edge, 'parent', edge)
    end
    ui:setMarginTop(TITLE_HEIGHT)
    ui:setMarginLeft(FRAME)
    ui:setMarginRight(FRAME)
    ui:setMarginBottom(BORDER_HEIGHT)
    docked = true
    layoutMap(true)
    reloadMainPanel()
end

local function undock()
    local ui = mapController.ui
    panel:removeChild(ui)
    ui:breakAnchors()
    for _, setMargin in ipairs({ 'setMarginTop', 'setMarginLeft', 'setMarginRight', 'setMarginBottom' }) do
        ui[setMargin](ui, 0)
    end
    ui:setSize({ width = PANEL_WIDTH, height = ui.panelHeight })
    docked = false
    layoutMap(false)

    -- an order saved while the map was away does not have it: back to the top, not to the end
    local order = g_settings.getList('main_panel_order') or {}
    if #order > 0 and not table.contains(order, ui:getId()) then
        table.insert(order, 1, ui:getId())
        g_settings.setList('main_panel_order', order)
    end
    local main = sidebars()
    main:insertChild(1, ui)
    reloadMainPanel()
end

local function updateSize()
    local main, right, extra, left, leftExtra = sidebars()
    local width, reserve
    if shownSide == 'left' then
        width = left:isOn() and left:getWidth() or 0
        if leftExtra:isOn() then
            width = width + leftExtra:getMarginLeft() + leftExtra:getWidth()
        end
        reserve = SIDEBAR_RESERVE
    else
        width = right:getWidth()
        if extra:isOn() then
            width = width + extra:getWidth() + extra:getMarginRight()
        end
        reserve = main:getHeight() + SIDEBAR_RESERVE
    end
    panel:setWidth(width)

    local root = modules.game_interface.getRootPanel()
    local maximum = math.max(MIN_HEIGHT, root:getHeight() - reserve)
    local border = panel.resizeBorder
    border.minimum, border.maximum = MIN_HEIGHT, maximum
    if not border:isPressed() then
        local height = g_settings.getNumber(SETTING_HEIGHT, DEFAULT_HEIGHT)
        panel:setHeight(math.max(MIN_HEIGHT, math.min(height, maximum)))
    end
end

-- side: 'left', 'right' or nil (no Map View). The sidebars of that side start under the panel
local function anchorSide(side)
    if side == shownSide then
        return
    end
    shownSide = side
    if side then
        panel:breakAnchors()
        panel:addAnchor(AnchorTop, 'parent', AnchorTop)
        local edge = side == 'left' and AnchorLeft or AnchorRight
        panel:addAnchor(edge, 'parent', edge)
    end
    local main, _, extra, left, leftExtra = sidebars()
    for sidebar, sidebarSide in pairs({ [main] = 'right', [extra] = 'right', [left] = 'left', [leftExtra] = 'left' }) do
        if sidebarSide == side then
            sidebar:addAnchor(AnchorTop, panel:getId(), AnchorBottom)
        else
            sidebar:addAnchor(AnchorTop, 'parent', AnchorTop)
        end
    end
end

local function update()
    if not panel then
        return
    end
    local active = enabled and not extended and not g_platform.isMobile()
    if active ~= docked then
        -- while its block is being dragged the map waits for the drop
        if active and mapController.ui.slot then
            return MapView.scheduleUpdate(100)
        end
        if active then
            dock()
        else
            undock()
        end
        panel:setVisible(active)
        refreshSurface()
    end
    anchorSide(active and (leftSide and isLeftOpen() and 'left' or 'right') or nil)
    if active then
        updateSize()
    end
end

function MapView.scheduleUpdate(delay)
    if updateEvent then
        return
    end
    updateEvent = scheduleEvent(function()
        updateEvent = nil
        update()
    end, delay or 1)
end

-- another sidebar opened or closed, the client window resized, the main right panel changed its height
local function onSidebarGeometryChange()
    if docked then
        MapView.scheduleUpdate()
    end
end

function MapView.init()
    panel = g_ui.createWidget('MapViewPanel', modules.game_interface.getRootPanel())
    panel.onGeometryChange = function()
        if panel.resizeBorder:isPressed() then
            g_settings.set(SETTING_HEIGHT, panel:getHeight())
        end
    end
    local _, right, extra, left, leftExtra = sidebars()
    for _, sidebar in ipairs({ right, extra, left, leftExtra }) do
        connect(sidebar, { onGeometryChange = onSidebarGeometryChange })
    end

    -- the title drags the map to the other side
    panel:setDraggable(true)
    panel.onDragEnter = function()
        g_mouse.pushCursor('horizontal')
        return true
    end
    panel.onDragMove = function()
        return true
    end
    panel.onDragLeave = function(_, _, mousePos)
        g_mouse.popCursor('horizontal')
        local root = modules.game_interface.getRootPanel()
        modules.client_options.setOption(OPTION_LEFT, mousePos.x < root:getX() + root:getWidth() / 2)
        return true
    end

    local ui = mapController.ui
    ui.mapRose.onRoseClick = function(_, offsetX, offsetY)
        onMinimapRoseClick(offsetX, offsetY)
    end
    getMiniMapUi().onCameraPositionChange = function(self, position, oldPosition)
        UIMinimap.onCameraPositionChange(self, position, oldPosition)
        if docked then
            refreshSurface()
        end
    end

    enabled = g_settings.getBoolean(OPTION, true)
    leftSide = g_settings.getBoolean(OPTION_LEFT, false)
    update()
end

function MapView.terminate()
    removeEvent(updateEvent)
    updateEvent = nil
    if not panel then
        return
    end
    local _, right, extra, left, leftExtra = sidebars()
    for _, sidebar in ipairs({ right, extra, left, leftExtra }) do
        disconnect(sidebar, { onGeometryChange = onSidebarGeometryChange })
    end
    enabled = false
    update()
    panel:destroy()
    panel = nil
end

function MapView.setExtended(value)
    extended = value
    update()
end

-- option showMapView (client_options)
function setMapViewEnabled(value)
    enabled = value and true or false
    update()
end

-- option showMapViewLeft
function setMapViewLeft(value)
    value = value and true or false
    local changed = value ~= leftSide
    leftSide = value
    -- chosen by the player with no left sidebar open: open one, the map lies over it
    if changed and value and enabled and not extended and not isLeftOpen() then
        modules.client_options.setOption('showLeftPanel', true)
    end
    update()
end

function toggleSurfaceView()
    g_settings.set(SETTING_SURFACE, not g_settings.getBoolean(SETTING_SURFACE, false))
    refreshSurface()
end
