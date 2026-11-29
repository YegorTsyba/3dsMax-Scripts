/*  ==========================================================================
    QuadSphere - tests  v1.0.0  (2026-11-24)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Automated tests for YT_QuadSphere.ms. Run headless with
        run_max_tests.ps1 <this file>, or fileIn it inside 3ds Max.
        Results go to the file named by env var YT_TEST_RESULT,
        otherwise next to this file. Geometry against the Python
        generator: run_reference_test.py.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_QuadSphereCore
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
    YT_QuadSphereCore.lastError = undefined
    local outcome = try (testFn()) catch ("exception: " + getCurrentException())
    if isKindOf outcome String then yt_check (testName + " -> " + outcome) false
    else yt_check testName (outcome and YT_QuadSphereCore.lastError == undefined)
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

fn yt_isCleanQuadMesh obj expectedQuads =
(
    local polyCopy = copy obj
    convertToPoly polyCopy
    local faceCount = polyop.getNumFaces polyCopy
    local allQuads = true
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
    allQuads and allFinite and uvInside and faceCount == expectedQuads
)

global YT_TestResultFallback = (getFilenamePath (getThisScriptFilename())) + (getFilenameFile (getThisScriptFilename())) + ".result.txt"
global YT_TestToolPath = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\YT_QuadSphere.ms")
global YT_NaN = bit.intAsFloat 0x7fc00000
global YT_Infinity = bit.intAsFloat 0x7f800000

try
(
    fileIn YT_TestToolPath
    fileIn YT_TestToolPath
    yt_check "script loads twice without errors" (YT_QuadSphereCore != undefined)
)
catch (yt_check ("script loads -> " + getCurrentException()) false)

if YT_QuadSphereCore != undefined do
(
    local core = YT_QuadSphereCore

    -- math
    yt_check "version is 1.0.0" (core.version == "1.0.0")
    yt_check "getSign (-5) / 0 / 3" (core.getSign (-5) == -1 and core.getSign 0 == 0 and core.getSign 3 == 1)
    yt_check "bilinear corner s=1 t=1 is c11" ((core.getBilinearPoint [0, 0] [1, 0] [2, 3] [0, 1] 1.0 1.0) == [2, 3])
    yt_check "bilinear centre of unit square" ((core.getBilinearPoint [0, 0] [1, 0] [1, 1] [0, 1] 0.5 0.5) == [0.5, 0.5])
    yt_check "even segments: 7 -> 8, 1 -> 2, -3 -> 2, 999 -> 64" \
        (core.getEvenSegments 7 == 8 and core.getEvenSegments 1 == 2 and core.getEvenSegments (-3) == 2 and core.getEvenSegments 999 == 64)
    yt_check "even segments: NaN / undefined / string -> default 8" \
        (core.getEvenSegments YT_NaN == 8 and core.getEvenSegments undefined == 8 and core.getEvenSegments "12" == 8)
    yt_check "safe radius: 0 -> min, -5 -> 5, NaN -> 1, inf -> 1, 1e20 -> 1e9" \
        (core.getSafeRadius 0 == core.minRadius and core.getSafeRadius (-5) == 5 and core.getSafeRadius YT_NaN == 1.0 \
         and core.getSafeRadius YT_Infinity == 1.0 and core.getSafeRadius 1e20 == 1e9)
    yt_check "safe balance: -3 -> 0, 7 -> 1, NaN -> 0.5" \
        (core.getSafeBalance (-3) == 0.0 and core.getSafeBalance 7 == 1.0 and core.getSafeBalance YT_NaN == 0.5)

    for segmentCount in #(2, 8) do for isHemisphere in #(false, true) do
    (
        local data = core.buildSphereData segmentCount isHemisphere 0.5
        local expectedQuads = (if isHemisphere then 3 else 6) * segmentCount * segmentCount
        local onSphere = true
        for p in data[1] do if not yt_near (length p) 1.0 do onSphere = false
        local uvInside = true
        for uv in data[3] do if uv.x < 0 or uv.x > 1 or uv.y < 0 or uv.y > 1 do uvInside = false
        local label = "data n=" + (segmentCount as string) + (if isHemisphere then " hemisphere" else " sphere")
        yt_check (label + ": quad count") (data[2].count == 4 * expectedQuads and data[4].count == data[2].count)
        yt_check (label + ": points on the unit sphere") onSphere
        yt_check (label + ": UV inside 0..1") uvInside
        if not isHemisphere do
            yt_check (label + ": closed surface, V = 6n^2 + 2") (data[1].count == 6 * segmentCount * segmentCount + 2)
    )

    -- scene
    yt_runCase "default object converts to clean quads" (fn _ = (
        yt_isCleanQuadMesh (YT_QuadSphere()) (6 * 8 * 8)))

    yt_runCase "hemisphere n=16 converts to clean quads" (fn _ = (
        yt_isCleanQuadMesh (YT_QuadSphere radius:30 segments:16 hemisphere:true) (3 * 16 * 16)))

    yt_runCase "radius 25 puts every vertex at distance 25" (fn _ = (
        local obj = YT_QuadSphere radius:25 segments:4
        local allOnRadius = true
        for i = 1 to obj.mesh.numverts do if not yt_near (length (getVert obj.mesh i)) 25.0 do allOnRadius = false
        allOnRadius))

    -- guards
    yt_runCase "segments snap to even 2..64 through the parameter" (fn _ = (
        local obj = YT_QuadSphere()
        local snapped = for value in #(5, 1, 0, -3, 999, 7, 64) collect (obj.segments = value; obj.segments)
        (with printAllElements on (snapped as string)) == "#(6, 2, 2, 2, 64, 8, 64)"))

    yt_runCase "radius 0 / negative / NaN / huge still build a mesh" (fn _ = (
        local obj = YT_QuadSphere segments:4
        local builds = for value in #(0.0, -10.0, YT_NaN, YT_Infinity, 1e30) collect (obj.radius = value; obj.mesh.numfaces > 0)
        (findItem builds false) == 0))

    yt_runCase "uvBalance -5 / 5 / NaN still builds clean quads" (fn _ = (
        local obj = YT_QuadSphere segments:4
        local results = for value in #(-5.0, 5.0, YT_NaN) collect (obj.uvBalance = value; yt_isCleanQuadMesh obj (6 * 16))
        (findItem results false) == 0))

    yt_runCase "instances share the parameters" (fn _ = (
        local original = YT_QuadSphere radius:10 segments:4
        local twin = instance original
        original.radius = 20
        yt_near (length (getVert twin.mesh 1)) 20.0))

    yt_runCase "one undo removes the created sphere" (fn _ = (
        undo "Create QuadSphere" on (YT_QuadSphere radius:5)
        local createdCount = objects.count
        max undo
        createdCount == 1 and objects.count == 0))

    yt_runCase "one undo restores the radius" (fn _ = (
        local obj = YT_QuadSphere radius:5
        undo "Radius" on (obj.radius = 50)
        max undo
        yt_near obj.radius 5.0))

    yt_runCase "mesh cache stays bounded" (fn _ = (
        local obj = YT_QuadSphere()
        for value = 2 to 40 by 2 do (obj.segments = value; obj.mesh.numfaces)
        YT_QuadSphereCore.meshCache.count <= YT_QuadSphereCore.maxCachedMeshes))
)

yt_writeResults()
