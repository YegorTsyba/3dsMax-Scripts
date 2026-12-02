/*  ==========================================================================
    Randomize Wire Color - tests  v3.0.0  (2026-12-02)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Loads the rwc without its window and checks palettes, color
        spreading, grouping, undo and the .ini round trip in a new scene.
        Writes PASS / FAIL lines to YT_RandomizeWireColor_tests.result.txt
        (or to the path in the YT_TEST_RESULT environment variable).
        Run in 3ds Max (Scripting > Run Script) or with 3dsmaxbatch.exe.
        The test resets the scene - do not run it in a scene you need.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_RandomizeWireColor = undefined
global YT_RandomizeWireColorTool
global YT_TestMode = true
global YT_TestLines = #()
global YT_TestFailures = 0

fn yt_check testName condition =
(
    local passed = (condition == true)
    if not passed do YT_TestFailures += 1
    append YT_TestLines ((if passed then "PASS  " else "FAIL  ") + testName)
)

fn yt_hueDistance hueA hueB =
(
    local distance = abs (hueA - hueB)
    amin distance (255.0 - distance)
)

(
    resetMaxFile #noPrompt
    local sourceDir = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\")
    local isLoaded = try (fileIn (sourceDir + "YT_RandomizeWireColor.ms"); true) catch (false)
    yt_check "rwc loads in test mode" (isLoaded and YT_RandomizeWireColor != undefined)
    local rwc = YT_RandomizeWireColor

    -- keep the user's settings: test in a copy of the ini
    local userIni = rwc.getIniPath()
    local backupIni = userIni + ".testbackup"
    local hadIni = doesFileExist userIni
    if hadIni do (deleteFile backupIni; copyFile userIni backupIni)

    -- palettes
    yt_check "11 palettes, Pastel first, Custom last" (rwc.palettes.count == 11 and (rwc.getPaletteNames())[1] == "Pastel" and (rwc.getPaletteNames())[11] == "Custom")
    yt_check "find palette by name" (rwc.findPaletteIndex "black & white" == 10 and rwc.findPaletteIndex "nope" == 0)
    yt_check "old name Classic finds Pastel" (rwc.findPaletteIndex "Classic" == 1)
    yt_check "removed palettes are gone" (rwc.findPaletteIndex "Greys" == 0 and rwc.findPaletteIndex "Cool" == 0)

    -- hsv conversion
    local red = rwc.hsvToColor 0 255 255
    local green = rwc.hsvToColor 85.333 255 255
    local grey = rwc.hsvToColor 120 0 128
    yt_check "hsv red" (red.r > 254 and red.g < 1 and red.b < 1)
    yt_check "hsv green" (green.g > 254 and green.r < 2 and green.b < 2)
    yt_check "hsv grey" (abs (grey.r - 128) < 1 and grey.r == grey.g and grey.g == grey.b)
    local sameAsMax = true
    for i = 1 to 50 do
    (
        local hueValue = random 0 255
        local mine = rwc.hsvToColor hueValue 200 220
        local maxColor = color 0 0 0
        maxColor.v = 220; maxColor.s = 200; maxColor.h = hueValue
        if (distance [mine.r, mine.g, mine.b] [maxColor.r, maxColor.g, maxColor.b]) > 3 do sameAsMax = false
    )
    yt_check "hsv matches 3ds Max color.h/.s/.v" sameAsMax

    -- spreading
    local pastel = rwc.palettes[1]
    local colors = rwc.makeColors pastel 8 shuffled:false
    local minGap = 999.0
    for i = 1 to colors.count do for j = i + 1 to colors.count do
        minGap = amin minGap (yt_hueDistance colors[i].h colors[j].h)
    yt_check "8 pastel colors" (colors.count == 8)
    yt_check ("pastel hues evenly spread, min gap " + (minGap as string)) (minGap > 28)
    yt_check "zero colors" ((rwc.makeColors pastel 0).count == 0)
    yt_check "one color" ((rwc.makeColors pastel 1).count == 1)

    local inRange = true
    for palette in rwc.palettes where palette.spread == #hue do
        for col in (rwc.makeColors palette 40) do
        (
            local hueSpan = rwc.getHueSpan palette
            local hueFromMin = mod (col.h - palette.hueMin + 255.0) 255.0
            if hueSpan < 254 and col.s > 5 and hueFromMin > hueSpan + 2 and hueFromMin < 253 do inRange = false
            if col.s < palette.satMin - 2 or col.s > palette.satMax + 2 do inRange = false
            if col.v < palette.valMin - 2 or col.v > palette.valMax + 2 do inRange = false
        )
    yt_check "hue palettes stay in their ranges (wrap included)" inRange

    local greys = rwc.makeColors rwc.palettes[rwc.findPaletteIndex "Black & White"] 5 shuffled:false
    local isGrey = true
    for col in greys do if col.r != col.g or col.g != col.b do isGrey = false
    yt_check "black & white is grey and gets lighter" (isGrey and greys[1].v < greys[5].v and greys[1].v >= 9 and greys[5].v <= 246)

    local preview = rwc.makePreviewBitmap pastel 232 26
    yt_check "preview bitmap" (preview.width == 232 and preview.height == 26)

    -- scene: 6 boxes, 2 of them instances, 1 shape, 1 helper
    local boxA = box name:"TestBoxA"
    local boxB = instance boxA name:"TestBoxB"
    local spheres = for i = 1 to 4 collect sphere name:("TestSphere" + i as string) pos:[i * 40, 0, 0]
    local circleShape = circle name:"TestCircle"
    local helperPoint = point name:"TestPoint"
    local otherLayer = LayerManager.newLayerFromName "YT_TestLayer"
    otherLayer.addNode spheres[3]
    otherLayer.addNode spheres[4]
    local testMaterial = standardMaterial name:"YT_TestMat"
    spheres[1].material = testMaterial
    spheres[2].material = testMaterial

    rwc.includeGeometry = true
    rwc.includeShapes = false
    rwc.includeOther = false
    rwc.useAllIfEmpty = true
    clearSelection()
    yt_check "nothing selected: whole scene geometry" ((rwc.collectNodes()).count == 6)
    rwc.useAllIfEmpty = false
    yt_check "nothing selected, option off: nothing" ((rwc.collectNodes()).count == 0)
    local outcome = rwc.randomizeColors()
    yt_check "empty run reports a message" (outcome[1] == false)
    select #(boxA, circleShape, helperPoint)
    yt_check "selection, geometry only" ((rwc.collectNodes()).count == 1)
    rwc.includeShapes = true
    rwc.includeOther = true
    yt_check "selection, all types" ((rwc.collectNodes()).count == 3)
    rwc.includeShapes = false
    rwc.includeOther = false

    local allGeo = #(boxA, boxB) + spheres
    rwc.colorBy = #object
    yt_check "by object: 6 groups" ((rwc.groupNodes allGeo).count == 6)
    rwc.colorBy = #instance
    yt_check "by instance: 5 groups" ((rwc.groupNodes allGeo).count == 5)
    rwc.colorBy = #layer
    yt_check "by layer: 2 groups" ((rwc.groupNodes allGeo).count == 2)
    rwc.colorBy = #material
    yt_check "by material: 2 groups" ((rwc.groupNodes allGeo).count == 2)

    rwc.colorBy = #instance
    rwc.paletteIndex = 1
    for obj in allGeo do obj.wirecolor = black
    outcome = rwc.randomizeColors nodes:allGeo
    yt_check ("randomize: " + outcome[2]) outcome[1]
    yt_check "instances share a color" (boxA.wirecolor == boxB.wirecolor)
    local allColored = true
    for obj in allGeo do if obj.wirecolor == black do allColored = false
    yt_check "all objects colored" allColored
    max undo
    local allUndone = true
    for obj in allGeo do if obj.wirecolor != black do allUndone = false
    yt_check "one undo restores the colors" allUndone

    -- seed: same seed, palette and objects = same colors
    rwc.colorBy = #object
    rwc.randomizeColors nodes:allGeo seed:42
    local firstColors = for obj in allGeo collect obj.wirecolor
    rwc.randomizeColors nodes:allGeo seed:7
    local otherColors = for obj in allGeo collect obj.wirecolor
    rwc.randomizeColors nodes:allGeo seed:42
    local againColors = for obj in allGeo collect obj.wirecolor
    yt_check "same seed gives the same colors" ((with printAllElements on firstColors as string) == (with printAllElements on againColors as string))
    yt_check "another seed gives other colors" ((with printAllElements on firstColors as string) != (with printAllElements on otherColors as string))
    yt_check "lastSeed holds the used seed" (rwc.lastSeed == 42)
    rwc.randomizeColors nodes:allGeo
    yt_check "no seed: a new seed is made" (rwc.lastSeed >= 1 and rwc.lastSeed <= rwc.maxSeed)
    outcome = rwc.randomizeColors nodes:allGeo seed:-5
    yt_check "bad seed falls back to a new one" (outcome[1] and rwc.lastSeed >= 1)

    -- keyword arguments
    outcome = rwc.randomizeColors nodes:allGeo palette:"black & white" colorBy:#instance seed:3
    yt_check "palette: and colorBy: arguments" (outcome[1] and (rwc.getActivePalette()).name == "Black & White" and rwc.colorBy == #instance)
    yt_check "black & white keeps instances together" (boxA.wirecolor == boxB.wirecolor and boxA.wirecolor.s < 1)
    outcome = rwc.randomizeColors nodes:allGeo palette:"nope" colorBy:#nonsense
    yt_check "unknown palette / colorBy keep the current ones" (outcome[1] and (rwc.getActivePalette()).name == "Black & White" and rwc.colorBy == #instance)
    yt_check "nodes: not an array is handled" ((rwc.randomizeColors nodes:123)[1] == false)
    yt_check "deleted node is skipped" (
        local doomed = box()
        delete doomed
        (rwc.randomizeColors nodes:#(doomed, boxA))[1]
    )

    -- groups: one color per outer group, nested groups included
    local groupA = group #(spheres[1], spheres[2]) name:"YT_TestGroupA"
    local groupOuter = group #(groupA, spheres[3]) name:"YT_TestGroupOuter"
    rwc.colorBy = #group
    yt_check "by group: outer group + 3 loose objects" ((rwc.groupNodes allGeo).count == 4)
    rwc.randomizeColors nodes:allGeo palette:"Pastel" seed:11
    yt_check "nested group members share a color" (spheres[1].wirecolor == spheres[3].wirecolor)
    yt_check "group heads are never colored targets" (not (rwc.isWanted groupOuter))
    rwc.colorBy = #object

    -- Show object colors: on sets both to #object, off restores what was there
    displayColor.shaded = #material
    displayColor.wireframe = #material
    rwc.savedShadedColor = undefined
    rwc.savedWireColor = undefined
    outcome = rwc.showObjectColors true
    yt_check "object colors on" (outcome[1] and rwc.isObjectColorShown())
    rwc.showObjectColors true
    yt_check "pressing on twice keeps the first saved settings" (rwc.savedShadedColor == #material and rwc.savedWireColor == #material)
    local iniTool = YT_RandomizeWireColorTool()
    iniTool.buildPalettes()
    iniTool.loadSettings()
    yt_check "saved display colors survive a restart" (iniTool.savedShadedColor == #material and iniTool.savedWireColor == #material)
    rwc.showObjectColors false
    yt_check "object colors off restores the settings" (displayColor.shaded == #material and displayColor.wireframe == #material and not rwc.isObjectColorShown())
    displayColor.shaded = #object
    displayColor.wireframe = #object
    rwc.showObjectColors false
    yt_check "off with nothing saved: Max defaults" (displayColor.shaded == #material and displayColor.wireframe == #object)

    -- ini round trip
    rwc.paletteIndex = rwc.findPaletteIndex "Ocean"
    rwc.colorBy = #layer
    rwc.includeShapes = true
    rwc.useAllIfEmpty = false
    local custom = rwc.palettes[rwc.getCustomIndex()]
    custom.hueMin = 11; custom.hueMax = 222; custom.spread = #value
    rwc.dialogPos = [123, 456]
    rwc.saveSettings()
    local fresh = YT_RandomizeWireColorTool()
    fresh.buildPalettes()
    fresh.loadSettings()
    local freshCustom = fresh.palettes[fresh.getCustomIndex()]
    yt_check "ini: palette" ((fresh.getActivePalette()).name == "Ocean")
    yt_check "ini: color by" (fresh.colorBy == #layer)
    yt_check "ini: object options" (fresh.includeShapes == true and fresh.useAllIfEmpty == false)
    yt_check "ini: custom range" (freshCustom.hueMin == 11 and freshCustom.hueMax == 222 and freshCustom.spread == #value)
    yt_check "ini: dialog position" (fresh.dialogPos == [123, 456])

    setINISetting userIni rwc.iniSection "palette" "Not a palette"
    setINISetting userIni rwc.iniSection "customHueMin" "abc"
    setINISetting userIni rwc.iniSection "customHueMax" "999"
    setINISetting userIni rwc.iniSection "colorBy" "nonsense"
    fresh = YT_RandomizeWireColorTool()
    fresh.buildPalettes()
    fresh.loadSettings()
    freshCustom = fresh.palettes[fresh.getCustomIndex()]
    yt_check "ini: broken values fall back" (fresh.paletteIndex == 1 and fresh.colorBy == #object and freshCustom.hueMin == 0 and freshCustom.hueMax == 255)

    deleteFile userIni
    if hadIni do (copyFile backupIni userIni; deleteFile backupIni)
    resetMaxFile #noPrompt
)

(
    local resultPath = systemTools.getEnvVariable "YT_TEST_RESULT"
    if resultPath == undefined or resultPath == "" do resultPath = (getFilenamePath (getThisScriptFilename())) + "YT_RandomizeWireColor_tests.result.txt"
    local resultFile = createFile resultPath
    for lineText in YT_TestLines do format "%\n" lineText to:resultFile
    format "RESULT passed=% failed=%\n" (YT_TestLines.count - YT_TestFailures) YT_TestFailures to:resultFile
    close resultFile
    for lineText in YT_TestLines do format "%\n" lineText
    format "RESULT passed=% failed=%\n" (YT_TestLines.count - YT_TestFailures) YT_TestFailures
)
