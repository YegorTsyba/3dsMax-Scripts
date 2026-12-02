/*  ==========================================================================
    Randomize Wire Color  v3.0.0  (2026-12-02)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Gives objects random but evenly spread wire colors, so neighbours
        never get almost the same color. 10 palettes (Pastel, Vivid, Muted,
        Deep, Warm, Ocean, Forest, Earth, Candy, Black & White) plus a
        Custom range of hue / saturation / value.
        One color per object, instance, group, layer or material.
        "Show object colors" switches the viewport Display Color (shaded
        and wireframe) to the object color in one click; release it and
        the previous settings come back. One undo step per run.
        Settings are saved in  <plugcfg>\YT_RandomizeWireColor.ini  and
        used by the Quick macro too.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Pick a palette, select objects and press
        "Randomize" - every press gives new colors. Nothing selected - the
        whole scene is colored (option). Click the palette strip to see
        another sample.
        From a script (no window); seed: repeats a result:
            YT_RandomizeWireColor.randomizeColors()
            YT_RandomizeWireColor.randomizeColors nodes:(geometry as array) palette:"Vivid" colorBy:#instance seed:42
            YT_RandomizeWireColor.showObjectColors true

    Compatibility: 3ds Max 2018 and newer

    License and disclaimer:
        Copyright (c) 2023-2026 Yegor Tsyba. All rights reserved.
        Free for personal and commercial use.
        Do not sell, re-upload or redistribute this script, modified or not,
        without written permission of the author - share a link to the
        author's page instead.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
        OR IMPLIED. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY CLAIM,
        DAMAGES, DATA LOSS OR OTHER LIABILITY ARISING FROM THE USE OF THIS
        SCRIPT. USE AT YOUR OWN RISK AND SAVE YOUR SCENE BEFORE USING IT.
    ========================================================================== */

global YT_RandomizeWireColor
global YT_RandomizeWireColor_Rollout
global YT_RandomizeWireColorPalette
global YT_RandomizeWireColorTool
global YT_RandomizeWireColor_NoDialog
global YT_TestMode

-- a dialog of an older load would stay open and lose its rollout definition
try (destroyDialog YT_RandomizeWireColor_Rollout) catch ()

-- all values are 0..255 like color.h / .s / .v in 3ds Max; the hue circle is 0..255 (255 = 0 = red),
-- hueMin > hueMax wraps over red (240..40 = magenta, red, orange, yellow)
-- spread #hue: hues are spread evenly; #value: brightness is spread evenly
struct YT_RandomizeWireColorPalette
(
    name,
    hueMin = 0,
    hueMax = 255,
    satMin = 100,
    satMax = 100,
    valMin = 230,
    valMax = 230,
    spread = #hue
)

struct YT_RandomizeWireColorTool
(
    toolName = "Randomize Wire Color",
    version = "3.0.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    repoUrl = "https://github.com/YegorTsyba/3dsMax-Scripts",
    donateUrl = "https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md",
    iniSection = "YT_RandomizeWireColor",

    palettes = #(),
    paletteIndex = 1,
    colorBy = #object,
    colorByChoices = #(#object, #instance, #group, #layer, #material),
    useAllIfEmpty = true,
    includeGeometry = true,
    includeShapes = false,
    includeOther = false,
    lastSeed = 0,
    maxSeed = 999999,
    displayColorChoices = #(#object, #material),
    savedShadedColor = undefined,
    savedWireColor = undefined,
    dialogPos = undefined,
    previewSwatchCount = 12,

    -- palettes ----------------------------------------------------------------

    fn buildPalettes =
    (
        palettes = #(
            YT_RandomizeWireColorPalette name:"Pastel"        hueMin:0   hueMax:255 satMin:100 satMax:100 valMin:230 valMax:230,
            YT_RandomizeWireColorPalette name:"Vivid"         hueMin:0   hueMax:255 satMin:210 satMax:255 valMin:225 valMax:255,
            YT_RandomizeWireColorPalette name:"Muted"         hueMin:0   hueMax:255 satMin:50  satMax:100 valMin:150 valMax:200,
            YT_RandomizeWireColorPalette name:"Deep"          hueMin:0   hueMax:255 satMin:170 satMax:230 valMin:110 valMax:165,
            YT_RandomizeWireColorPalette name:"Warm"          hueMin:240 hueMax:42  satMin:130 satMax:220 valMin:200 valMax:250,
            YT_RandomizeWireColorPalette name:"Ocean"         hueMin:110 hueMax:160 satMin:130 satMax:230 valMin:140 valMax:235,
            YT_RandomizeWireColorPalette name:"Forest"        hueMin:45  hueMax:100 satMin:110 satMax:200 valMin:100 valMax:200,
            YT_RandomizeWireColorPalette name:"Earth"         hueMin:12  hueMax:40  satMin:90  satMax:170 valMin:110 valMax:210,
            YT_RandomizeWireColorPalette name:"Candy"         hueMin:200 hueMax:15  satMin:80  satMax:150 valMin:230 valMax:255,
            YT_RandomizeWireColorPalette name:"Black & White" hueMin:0   hueMax:0   satMin:0   satMax:0   valMin:10  valMax:245 spread:#value,
            YT_RandomizeWireColorPalette name:"Custom"        hueMin:0   hueMax:255 satMin:100 satMax:180 valMin:180 valMax:240
        )
        paletteIndex = amax 1 (amin paletteIndex palettes.count)
    ),

    fn getCustomIndex = palettes.count,

    fn getActivePalette = palettes[paletteIndex],

    fn getPaletteNames = for palette in palettes collect palette.name,

    -- "Classic" of version 2 is "Pastel" now
    fn findPaletteIndex paletteName =
    (
        local found = 0
        if isKindOf paletteName String and (toLower paletteName) == "classic" do paletteName = "Pastel"
        if isKindOf paletteName String do
            for i = 1 to palettes.count while found == 0 do
                if (toLower palettes[i].name) == (toLower paletteName) do found = i
        found
    ),

    -- colors (pure math) -----------------------------------------------------

    fn clampByte value = amax 0 (amin 255 value),

    fn hsvToColor hueValue satValue valValue =
    (
        local hueSector = (mod (mod hueValue 255.0 + 255.0) 255.0) / 255.0 * 6.0
        local sat = (clampByte satValue) / 255.0
        local val = (clampByte valValue) / 255.0
        local sector = (floor hueSector) as integer
        local frac = hueSector - sector
        local p = val * (1.0 - sat)
        local q = val * (1.0 - sat * frac)
        local t = val * (1.0 - sat * (1.0 - frac))
        local rgb = case sector of
        (
            0: [val, t, p]
            1: [q, val, p]
            2: [p, val, t]
            3: [p, q, val]
            4: [t, p, val]
            default: [val, p, q]
        )
        color (rgb.x * 255.0) (rgb.y * 255.0) (rgb.z * 255.0)
    ),

    fn getHueSpan palette =
    (
        local span = if palette.hueMax >= palette.hueMin then palette.hueMax - palette.hueMin \
                     else 255 - palette.hueMin + palette.hueMax
        -- the full circle: first and last hue must not meet at red
        if span >= 254 then 255.0 else span as float
    ),

    fn randomBetween valueA valueB =
    (
        local low = amin valueA valueB
        local high = amax valueA valueB
        if low == high then low as float else random (low as float) (high as float)
    ),

    fn randomHue palette = palette.hueMin + random 0.0 (getHueSpan palette),

    fn shuffleItems items =
    (
        for i = items.count to 2 by -1 do
        (
            local j = random 1 i
            local swapItem = items[i]
            items[i] = items[j]
            items[j] = swapItem
        )
        items
    ),

    -- colorCount colors of the palette: the spread channel (hue or value) is cut into
    -- equal steps with one random offset, so colors are random and still far apart
    fn makeColors palette colorCount shuffled:true =
    (
        local colors = #()
        if colorCount > 0 do
        (
            local spreadMin = if palette.spread == #value then amin palette.valMin palette.valMax else palette.hueMin
            local spreadSpan = if palette.spread == #value then abs (palette.valMax - palette.valMin) else getHueSpan palette
            local step = spreadSpan / (colorCount as float)
            local offset = random 0.0 step
            for i = 1 to colorCount do
            (
                local spreadValue = spreadMin + offset + (i - 1) * step
                local hueValue = if palette.spread == #value then randomHue palette else spreadValue
                local valValue = if palette.spread == #value then spreadValue else randomBetween palette.valMin palette.valMax
                local satValue = randomBetween palette.satMin palette.satMax
                append colors (hsvToColor hueValue satValue valValue)
            )
            if shuffled do shuffleItems colors
        )
        colors
    ),

    fn makePreviewBitmap palette previewWidth previewHeight =
    (
        local backColor = try ((colorMan.getColor #background) * 255.0) catch ([68, 68, 68])
        backColor = color backColor.x backColor.y backColor.z
        local previewBitmap = bitmap previewWidth previewHeight color:backColor
        local colors = makeColors palette previewSwatchCount shuffled:false
        local gap = 2
        local swatchWidth = (previewWidth - gap * (previewSwatchCount - 1)) / (previewSwatchCount as float)
        local row = for x = 0 to previewWidth - 1 collect
        (
            local slot = (floor (x / (swatchWidth + gap))) as integer
            local inSwatch = (x - slot * (swatchWidth + gap)) < swatchWidth
            if inSwatch and slot < colors.count then colors[slot + 1] else backColor
        )
        for y = 0 to previewHeight - 1 do setPixels previewBitmap [0, y] row
        previewBitmap
    ),

    -- objects -----------------------------------------------------------------

    fn isWanted obj =
    (
        local objClass = classOf obj
        local objSuper = superClassOf obj
        if objClass == TargetObject then false
        else if isGroupHead obj then false
        else if objSuper == GeometryClass then includeGeometry
        else if objSuper == Shape then includeShapes
        else includeOther
    ),

    fn collectNodes =
    (
        local sourceNodes = selection as array
        if sourceNodes.count == 0 and useAllIfEmpty do
            sourceNodes = for obj in objects where not obj.isHiddenInVpt collect obj
        for obj in sourceNodes where isValidNode obj and isWanted obj collect obj
    ),

    fn getOuterGroupHead obj =
    (
        local groupHead = undefined
        local parentNode = obj.parent
        while parentNode != undefined do
        (
            if isGroupHead parentNode do groupHead = parentNode
            parentNode = parentNode.parent
        )
        groupHead
    ),

    fn getGroupKey obj =
    (
        case colorBy of
        (
            #instance: obj.baseObject
            #group: (local groupHead = getOuterGroupHead obj; if groupHead == undefined then obj else groupHead)
            #layer: obj.layer.name
            #material: obj.material
            default: obj
        )
    ),

    fn groupNodes nodes =
    (
        local keys = #()
        local groups = #()
        for obj in nodes do
        (
            local key = getGroupKey obj
            local groupIndex = if colorBy == #object then 0 else findItem keys key
            if groupIndex == 0 then
            (
                append keys key
                append groups #(obj)
            )
            else append groups[groupIndex] obj
        )
        groups
    ),

    fn makeNewSeed = random 1 maxSeed,

    -- the randomizeColors keyword colorBy: hides the property of the same name, so it is set here
    fn setColorBy choice =
    (
        if (findItem colorByChoices choice) > 0 do colorBy = choice
        colorBy
    ),

    -- main --------------------------------------------------------------------

    -- returns #(ok, messageText); lastSeed holds the seed that was used
    fn randomizeColors nodes:unsupplied palette:unsupplied colorBy:unsupplied seed:unsupplied =
    (
        if palette != unsupplied do
        (
            local namedIndex = findPaletteIndex palette
            if namedIndex > 0 do paletteIndex = namedIndex
        )
        if colorBy != unsupplied do setColorBy colorBy
        if nodes == unsupplied do nodes = collectNodes()
        nodes = if isKindOf nodes Array or isKindOf nodes ObjectSet then \
                    for obj in nodes where isValidNode obj collect obj \
                else #()
        local usedSeed = if isKindOf seed Number and seed >= 1 then (amin maxSeed (seed as integer)) else makeNewSeed()
        lastSeed = usedSeed
        if nodes.count == 0 then
            #(false, "Nothing to color. Select objects (check the object types).")
        else
        (
            ::seed usedSeed
            local groups = groupNodes nodes
            local colors = makeColors (getActivePalette()) groups.count
            undo "Randomize Wire Color" on
            (
                for i = 1 to groups.count do
                    for obj in groups[i] do obj.wirecolor = colors[i]
            )
            redrawViews()
            local message = "Colored " + (nodes.count as string) + " object(s)"
            if groups.count != nodes.count do message += ", " + (groups.count as string) + " color(s)"
            #(true, message + ": " + (getActivePalette()).name + ", seed " + (usedSeed as string) + ".")
        )
    ),

    -- settings and ui ---------------------------------------------------------

    fn getIniPath = (getDir #plugcfg) + "\\YT_RandomizeWireColor.ini",

    fn readIniInteger key fallback =
    (
        local savedText = getINISetting (getIniPath()) iniSection key
        local savedValue = if savedText == "" then undefined else (try (savedText as integer) catch undefined)
        if savedValue == undefined then fallback else clampByte savedValue
    ),

    fn readIniBool key fallback =
    (
        local savedText = toLower (getINISetting (getIniPath()) iniSection key)
        if savedText == "true" then true else if savedText == "false" then false else fallback
    ),

    fn loadSettings =
    (
        local savedIndex = findPaletteIndex (getINISetting (getIniPath()) iniSection "palette")
        if savedIndex > 0 do paletteIndex = savedIndex
        local custom = palettes[getCustomIndex()]
        custom.hueMin = readIniInteger "customHueMin" custom.hueMin
        custom.hueMax = readIniInteger "customHueMax" custom.hueMax
        custom.satMin = readIniInteger "customSatMin" custom.satMin
        custom.satMax = readIniInteger "customSatMax" custom.satMax
        custom.valMin = readIniInteger "customValMin" custom.valMin
        custom.valMax = readIniInteger "customValMax" custom.valMax
        custom.spread = if (getINISetting (getIniPath()) iniSection "customSpread") == "value" then #value else #hue
        local savedColorBy = (getINISetting (getIniPath()) iniSection "colorBy") as name
        if (findItem colorByChoices savedColorBy) > 0 do colorBy = savedColorBy
        useAllIfEmpty = readIniBool "useAllIfEmpty" useAllIfEmpty
        includeGeometry = readIniBool "includeGeometry" includeGeometry
        includeShapes = readIniBool "includeShapes" includeShapes
        includeOther = readIniBool "includeOther" includeOther
        local keptShaded = (getINISetting (getIniPath()) iniSection "savedShadedColor") as name
        local keptWire = (getINISetting (getIniPath()) iniSection "savedWireColor") as name
        savedShadedColor = if (findItem displayColorChoices keptShaded) > 0 then keptShaded else undefined
        savedWireColor = if (findItem displayColorChoices keptWire) > 0 then keptWire else undefined
        local savedPos = try (execute (getINISetting (getIniPath()) iniSection "dialogPos")) catch undefined
        dialogPos = if isKindOf savedPos Point2 then savedPos else undefined
    ),

    fn saveSettings =
    (
        local custom = palettes[getCustomIndex()]
        setINISetting (getIniPath()) iniSection "palette" (getActivePalette()).name
        setINISetting (getIniPath()) iniSection "customHueMin" (custom.hueMin as string)
        setINISetting (getIniPath()) iniSection "customHueMax" (custom.hueMax as string)
        setINISetting (getIniPath()) iniSection "customSatMin" (custom.satMin as string)
        setINISetting (getIniPath()) iniSection "customSatMax" (custom.satMax as string)
        setINISetting (getIniPath()) iniSection "customValMin" (custom.valMin as string)
        setINISetting (getIniPath()) iniSection "customValMax" (custom.valMax as string)
        setINISetting (getIniPath()) iniSection "customSpread" (custom.spread as string)
        setINISetting (getIniPath()) iniSection "colorBy" (colorBy as string)
        setINISetting (getIniPath()) iniSection "useAllIfEmpty" (useAllIfEmpty as string)
        setINISetting (getIniPath()) iniSection "includeGeometry" (includeGeometry as string)
        setINISetting (getIniPath()) iniSection "includeShapes" (includeShapes as string)
        setINISetting (getIniPath()) iniSection "includeOther" (includeOther as string)
        if dialogPos != undefined do setINISetting (getIniPath()) iniSection "dialogPos" (dialogPos as string)
    ),

    fn isOnScreen pos =
    (
        local desktop = sysInfo.desktopSize
        pos.x > -200 and pos.y > -10 and pos.x < desktop.x - 60 and pos.y < desktop.y - 60
    ),

    -- viewport display color ----------------------------------------------------

    fn isObjectColorShown = (displayColor.shaded == #object and displayColor.wireframe == #object),

    fn saveDisplayColors =
    (
        setINISetting (getIniPath()) iniSection "savedShadedColor" (if savedShadedColor == undefined then "" else savedShadedColor as string)
        setINISetting (getIniPath()) iniSection "savedWireColor" (if savedWireColor == undefined then "" else savedWireColor as string)
    ),

    -- on: shaded and wireframe Display Color = object color, the previous settings are kept;
    -- off: the previous settings come back (3ds Max defaults if none were kept)
    fn showObjectColors state =
    (
        if state == true then
        (
            if not isObjectColorShown() do
            (
                savedShadedColor = displayColor.shaded
                savedWireColor = displayColor.wireframe
                saveDisplayColors()
            )
            displayColor.shaded = #object
            displayColor.wireframe = #object
        )
        else
        (
            displayColor.shaded = if (findItem displayColorChoices savedShadedColor) > 0 then savedShadedColor else #material
            displayColor.wireframe = if (findItem displayColorChoices savedWireColor) > 0 then savedWireColor else #object
            savedShadedColor = undefined
            savedWireColor = undefined
            saveDisplayColors()
        )
        redrawViews()
        #(true, if state == true then "Viewport: shaded and wireframe in object color." \
                else "Viewport: Display Color settings restored.")
    ),

    fn openDialog =
    (
        try (destroyDialog YT_RandomizeWireColor_Rollout) catch ()
        loadSettings()
        if dialogPos != undefined and isOnScreen dialogPos then
            createDialog YT_RandomizeWireColor_Rollout pos:dialogPos
        else
            createDialog YT_RandomizeWireColor_Rollout
        YT_RandomizeWireColor_Rollout.title = toolName + " v" + version
    )
)

YT_RandomizeWireColor = YT_RandomizeWireColorTool()
YT_RandomizeWireColor.buildPalettes()
YT_RandomizeWireColor.loadSettings()

rollout YT_RandomizeWireColor_Rollout "Randomize Wire Color" width:250
(
    group "Palette"
    (
        dropDownList ddlPalette "" width:222 align:#center
        imgTag imgPreview "" width:222 height:24 align:#center tooltip:"Click for another sample of this palette"
        label lblHue "Hue:" across:3 align:#left offset:[0,3]
        spinner spnHueMin "" type:#integer range:[0,255,0] fieldWidth:42 align:#right offset:[-6,2] \
            tooltip:"0..255 around the color circle; From > To wraps over red"
        spinner spnHueMax "to " type:#integer range:[0,255,255] fieldWidth:42 align:#right offset:[0,2]
        label lblSat "Saturation:" across:3 align:#left offset:[0,3]
        spinner spnSatMin "" type:#integer range:[0,255,0] fieldWidth:42 align:#right offset:[-6,2]
        spinner spnSatMax "to " type:#integer range:[0,255,255] fieldWidth:42 align:#right offset:[0,2]
        label lblVal "Value:" across:3 align:#left offset:[0,3]
        spinner spnValMin "" type:#integer range:[0,255,0] fieldWidth:42 align:#right offset:[-6,2]
        spinner spnValMax "to " type:#integer range:[0,255,255] fieldWidth:42 align:#right offset:[0,2]
        label lblSpread "Spread:" across:2 align:#left offset:[0,4]
        radioButtons rdoSpread "" labels:#("Hue", "Brightness") columns:2 align:#right offset:[0,4] \
            tooltip:"Which channel is cut into equal steps between the colors"
    )

    group "Objects"
    (
        checkBox chkGeometry "Geometry" across:2
        checkBox chkShapes "Shapes"
        checkBox chkOther "Lights, cameras, helpers"
        checkBox chkAllIfEmpty "Nothing selected: whole scene"
        label lblColorBy "One color per:" across:2 align:#left offset:[0,4]
        dropDownList ddlColorBy "" items:#("Object", "Instance", "Group", "Layer", "Material") width:118 align:#right
    )

    button btnRandomize "Randomize" width:232 height:34 offset:[0,4] \
        tooltip:"New random colors for the selection, every press (one undo step)"
    checkButton ckbObjectColors "Show object colors" width:232 height:26 offset:[0,2] \
        tooltip:"Viewport Display Color: shaded and wireframe in object color. Release to restore the previous settings"
    label lblStatus "Select objects and press Randomize." width:232 height:30 align:#left offset:[0,4]

    hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
    hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
    hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

    fn updatePreview =
    (
        imgPreview.bitmap = YT_RandomizeWireColor.makePreviewBitmap (YT_RandomizeWireColor.getActivePalette()) 222 24
    )

    -- hue does nothing while the saturation range is 0 (greys)
    fn refreshEnabled =
    (
        local hueMatters = spnSatMax.value > 0 or spnSatMin.value > 0
        lblHue.enabled = spnHueMin.enabled = spnHueMax.enabled = hueMatters
    )

    fn showPalette =
    (
        local palette = YT_RandomizeWireColor.getActivePalette()
        ddlPalette.selection = YT_RandomizeWireColor.paletteIndex
        spnHueMin.value = palette.hueMin
        spnHueMax.value = palette.hueMax
        spnSatMin.value = palette.satMin
        spnSatMax.value = palette.satMax
        spnValMin.value = palette.valMin
        spnValMax.value = palette.valMax
        rdoSpread.state = if palette.spread == #value then 2 else 1
        updatePreview()
        refreshEnabled()
    )

    -- any edit of the ranges turns the current palette into Custom
    fn takeCustomRange =
    (
        local custom = YT_RandomizeWireColor.palettes[YT_RandomizeWireColor.getCustomIndex()]
        custom.hueMin = spnHueMin.value
        custom.hueMax = spnHueMax.value
        custom.satMin = spnSatMin.value
        custom.satMax = spnSatMax.value
        custom.valMin = spnValMin.value
        custom.valMax = spnValMax.value
        custom.spread = if rdoSpread.state == 2 then #value else #hue
        YT_RandomizeWireColor.paletteIndex = YT_RandomizeWireColor.getCustomIndex()
        ddlPalette.selection = YT_RandomizeWireColor.paletteIndex
        updatePreview()
        refreshEnabled()
        YT_RandomizeWireColor.saveSettings()
    )

    fn takeObjectOptions =
    (
        YT_RandomizeWireColor.includeGeometry = chkGeometry.checked
        YT_RandomizeWireColor.includeShapes = chkShapes.checked
        YT_RandomizeWireColor.includeOther = chkOther.checked
        YT_RandomizeWireColor.useAllIfEmpty = chkAllIfEmpty.checked
        YT_RandomizeWireColor.colorBy = YT_RandomizeWireColor.colorByChoices[ddlColorBy.selection]
        YT_RandomizeWireColor.saveSettings()
    )


    on YT_RandomizeWireColor_Rollout open do
    (
        ddlPalette.items = YT_RandomizeWireColor.getPaletteNames()
        chkGeometry.checked = YT_RandomizeWireColor.includeGeometry
        chkShapes.checked = YT_RandomizeWireColor.includeShapes
        chkOther.checked = YT_RandomizeWireColor.includeOther
        chkAllIfEmpty.checked = YT_RandomizeWireColor.useAllIfEmpty
        ddlColorBy.selection = amax 1 (findItem YT_RandomizeWireColor.colorByChoices YT_RandomizeWireColor.colorBy)
        ckbObjectColors.checked = YT_RandomizeWireColor.isObjectColorShown()
        showPalette()
    )

    on YT_RandomizeWireColor_Rollout close do
    (
        YT_RandomizeWireColor.dialogPos = getDialogPos YT_RandomizeWireColor_Rollout
        YT_RandomizeWireColor.saveSettings()
    )

    on ddlPalette selected itemIndex do
    (
        YT_RandomizeWireColor.paletteIndex = itemIndex
        showPalette()
        YT_RandomizeWireColor.saveSettings()
    )

    on imgPreview click do updatePreview()

    on spnHueMin changed value do takeCustomRange()
    on spnHueMax changed value do takeCustomRange()
    on spnSatMin changed value do takeCustomRange()
    on spnSatMax changed value do takeCustomRange()
    on spnValMin changed value do takeCustomRange()
    on spnValMax changed value do takeCustomRange()
    on rdoSpread changed state do takeCustomRange()

    on chkGeometry changed state do takeObjectOptions()
    on chkShapes changed state do takeObjectOptions()
    on chkOther changed state do takeObjectOptions()
    on chkAllIfEmpty changed state do takeObjectOptions()
    on ddlColorBy selected itemIndex do takeObjectOptions()

    on btnRandomize pressed do
    (
        local outcome = try (YT_RandomizeWireColor.randomizeColors()) \
                        catch (#(false, "Unexpected error: " + getCurrentException()))
        lblStatus.text = outcome[2]
    )

    on ckbObjectColors changed state do
    (
        local outcome = try (YT_RandomizeWireColor.showObjectColors state) \
                        catch (#(false, "Unexpected error: " + getCurrentException()))
        ckbObjectColors.checked = YT_RandomizeWireColor.isObjectColorShown()
        lblStatus.text = outcome[2]
    )
)

if YT_TestMode != true and YT_RandomizeWireColor_NoDialog != true do YT_RandomizeWireColor.openDialog()
