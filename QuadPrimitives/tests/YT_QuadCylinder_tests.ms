/*  ==========================================================================
    QuadCylinder - tests  v1.1.0  (2026-11-29)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Automated tests for YT_QuadCylinder.ms. Run headless with
        run_max_tests.ps1 <this file>, or fileIn it inside 3ds Max.
        Results go to the file named by env var YT_TEST_RESULT,
        otherwise next to this file. Geometry against the Python
        generator: run_reference_test.py.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_QuadCylinderCore
global YT_TestMode = true
global YT_TestLines = #()
global YT_TestFailures = 0

fn yt_check testName condition =
(
    local passed = (condition == true)
    if not passed do YT_TestFailures += 1
    append YT_TestLines ((if passed then "PASS  " else "FAIL  ") + testName)
)

fn yt_runCase testName testFn =
(
    resetMaxFile #noPrompt
    animButtonState = false
    sliderTime = 0
    YT_QuadCylinderCore.lastError = undefined
    local outcome = try (testFn()) catch ("exception: " + getCurrentException())
    if isKindOf outcome String then yt_check (testName + " -> " + outcome) false
    else yt_check testName (outcome and YT_QuadCylinderCore.lastError == undefined)
)

fn yt_near a b = abs (a - b) < 1e-4

fn yt_writeResults =
(
    local resultPath = systemTools.getEnvVariable "YT_TEST_RESULT"
    if resultPath == undefined or resultPath == "" do resultPath = YT_TestResultFallback
    local resultFile = createFile resultPath
    for line in YT_TestLines do format "%\n" line to:resultFile
    format "RESULT passed=% failed=%\n" (YT_TestLines.count - YT_TestFailures) YT_TestFailures to:resultFile
    close resultFile
)

fn yt_isCleanQuadMesh obj =
(
    local polyCopy = copy obj
    convertToPoly polyCopy
    local faceCount = polyop.getNumFaces polyCopy
    local allQuads = faceCount > 0
    for f = 1 to faceCount do if (polyop.getFaceDeg polyCopy f) != 4 do allQuads = false
    local allFinite = true
    for i = 1 to (polyop.getNumVerts polyCopy) do
    (
        local p = polyop.getVert polyCopy i
        if not (bit.isFinite p.x and bit.isFinite p.y and bit.isFinite p.z) do allFinite = false
    )
    local uvInside = true
    for i = 1 to (polyop.getNumMapVerts polyCopy 1) do
    (
        local uv = polyop.getMapVert polyCopy 1 i
        if uv.x < -1e-6 or uv.x > 1 + 1e-6 or uv.y < -1e-6 or uv.y > 1 + 1e-6 do uvInside = false
    )
    delete polyCopy
    allQuads and allFinite and uvInside
)

global YT_TestResultFallback = (getFilenamePath (getThisScriptFilename())) + (getFilenameFile (getThisScriptFilename())) + ".result.txt"
global YT_TestToolPath = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\YT_QuadCylinder.ms")
global YT_NaN = bit.intAsFloat 0x7fc00000
global YT_Infinity = bit.intAsFloat 0x7f800000

try
(
    fileIn YT_TestToolPath
    fileIn YT_TestToolPath
    yt_check "script loads twice without errors" (YT_QuadCylinderCore != undefined)
)
catch (yt_check ("script loads -> " + getCurrentException()) false)

if YT_QuadCylinderCore != undefined do
(
    local core = YT_QuadCylinderCore

    -- math
    yt_check "version is 1.2.0" (core.version == "1.2.0")
    yt_check "sides snap: 13 -> 16, 1 -> 8, -5 -> 8, 2000 -> 1024, 20 -> 24" \
        (core.getSnappedSides 13 == 16 and core.getSnappedSides 1 == 8 and core.getSnappedSides (-5) == 8 \
         and core.getSnappedSides 2000 == 1024 and core.getSnappedSides 20 == 24)
    yt_check "sides snap: NaN / undefined -> 16" (core.getSnappedSides YT_NaN == 16 and core.getSnappedSides undefined == 16)

    local defaults = core.resolveParams 1.0 2.0 16 4 true true 0.2 false 0.1 3 false false
    yt_check "default parameters need no adjustment" (defaults[2].count == 0)
    local hugeChamfer = core.resolveParams 1.0 2.0 16 4 true true 0.2 false 50.0 3 true true
    yt_check "huge chamfer is reduced to fit radius and height" \
        (hugeChamfer[1].chamferRadius < 1.0 and 2 * hugeChamfer[1].chamferRadius < 2.0 and hugeChamfer[2].count > 0)
    local negative = core.resolveParams (-2.0) (-3.0) 16 4 true true (-0.5) false 0.1 3 false false
    yt_check "negative radius / height / inset are taken by absolute value" \
        (negative[1].radius == 2.0 and negative[1].height == 3.0 and negative[1].inset == 0.5)
    local garbage = core.resolveParams YT_NaN YT_Infinity undefined "x" 1 0 YT_NaN true YT_NaN 0 true true
    yt_check "non-number arguments fall back to defaults with notes" \
        (garbage[1].radius == 1.0 and garbage[1].sides == 16 and garbage[2].count >= 4)
    local chamferNoCap = core.resolveParams 1.0 2.0 16 4 false true 0.2 false 0.1 3 true false
    yt_check "top chamfer without top cap is switched off" (chamferNoCap[1].chamferTop == false)

    local profileData = core.buildProfile (core.resolveParams 1.0 2.0 16 4 true true 0.2 false 0.25 2 true true)[1]
    local levels = profileData[1]
    yt_check "fillet profile: 4 wall + 2 x 3 fillet levels, ends at r - chamfer" \
        (levels.count == 11 and yt_near levels[1].x 0.75 and yt_near levels[1].y 0.0 \
         and yt_near levels[levels.count].x 0.75 and yt_near levels[levels.count].y 2.0)

    local data = core.buildCylinderData (core.resolveParams 1.0 2.0 16 4 true true 0.2 false 0.1 3 false false)[1]
    local uvInside = true
    for uv in data[3] do if uv.x < 0 or uv.x > 1 or uv.y < 0 or uv.y > 1 do uvInside = false
    yt_check "default data: 4 corners per quad, UV inside 0..1" (data[2].count == 4 * data[5].count and uvInside)
    yt_check "default data: islands wall / top / bottom" ((makeUniqueArray data[5]).count == 3)

    -- scene
    yt_runCase "default object converts to clean quads" (fn _ = (
        yt_isCleanQuadMesh (YT_QuadCylinder())))

    yt_runCase "semi-cylinder with fillets and inset converts to clean quads" (fn _ = (
        yt_isCleanQuadMesh (YT_QuadCylinder radius:10 height:30 sides:32 semi:true chamferTop:true chamferBottom:true chamferRadius:2 capInset:2)))

    yt_runCase "semi-cylinder slice loops: clean quads with chamfers, inset and without caps" (fn _ = (
        (yt_isCleanQuadMesh (YT_QuadCylinder radius:10 height:30 sides:24 semi:true supportLoops:true loopInset:0.3)) \
            and (yt_isCleanQuadMesh (YT_QuadCylinder radius:10 height:30 sides:24 semi:true chamferTop:true chamferBottom:true \
                chamferRadius:1.5 chamferSegs:3 capInset:1 supportLoops:true loopInset:0.3)) \
            and (yt_isCleanQuadMesh (YT_QuadCylinder radius:10 height:30 sides:24 semi:true capTop:false capBottom:false \
                supportLoops:true loopInset:0.3))))

    yt_runCase "semi-cylinder slice loops: loop plane at y = -inset, too big an inset is reduced" (fn _ = (
        local obj = YT_QuadCylinder radius:10 height:30 sides:24 semi:true supportLoops:true loopInset:0.3
        local hasPlane = false
        for i = 1 to obj.mesh.numverts do if yt_near (getVert obj.mesh i).y -0.3 do hasPlane = true
        local big = YT_QuadCylinder radius:10 height:30 semi:true supportLoops:true loopInset:20
        big.mesh.numfaces
        local isReduced = (findString (YT_QuadCylinderCore.lastNotes as string) "along the slice") != undefined
        hasPlane and isReduced))

    yt_runCase "chamfer radius does not switch the cap inset ring (stable cap topology)" (fn _ = (
        local a = YT_QuadCylinder radius:25.6444 height:46.5506 capInset:0.2 chamferTop:true chamferRadius:5.6 chamferSegs:3
        local b = YT_QuadCylinder radius:25.6444 height:46.5506 capInset:0.2 chamferTop:true chamferRadius:5.7 chamferSegs:3
        local isDropped = (findString (YT_QuadCylinderCore.lastNotes as string) "cap inset too small") != undefined
        a.mesh.numfaces == b.mesh.numfaces and isDropped))

    yt_runCase "open tube converts to clean quads" (fn _ = (
        yt_isCleanQuadMesh (YT_QuadCylinder capTop:false capBottom:false)))

    yt_runCase "pivot at the bottom, height along +Z" (fn _ = (
        local obj = YT_QuadCylinder radius:5 height:12
        local meshBox = obj.mesh
        local minZ = 1e9
        local maxZ = -1e9
        for i = 1 to meshBox.numverts do (local z = (getVert meshBox i).z; minZ = amin minZ z; maxZ = amax maxZ z)
        yt_near minZ 0.0 and yt_near maxZ 12.0))

    yt_runCase "material IDs 1..4 on the semi-cylinder" (fn _ = (
        local obj = YT_QuadCylinder semi:true
        local ids = #()
        for f = 1 to obj.mesh.numfaces do appendIfUnique ids (getFaceMatID obj.mesh f)
        sort ids
        (with printAllElements on (ids as string)) == "#(1, 2, 3, 4)"))

    -- guards
    yt_runCase "sides snap to multiples of 8 through the parameter" (fn _ = (
        local obj = YT_QuadCylinder()
        local snapped = for value in #(13, 1, 0, -5, 2000, 20, 64) collect (obj.sides = value; obj.sides)
        (with printAllElements on (snapped as string)) == "#(16, 8, 8, 8, 1024, 24, 64)"))

    yt_runCase "broken parameters still build clean quads" (fn _ = (
        local obj = YT_QuadCylinder()
        obj.radius = 0
        obj.height = 0
        obj.chamferTop = true
        obj.chamferRadius = 1e6
        obj.capInset = -5
        yt_isCleanQuadMesh obj))

    yt_runCase "NaN / infinite parameters still build a mesh" (fn _ = (
        local obj = YT_QuadCylinder chamferTop:true
        local builds = for value in #(YT_NaN, YT_Infinity, 1e30) collect
        (
            obj.radius = value
            obj.height = value
            obj.chamferRadius = value
            obj.capInset = value
            obj.mesh.numfaces > 0
        )
        (findItem builds false) == 0))

    yt_runCase "notes list what was adjusted" (fn _ = (
        local obj = YT_QuadCylinder radius:1 height:2 chamferTop:true chamferRadius:50
        obj.mesh.numfaces
        YT_QuadCylinderCore.lastNotes.count > 0))

    yt_runCase "instances share the parameters" (fn _ = (
        local original = YT_QuadCylinder radius:10 height:10
        local twin = instance original
        original.height = 40
        local maxZ = -1e9
        for i = 1 to twin.mesh.numverts do maxZ = amax maxZ (getVert twin.mesh i).z
        yt_near maxZ 40.0))

    yt_runCase "one undo removes the created cylinder" (fn _ = (
        undo "Create QuadCylinder" on (YT_QuadCylinder radius:5)
        local createdCount = objects.count
        max undo
        createdCount == 1 and objects.count == 0))

    yt_runCase "one undo restores the height" (fn _ = (
        local obj = YT_QuadCylinder height:5
        undo "Height" on (obj.height = 50)
        max undo
        yt_near obj.height 5.0))

    yt_runCase "mesh cache stays bounded" (fn _ = (
        local obj = YT_QuadCylinder()
        for value = 1 to 30 do (obj.heightSegs = value; obj.mesh.numfaces)
        YT_QuadCylinderCore.meshCache.count <= YT_QuadCylinderCore.maxCachedMeshes))
)

yt_writeResults()
