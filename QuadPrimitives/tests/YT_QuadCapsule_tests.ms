/*  ==========================================================================
    QuadCapsule - tests  v1.2.0  (2026-11-29)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Automated tests for YT_QuadCapsule.ms. Run headless with
        3dsmaxbatch.exe <this file>, or fileIn it inside 3ds Max.
        Results go to the file named by env var YT_TEST_RESULT,
        otherwise next to this file.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_QuadCapsuleCore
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
    YT_QuadCapsuleCore.lastError = undefined
    local outcome = try (testFn()) catch ("exception: " + getCurrentException())
    if isKindOf outcome String then yt_check (testName + " -> " + outcome) false
    else yt_check testName (outcome and YT_QuadCapsuleCore.lastError == undefined)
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

-- #(quad count, open edge count, signed volume) of an Editable Poly copy, or undefined if it is not clean
fn yt_getCleanQuadStats obj =
(
    local polyCopy = copy obj
    convertToPoly polyCopy
    local faceCount = polyop.getNumFaces polyCopy
    local isClean = faceCount > 0
    for f = 1 to faceCount do if (polyop.getFaceDeg polyCopy f) != 4 do isClean = false
    for i = 1 to (polyop.getNumVerts polyCopy) do
    (
        local p = polyop.getVert polyCopy i
        if not (bit.isFinite p.x and bit.isFinite p.y and bit.isFinite p.z) do isClean = false
    )
    for i = 1 to (polyop.getNumMapVerts polyCopy 1) do
    (
        local uv = polyop.getMapVert polyCopy 1 i
        if uv.x < -1e-6 or uv.x > 1 + 1e-6 or uv.y < -1e-6 or uv.y > 1 + 1e-6 do isClean = false
    )
    local openEdges = (polyop.getOpenEdges polyCopy).numberSet
    local volume = 0.0
    local triMesh = polyCopy.mesh
    for f = 1 to triMesh.numfaces do
    (
        local face = getFace triMesh f
        volume += (dot (getVert triMesh face.x) (cross (getVert triMesh face.y) (getVert triMesh face.z))) / 6.0
    )
    delete polyCopy
    if isClean then #(faceCount, openEdges, volume) else undefined
)

fn yt_isCleanQuadMesh obj = (yt_getCleanQuadStats obj) != undefined

global YT_TestResultFallback = (getFilenamePath (getThisScriptFilename())) + (getFilenameFile (getThisScriptFilename())) + ".result.txt"
global YT_TestToolPath = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\YT_QuadCapsule.ms")
global YT_NaN = bit.intAsFloat 0x7fc00000
global YT_Infinity = bit.intAsFloat 0x7f800000

try
(
    fileIn YT_TestToolPath
    fileIn YT_TestToolPath
    yt_check "script loads twice without errors" (YT_QuadCapsuleCore != undefined)
)
catch (yt_check ("script loads -> " + getCurrentException()) false)

if YT_QuadCapsuleCore != undefined do
(
    local core = YT_QuadCapsuleCore

    -- math
    yt_check "version is 1.3.0" (core.version == "1.3.0")
    yt_check "sides snap: 13 -> 16, 1 -> 8, -5 -> 8, 2000 -> 256, 20 -> 24" \
        (core.getSnappedSides 13 == 16 and core.getSnappedSides 1 == 8 and core.getSnappedSides (-5) == 8 \
         and core.getSnappedSides 2000 == 256 and core.getSnappedSides 20 == 24)
    yt_check "sides snap: NaN / undefined -> 16" (core.getSnappedSides YT_NaN == 16 and core.getSnappedSides undefined == 16)

    local defaults = core.resolveParams 1.0 2.0 16 4 true true true true true true 0.5 true 5 heightType:2
    yt_check "default parameters need no adjustment" (defaults[2].count == 0)
    local negative = core.resolveParams (-2.0) (-3.0) 16 4 true true true true true true 0.5 true 5 heightType:2
    yt_check "negative radius / height are taken by absolute value" \
        (negative[1].radius == 2.0 and negative[1].height == 3.0)
    local garbage = core.resolveParams YT_NaN YT_Infinity undefined "x" 1 0 YT_NaN true true true YT_NaN true 5 heightType:2
    yt_check "non-number arguments fall back to defaults with notes" \
        (garbage[1].radius == 1.0 and garbage[1].sides == 16 and garbage[2].count >= 3)
    local nothing = core.resolveParams 1.0 2.0 16 4 false false false false false true 0.5 true 5 heightType:2
    yt_check "no part and no half on -> middle and both halves on" \
        (nothing[1].middle and nothing[1].frontHalf and nothing[1].backHalf and nothing[2].count == 2)
    local sphere = core.resolveParams 1.0 0.0 16 4 true true true true true true 0.5 true 5 heightType:2
    yt_check "height 0 -> welded, no middle" (sphere[1].isWelded and not sphere[1].middle)
    local emptySphere = core.resolveParams 1.0 0.0 16 4 false false true true true true 0.5 true 5 heightType:2
    yt_check "height 0 with only the middle on -> both hemispheres on" \
        (emptySphere[1].hemisphereTop and emptySphere[1].hemisphereBottom and not emptySphere[1].middle)

    local data = core.buildCapsuleData defaults[1]
    local uvInside = true
    for uv in data[3] do if uv.x < 0 or uv.x > 1 or uv.y < 0 or uv.y > 1 do uvInside = false
    yt_check "default data: 4 corners per quad, UV inside 0..1" (data[2].count == 4 * data[5].count and uvInside)
    yt_check "default data: islands wall / top / bottom" ((makeUniqueArray data[5]).count == 3)

    -- scene: quad counts (n = sides / 4: hemisphere 3 n^2, wall sides x heightSegs, half-disc n^2 / 2, slice line n x heightSegs)
    yt_runCase "full capsule: 3n^2 x 2 + sides x rows quads, closed, outward" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:2 sides:16 heightSegs:4)
        stats != undefined and stats[1] == 160 and stats[2] == 0 and stats[3] > 9.5 and stats[3] < 10.48))

    yt_runCase "height 0 is a closed QuadSphere (6 n^2 quads)" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:0 sides:32)
        stats != undefined and stats[1] == 384 and stats[2] == 0 and stats[3] > 4.0))

    yt_runCase "front half with slice: closed, half the volume" (fn _ = (
        local full = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:2 sides:16)
        local half = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:2 sides:16 backHalf:false)
        half != undefined and half[1] == 112 and half[2] == 0 and yt_near (2 * half[3]) full[3]))

    yt_runCase "back half with slice: closed, half the volume" (fn _ = (
        local full = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:2 sides:16)
        local half = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:2 sides:16 frontHalf:false)
        half != undefined and half[1] == 112 and half[2] == 0 and yt_near (2 * half[3]) full[3]))

    yt_runCase "sphere half with slice (height 0, 64 sides): closed" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadCapsule heightType:2 radius:1 height:0 sides:64 frontHalf:false)
        stats != undefined and stats[1] == 1024 and stats[2] == 0))

    yt_runCase "8 sides half capsule: closed clean quads" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadCapsule sides:8 backHalf:false)
        stats != undefined and stats[1] == 40 and stats[2] == 0))

    yt_runCase "parts switch off: top dome only, open tube, split domes" (fn _ = (
        local dome = yt_getCleanQuadStats (YT_QuadCapsule sides:16 middle:false hemisphereBottom:false)
        local tube = yt_getCleanQuadStats (YT_QuadCapsule sides:16 heightSegs:4 hemisphereTop:false hemisphereBottom:false)
        local domes = yt_getCleanQuadStats (YT_QuadCapsule sides:16 middle:false backHalf:false)
        dome != undefined and dome[1] == 48 and dome[2] == 16 \
            and tube != undefined and tube[1] == 64 and tube[2] == 32 \
            and domes != undefined and domes[1] == 64 and domes[2] == 24))

    yt_runCase "pivot at the bottom pole, top at height + 2 radius" (fn _ = (
        local obj = YT_QuadCapsule heightType:2 radius:5 height:12
        local minZ = 1e9
        local maxZ = -1e9
        for i = 1 to obj.mesh.numverts do (local z = (getVert obj.mesh i).z; minZ = amin minZ z; maxZ = amax maxZ z)
        yt_near minZ 0.0 and yt_near maxZ 22.0))

    yt_runCase "slice face is flat at y = 0" (fn _ = (
        local obj = YT_QuadCapsule heightType:2 radius:3 height:5 backHalf:false
        local maxY = -1e9
        for i = 1 to obj.mesh.numverts do maxY = amax maxY (getVert obj.mesh i).y
        yt_near maxY 0.0))

    yt_runCase "material IDs 1..4 on a sliced capsule" (fn _ = (
        local obj = YT_QuadCapsule backHalf:false
        local ids = #()
        for f = 1 to obj.mesh.numfaces do appendIfUnique ids (getFaceMatID obj.mesh f)
        sort ids
        (with printAllElements on (ids as string)) == "#(1, 2, 3, 4)"))

    yt_runCase "pivot 1..5: bottom, centre, top, top dome centre, bottom dome centre" (fn _ = (
        local obj = YT_QuadCapsule heightType:2 radius:5 height:12
        local expectedMin = #(0.0, -11.0, -22.0, -17.0, -5.0)
        local isRight = true
        for index = 1 to 5 do
        (
            obj.pivotMode = index
            local minZ = 1e9
            local maxZ = -1e9
            for i = 1 to obj.mesh.numverts do (local z = (getVert obj.mesh i).z; minZ = amin minZ z; maxZ = amax maxZ z)
            if not (yt_near minZ expectedMin[index] and yt_near maxZ (expectedMin[index] + 22.0)) do isRight = false
        )
        isRight))

    yt_runCase "pivot ends and centre follow the built parts" (fn _ = (
        -- no bottom hemisphere: bottom end = bottom of the wall; top dome only: centre = middle of the dome
        local tube = YT_QuadCapsule heightType:2 radius:5 height:12 hemisphereBottom:false pivotMode:1
        local dome = YT_QuadCapsule heightType:2 radius:5 height:12 middle:false hemisphereBottom:false pivotMode:2
        local tubeMin = 1e9
        for i = 1 to tube.mesh.numverts do tubeMin = amin tubeMin (getVert tube.mesh i).z
        local domeMin = 1e9
        local domeMax = -1e9
        for i = 1 to dome.mesh.numverts do (local z = (getVert dome.mesh i).z; domeMin = amin domeMin z; domeMax = amax domeMax z)
        yt_near tubeMin 0.0 and yt_near domeMin -2.5 and yt_near domeMax 2.5))

    yt_runCase "overall height (default): bbox height = height, domes included" (fn _ = (
        local obj = YT_QuadCapsule radius:7.5 height:100
        local top = YT_QuadCapsule radius:7.5 height:100 hemisphereBottom:false
        local small = YT_QuadCapsule radius:5 height:4
        yt_near (obj.max.z - obj.min.z) 100.0 and yt_near (top.max.z - top.min.z) 100.0 \
            and yt_near (small.max.z - small.min.z) 10.0 and (findString (YT_QuadCapsuleCore.lastNotes as string) "height < domes") != undefined))

    yt_runCase "heightType 2: height between the dome centres" (fn _ = (
        local obj = YT_QuadCapsule radius:7.5 height:100 heightType:2
        yt_near (obj.max.z - obj.min.z) 115.0))

    yt_runCase "support loops on a closed half: closed all-quad mesh, more quads" (fn _ = (
        local plain = yt_getCleanQuadStats (YT_QuadCapsule radius:10 height:40 sides:16 heightSegs:3 backHalf:false)
        local looped = yt_getCleanQuadStats (YT_QuadCapsule radius:10 height:40 sides:16 heightSegs:3 backHalf:false supportLoops:true loopInset:0.3)
        local back = yt_getCleanQuadStats (YT_QuadCapsule radius:10 height:0 sides:32 frontHalf:false supportLoops:true loopInset:0.3)
        plain != undefined and looped != undefined and back != undefined \
            and looped[1] > plain[1] and looped[2] == 0 and back[2] == 0))

    yt_runCase "support loops: off on a full capsule, inset reduced when too big" (fn _ = (
        local full = YT_QuadCapsule radius:10 height:40 supportLoops:true loopInset:0.3
        full.mesh.numfaces
        local fullNotes = YT_QuadCapsuleCore.lastNotes.count
        local big = YT_QuadCapsule radius:10 height:40 backHalf:false supportLoops:true loopInset:50
        big.mesh.numfaces
        local bigNotes = YT_QuadCapsuleCore.lastNotes
        fullNotes == 1 and bigNotes.count == 1 and (findString bigNotes[1] "no room") != undefined))

    yt_runCase "pivot out of range is clamped" (fn _ = (
        local obj = YT_QuadCapsule()
        obj.pivotMode = 9
        obj.mesh.numfaces
        YT_QuadCapsuleCore.lastNotes.count > 0 and yt_isCleanQuadMesh obj))

    -- guards
    yt_runCase "sides snap to multiples of 8 through the parameter" (fn _ = (
        local obj = YT_QuadCapsule()
        local snapped = for value in #(13, 1, 0, -5, 2000, 20, 64) collect (obj.sides = value; obj.sides)
        (with printAllElements on (snapped as string)) == "#(16, 8, 8, 8, 256, 24, 64)"))

    yt_runCase "broken parameters still build clean quads" (fn _ = (
        local obj = YT_QuadCapsule()
        obj.radius = 0
        obj.height = -1e-9
        obj.heightSegs = 0
        obj.frontHalf = false
        obj.backHalf = false
        yt_isCleanQuadMesh obj))

    yt_runCase "NaN / infinite parameters still build a mesh" (fn _ = (
        local obj = YT_QuadCapsule backHalf:false
        local builds = for value in #(YT_NaN, YT_Infinity, 1e30) collect
        (
            obj.radius = value
            obj.height = value
            obj.uvBalance = value
            obj.mesh.numfaces > 0
        )
        (findItem builds false) == 0))

    yt_runCase "notes list what was adjusted" (fn _ = (
        local obj = YT_QuadCapsule hemisphereTop:false hemisphereBottom:false middle:false
        obj.mesh.numfaces
        YT_QuadCapsuleCore.lastNotes.count > 0))

    yt_runCase "instances share the parameters" (fn _ = (
        local original = YT_QuadCapsule heightType:2 radius:10 height:10
        local twin = instance original
        original.height = 40
        local maxZ = -1e9
        for i = 1 to twin.mesh.numverts do maxZ = amax maxZ (getVert twin.mesh i).z
        yt_near maxZ 60.0))

    yt_runCase "one undo removes the created capsule" (fn _ = (
        undo "Create QuadCapsule" on (YT_QuadCapsule radius:5)
        local createdCount = objects.count
        max undo
        createdCount == 1 and objects.count == 0))

    yt_runCase "one undo restores a part switch" (fn _ = (
        local obj = YT_QuadCapsule()
        undo "Middle" on (obj.middle = false)
        max undo
        obj.middle == true))

    yt_runCase "mesh cache stays bounded" (fn _ = (
        local obj = YT_QuadCapsule()
        for value = 1 to 30 do (obj.heightSegs = value; obj.mesh.numfaces)
        YT_QuadCapsuleCore.meshCache.count <= YT_QuadCapsuleCore.maxCachedMeshes))
)

yt_writeResults()
