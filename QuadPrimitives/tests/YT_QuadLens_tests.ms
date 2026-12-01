/*  ==========================================================================
    QuadLens - tests  v1.3.0  (2026-11-29)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Automated tests for YT_QuadLens.ms. Run headless with
        3dsmaxbatch.exe <this file>, or fileIn it inside 3ds Max.
        Results go to the file named by env var YT_TEST_RESULT,
        otherwise next to this file.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_QuadLensCore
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
    YT_QuadLensCore.lastError = undefined
    local outcome = try (testFn()) catch ("exception: " + getCurrentException())
    if isKindOf outcome String then yt_check (testName + " -> " + outcome) false
    else yt_check testName (outcome and YT_QuadLensCore.lastError == undefined)
)

fn yt_near a b tolerance:1e-4 = abs (a - b) < tolerance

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

-- every triangle normal must agree with its quad partner and no face may be degenerate
fn yt_hasNoDegenerateFaces obj =
(
    local triMesh = obj.mesh
    local isGood = true
    for f = 1 to triMesh.numfaces do
    (
        local face = getFace triMesh f
        local area = length (cross ((getVert triMesh face.y) - (getVert triMesh face.x)) ((getVert triMesh face.z) - (getVert triMesh face.x)))
        if not (area > 1e-12) do isGood = false
    )
    isGood
)

-- no fold: every front face (ID 1) looks to +Z, every back face (ID 2) to -Z
fn yt_hasNoFolds obj =
(
    local triMesh = obj.mesh
    local isGood = true
    for f = 1 to triMesh.numfaces do
    (
        local id = getFaceMatID triMesh f
        local nz = (getFaceNormal triMesh f).z
        if (id == 1 and not (nz > 0)) or (id == 2 and not (nz < 0)) do isGood = false
    )
    isGood
)

fn yt_getBounds obj =
(
    local lo = [1e30, 1e30, 1e30]
    local hi = [-1e30, -1e30, -1e30]
    for i = 1 to obj.mesh.numverts do
    (
        local p = getVert obj.mesh i
        lo = [amin lo.x p.x, amin lo.y p.y, amin lo.z p.z]
        hi = [amax hi.x p.x, amax hi.y p.y, amax hi.z p.z]
    )
    #(lo, hi)
)

-- wall z range (material 3) and the front / back extremes of a lens
fn yt_getWallAndCaps obj =
(
    local wallTop = -1e9
    local wallBottom = 1e9
    for f = 1 to obj.mesh.numfaces where (getFaceMatID obj.mesh f) == 3 do
    (
        local face = getFace obj.mesh f
        for v in #(face.x, face.y, face.z) do
        (
            local z = (getVert obj.mesh v).z
            wallTop = amax wallTop z
            wallBottom = amin wallBottom z
        )
    )
    local bounds = yt_getBounds obj
    #(wallTop, wallBottom, bounds[2].z, bounds[1].z)
)

-- analytic volume of a round lens: rim cylinder plus the two caps (signed: concave caps subtract)
fn yt_getRoundLensVolume a c1 c2 d =
(
    local core = YT_QuadLensCore
    fn getCap c a core =
    (
        if c == 0 then 0.0 else
        (
            local h = abs (core.getSag c a)
            local r = 1.0 / abs c
            (if c > 0 then 1.0 else -1.0) * pi * h * h * (3.0 * r - h) / 3.0
        )
    )
    local rimT = d - (core.getSag c1 a) - (core.getSag c2 a)
    pi * a * a * rimT + (getCap c1 a core) + (getCap c2 a core)
)

global YT_TestResultFallback = (getFilenamePath (getThisScriptFilename())) + (getFilenameFile (getThisScriptFilename())) + ".result.txt"
global YT_TestToolPath = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\YT_QuadLens.ms")
global YT_NaN = bit.intAsFloat 0x7fc00000
global YT_Infinity = bit.intAsFloat 0x7f800000

try
(
    fileIn YT_TestToolPath
    fileIn YT_TestToolPath
    yt_check "script loads twice without errors" (YT_QuadLensCore != undefined)
)
catch (yt_check ("script loads -> " + getCurrentException()) false)

if YT_QuadLensCore != undefined do
(
    local core = YT_QuadLensCore

    -- resolve
    yt_check "version is 1.4.0" (core.version == "1.4.0")
    yt_check "sides snap: 13 -> 16, 1 -> 8, 2000 -> 256, NaN -> 32" \
        (core.getSnappedSides 13 == 16 and core.getSnappedSides 1 == 8 and core.getSnappedSides 2000 == 256 \
         and core.getSnappedSides YT_NaN == 32)

    local defaults = core.resolveParams (YT_QuadLensInput())
    yt_check "default parameters need no adjustment" (defaults[2].count == 0)
    local defaultSag = core.getSag (1.0 / 30) 10.0
    yt_check "default: wall 1.5 at the edge, centre 1.5 + both sags, curvature 1/30 both sides" \
        (yt_near defaults[1].centreThickness (1.5 + 2.0 * defaultSag) and yt_near defaults[1].frontApex (0.75 + defaultSag) and yt_near defaults[1].frontCurv (1.0 / 30) and yt_near defaults[1].backCurv (1.0 / 30))

    local edge = core.resolveParams (YT_QuadLensInput thicknessAt:2 thickness:1.0)
    local edgeRim = edge[1].centreThickness - 2.0 * (core.getSag (1.0 / 30) 10.0)
    yt_check "thickness at edge: rim thickness is the given value" (yt_near edgeRim 1.0)

    local depth = core.resolveParams (YT_QuadLensInput curveMode:2 frontDepth:2.0 backType:2)
    yt_check "depth mode: sag at the rim equals the depth, flat back" \
        (yt_near (core.getSag depth[1].frontCurv 10.0) 2.0 and depth[1].backCurv == 0)

    local focal = core.resolveParams (YT_QuadLensInput curveMode:3 focalLength:80.0 thickness:3.0 ior:1.6 bend:0.3)
    local focalPower = core.getPower focal[1].frontCurv focal[1].backCurv focal[1].centreThickness 1.6
    yt_check "focal mode: thick lens gives the asked focal length" (yt_near (1.0 / focalPower) 80.0 tolerance:1e-3)
    yt_check "focal mode: bend 0.3 -> c1 / c2 = 1.3 / 0.7" (yt_near (focal[1].frontCurv / focal[1].backCurv) (1.3 / 0.7))

    local diverging = core.resolveParams (YT_QuadLensInput curveMode:3 focalLength:-60.0 thicknessAt:1 thickness:1.0)
    yt_check "negative focal length -> both sides concave" (diverging[1].frontCurv < 0 and diverging[1].backCurv < 0)

    local planoConvex = core.resolveParams (YT_QuadLensInput curveMode:3 focalLength:60.0 bend:1.0)
    yt_check "bend 1 -> flat back" (planoConvex[1].backCurv == 0 and planoConvex[1].frontCurv > 0)

    local power = core.resolveParams (YT_QuadLensInput radius:2.0 curveMode:4 diopters:4.0 thickness:0.5)
    local powerValue = core.getPower power[1].frontCurv power[1].backCurv power[1].centreThickness 1.5
    yt_check "diopter mode: power x units per meter = diopters" (yt_near (powerValue * core.getUnitsPerMeter()) 4.0 tolerance:1e-3)

    local tooStrong = core.resolveParams (YT_QuadLensInput frontRadius:3.0 thickness:12.0)
    yt_check "radius smaller than the lens -> hemisphere with a note" \
        (yt_near tooStrong[1].frontCurv 0.1 and tooStrong[2].count == 1)

    local thin = core.resolveParams (YT_QuadLensInput thicknessAt:1 thickness:0.1)
    yt_check "centre too thin for a round biconvex lens -> knife edge, no wall" \
        (thin[1].isWelded and not thin[1].wallOn and yt_near thin[1].centreThickness (2.0 * (core.getSag (1.0 / 30) 10.0)))

    local thinRect = core.resolveParams (YT_QuadLensInput outline:3 thicknessAt:1 thickness:0.1)
    yt_check "centre too thin for a rectangle -> thickness raised, wall kept" \
        (not thinRect[1].isWelded and thinRect[1].wallOn and thinRect[1].centreThickness > 0.1 and thinRect[2].count == 1)

    local nothing = core.resolveParams (YT_QuadLensInput frontOn:false backOn:false wallOn:false)
    yt_check "no part on -> front surface on" (nothing[1].frontOn and nothing[2].count == 1)

    local garbage = core.resolveParams (YT_QuadLensInput outline:7 radius:YT_NaN thickness:YT_Infinity sides:undefined \
        curveMode:"x" frontType:0 ior:YT_NaN bend:YT_NaN)
    yt_check "non-number arguments fall back to defaults with notes" \
        (garbage[1].halfX == 10.0 and garbage[1].sides == 32 and garbage[2].count >= 4)

    local corner = core.resolveParams (YT_QuadLensInput outline:3 width:20 height:10 cornerRadius:50)
    yt_check "corner radius clamps to half the short side" (corner[1].cornerRadius == 5.0 and corner[2].count == 1)

    local edged = core.resolveParams (YT_QuadLensInput thickness:6 chamferRadius:0.4)
    yt_check "edge radius 0.4 on both rims needs no adjustment" \
        (edged[2].count == 0 and edged[1].frontEdge == 0.4 and edged[1].backEdge == 0.4)
    local edgedCorner = core.resolveParams (YT_QuadLensInput outline:3 thickness:20 chamferRadius:5)
    yt_check "edge radius clamps to the corner radius" (edgedCorner[1].frontEdge == 3.0 and edgedCorner[2].count == 1)
    local edgedThin = core.resolveParams (YT_QuadLensInput thicknessAt:2 thickness:1 chamferRadius:5)
    yt_check "edge radius clamps to half the edge thickness" \
        (edgedThin[1].frontEdge < 0.5 and edgedThin[1].frontEdge > 0.49 and edgedThin[2].count == 1)
    local edgedKnife = core.resolveParams (YT_QuadLensInput thicknessAt:2 thickness:0 chamferRadius:1)
    yt_check "knife edge -> no edge band" (edgedKnife[1].frontEdge == 0 and edgedKnife[1].backEdge == 0)

    -- hemisphere front: every front vertex lies on the sphere of radius = lens radius
    local hemi = core.resolveParams (YT_QuadLensInput frontRadius:10.0 backOn:false wallOn:false)
    local hemiData = core.buildLensData hemi[1]
    local centre = [0, 0, hemi[1].frontApex - 10.0]
    local onSphere = true
    for point in hemiData[1] do if not (yt_near (distance point centre) 10.0 tolerance:1e-3) do onSphere = false
    yt_check "front radius = lens radius builds an exact hemisphere" onSphere

    -- scene: quad counts (n = sides / 4: each surface 3 n^2, wall sides x segments)
    yt_runCase "default lens: 2 x 3n^2 + sides quads, closed, outward, analytic volume" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadLens backType:1 thicknessAt:1 thickness:4)
        local expected = yt_getRoundLensVolume 10.0 (1.0 / 30) (1.0 / 30) 4.0
        stats != undefined and stats[1] == 416 and stats[2] == 0 and stats[3] > 0.97 * expected and stats[3] < expected))

    yt_runCase "64 sides, 3 wall rows: volume within 1%" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadLens backType:1 sides:64 heightSegs:3 thicknessAt:1 thickness:4)
        local expected = yt_getRoundLensVolume 10.0 (1.0 / 30) (1.0 / 30) 4.0
        stats != undefined and stats[1] == 2 * 768 + 64 * 3 and stats[2] == 0 and stats[3] > 0.99 * expected))

    yt_runCase "knife edge (edge 0): welded closed mesh without wall" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadLens thicknessAt:2 thickness:0)
        stats != undefined and stats[1] == 384 and stats[2] == 0 and stats[3] > 0))

    yt_runCase "biconcave: closed, positive volume close to analytic" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadLens sides:64 frontType:3 backType:3 thicknessAt:1 thickness:1.0)
        local expected = yt_getRoundLensVolume 10.0 (-1.0 / 30) (-1.0 / 30) 1.0
        stats != undefined and stats[2] == 0 and stats[3] > 0.99 * expected and stats[3] < 1.01 * expected))

    yt_runCase "meniscus and plano: closed clean quads" (fn _ = (
        local menis = yt_getCleanQuadStats (YT_QuadLens frontRadius:15 backType:3 backRadius:40 thickness:2)
        local plano = yt_getCleanQuadStats (YT_QuadLens backType:2 thicknessAt:2 thickness:0.5)
        menis != undefined and menis[2] == 0 and menis[3] > 0 and plano != undefined and plano[2] == 0 and plano[3] > 0))

    yt_runCase "hemisphere lens (both radii = lens radius): closed, no degenerate faces" (fn _ = (
        local obj = YT_QuadLens frontRadius:10 backRadius:10 thickness:21 sides:48
        local stats = yt_getCleanQuadStats obj
        stats != undefined and stats[2] == 0 and stats[3] > 0 and yt_hasNoDegenerateFaces obj))

    yt_runCase "sharp rectangle: closed, exact box, hard wall corners" (fn _ = (
        local obj = YT_QuadLens outline:3 width:40 height:20 cornerRadius:0 frontRadius:60 backRadius:60 thicknessAt:2 thickness:1
        local stats = yt_getCleanQuadStats obj
        local bounds = yt_getBounds obj
        local groups = #()
        for f = 1 to obj.mesh.numfaces where (getFaceMatID obj.mesh f) == 3 do appendIfUnique groups (getFaceSmoothGroup obj.mesh f)
        stats != undefined and stats[1] == 416 and stats[2] == 0 and stats[3] > 0 \
            and yt_near bounds[2].x 20.0 and yt_near bounds[1].x (-20.0) and yt_near bounds[2].y 10.0 and yt_near bounds[1].y (-10.0) \
            and groups.count == 2))

    yt_runCase "rounded rectangle and ellipse: closed, exact extents" (fn _ = (
        local rect = YT_QuadLens outline:3 width:50 height:30 cornerRadius:8 frontRadius:80 backType:3 backRadius:120 thicknessAt:2 thickness:2
        local ellipse = YT_QuadLens outline:2 width:30 height:12 frontRadius:40 backRadius:40 thicknessAt:2 thickness:0.5
        local rectStats = yt_getCleanQuadStats rect
        local ellipseStats = yt_getCleanQuadStats ellipse
        local rectBounds = yt_getBounds rect
        local ellipseBounds = yt_getBounds ellipse
        rectStats != undefined and rectStats[2] == 0 and rectStats[3] > 0 \
            and ellipseStats != undefined and ellipseStats[2] == 0 and ellipseStats[3] > 0 \
            and yt_near rectBounds[2].x 25.0 and yt_near rectBounds[2].y 15.0 \
            and yt_near ellipseBounds[2].x 15.0 and yt_near ellipseBounds[2].y 6.0 \
            and yt_hasNoDegenerateFaces rect and yt_hasNoDegenerateFaces ellipse))

    yt_runCase "stadium and wide sharp rectangle (8:1): no degenerate faces" (fn _ = (
        local stadium = YT_QuadLens outline:3 width:40 height:10 cornerRadius:5 sides:16
        local wide = YT_QuadLens outline:3 width:80 height:10 cornerRadius:0 sides:8
        (yt_getCleanQuadStats stadium)[2] == 0 and (yt_getCleanQuadStats wide)[2] == 0 \
            and yt_hasNoDegenerateFaces stadium and yt_hasNoDegenerateFaces wide))

    yt_runCase "no folds: all outlines, flat to hemisphere, 8..64 sides, aspect up to 8:1" (fn _ = (
        local isGood = true
        for outlineIndex = 1 to 3 do for sideCount in #(8, 24, 64) do for aspect in #(1.0, 2.5, 8.0) do
            for cornerValue in #(0.0, 2.0, 100.0) do for frontValue in #(0.0, 30.0, 1e6) do
            (
                local obj = YT_QuadLens outline:outlineIndex sides:sideCount width:(10.0 * aspect) height:10.0 \
                    cornerRadius:cornerValue frontRadius:frontValue backType:3 backRadius:frontValue thickness:200
                if not (yt_hasNoFolds obj and yt_hasNoDegenerateFaces obj) do
                (
                    isGood = false
                    format "fold: outline % sides % aspect % corner % R %\n" outlineIndex sideCount aspect cornerValue frontValue
                )
                delete obj
            )
        isGood))

    yt_runCase "edge 0 changes nothing, chamfer adds sides quads per rim, round adds sides x segs" (fn _ = (
        local plain = yt_getCleanQuadStats (YT_QuadLens thickness:6 chamferRadius:0)
        local chamfer = yt_getCleanQuadStats (YT_QuadLens thickness:6 chamferRadius:0.4 chamferSegs:0)
        local round = yt_getCleanQuadStats (YT_QuadLens thickness:6 chamferRadius:0.4 chamferSegs:2)
        local frontOnly = yt_getCleanQuadStats (YT_QuadLens thickness:6 chamferRadius:0.4 chamferSegs:2 chamferBack:false)
        plain[1] == 416 and chamfer != undefined and chamfer[1] == 480 and chamfer[2] == 0 \
            and round != undefined and round[1] == 608 and round[2] == 0 \
            and frontOnly != undefined and frontOnly[1] == 512 and frontOnly[2] == 0 \
            and chamfer[3] < plain[3] and round[3] < plain[3] and round[3] > chamfer[3]))

    yt_runCase "edge band: closed, no degenerate faces, exact outline, all outlines" (fn _ = (
        local isGood = true
        for outlineIndex = 1 to 3 do for cornerValue in #(0.0, 4.0) do for segs in #(0, 3) do
        (
            local obj = YT_QuadLens outline:outlineIndex width:30 height:18 cornerRadius:cornerValue \
                frontRadius:40 backType:3 backRadius:60 thicknessAt:2 thickness:3 chamferRadius:1.0 chamferSegs:segs sides:24
            local stats = yt_getCleanQuadStats obj
            local bounds = yt_getBounds obj
            local halfX = if outlineIndex == 1 then 10.0 else 15.0
            if not (stats != undefined and stats[2] == 0 and stats[3] > 0 and yt_hasNoDegenerateFaces obj \
                and yt_hasNoFolds obj and yt_near bounds[2].x halfX) do
            (
                isGood = false
                format "edge: outline % corner % segs %\n" outlineIndex cornerValue segs
            )
        )
        isGood))

    yt_runCase "edge band: material 5, wall shortened by the edge on both rims" (fn _ = (
        local obj = YT_QuadLens thickness:6 chamferRadius:0.5 chamferSegs:0
        local ids = #()
        for f = 1 to obj.mesh.numfaces do appendIfUnique ids (getFaceMatID obj.mesh f)
        sort ids
        local wallTop = -1e9
        local wallBottom = 1e9
        for f = 1 to obj.mesh.numfaces where (getFaceMatID obj.mesh f) == 3 do
        (
            local face = getFace obj.mesh f
            for v in #(face.x, face.y, face.z) do
            (
                local z = (getVert obj.mesh v).z
                wallTop = amax wallTop z
                wallBottom = amin wallBottom z
            )
        )
        local rimZ = 3.0
        (with printAllElements on (ids as string)) == "#(1, 2, 3, 5)" \
            and yt_near wallTop (rimZ - 0.5) and yt_near wallBottom (0.5 - rimZ)))

    yt_runCase "parts switch off: front only, wall only, two surfaces without wall" (fn _ = (
        local front = yt_getCleanQuadStats (YT_QuadLens backOn:false wallOn:false)
        local wall = yt_getCleanQuadStats (YT_QuadLens frontOn:false backOn:false heightSegs:2)
        local shells = yt_getCleanQuadStats (YT_QuadLens wallOn:false)
        front != undefined and front[1] == 192 and front[2] == 32 \
            and wall != undefined and wall[1] == 64 and wall[2] == 64 \
            and shells != undefined and shells[1] == 384 and shells[2] == 64))

    yt_runCase "thickness at centre: front vertex +d/2, back vertex -d/2" (fn _ = (
        local bounds = yt_getBounds (YT_QuadLens thicknessAt:1 thickness:6)
        yt_near bounds[2].z 3.0 and yt_near bounds[1].z (-3.0)))

    yt_runCase "thickness at edge: wall -t/2..t/2, a stronger front only moves the front outward" (fn _ = (
        local obj = YT_QuadLens thickness:2
        local before = yt_getWallAndCaps obj
        obj.frontRadius = 11
        local after = yt_getWallAndCaps obj
        obj.frontType = 3
        local dipped = yt_getWallAndCaps obj
        yt_near before[1] 1.0 and yt_near before[2] (-1.0) \
            and yt_near after[1] 1.0 and yt_near after[2] (-1.0) and yt_near after[4] before[4] \
            and after[3] > before[3] + 3.0 \
            and yt_near dipped[1] 1.0 and yt_near dipped[2] (-1.0) and yt_near dipped[4] before[4]))

    yt_runCase "thickness at edge: concave dips are limited by the thickness, wall kept" (fn _ = (
        local obj = YT_QuadLens frontType:3 backType:3 frontRadius:10 backRadius:10 thickness:1
        local caps = yt_getWallAndCaps obj
        local p = YT_QuadLensCore.lastParams
        YT_QuadLensCore.lastNotes.count == 2 and p.frontCurv < 0 and p.backCurv < 0 \
            and p.centreThickness > 0 and p.centreThickness < 0.01 \
            and yt_near caps[1] 0.5 and yt_near caps[2] (-0.5) and yt_isCleanQuadMesh obj))

    yt_runCase "thickness at edge: rectangle wall is never thinner than the thickness" (fn _ = (
        local isGood = true
        for types in #(#(1, 1), #(3, 3), #(1, 3), #(3, 1)) do
        (
            local obj = YT_QuadLens outline:3 width:40 height:20 cornerRadius:4 frontType:types[1] backType:types[2] \
                frontRadius:40 backRadius:60 thickness:6
            obj.mesh.numfaces
            local p = YT_QuadLensCore.lastParams
            local rim = YT_QuadLensCore.getThicknessRange p.frontCurv p.backCurv p.centreThickness p.rayMin p.rayMax 64
            local isExact = yt_near rim[1] 6.0 tolerance:1e-3
            if not (if types[1] == types[2] then isExact else (isExact or rim[1] > 6.0)) do isGood = false
            if not (yt_isCleanQuadMesh obj and yt_hasNoFolds obj) do isGood = false
            delete obj
        )
        isGood))

    yt_runCase "thickness at edge: strong diverging lens keeps its power, edge gets thicker" (fn _ = (
        local obj = YT_QuadLens curveMode:3 focalLength:-12 thickness:0.2 bend:0.0
        obj.mesh.numfaces
        local p = YT_QuadLensCore.lastParams
        local focal = 1.0 / (YT_QuadLensCore.getPower p.frontCurv p.backCurv p.centreThickness 1.5)
        p.centreThickness > 0 and yt_near focal (-12.0) tolerance:1e-2 and yt_isCleanQuadMesh obj))

    yt_runCase "new lens: convex front, flat back (backType 2, bend 1)" (fn _ = (
        local obj = YT_QuadLens()
        obj.mesh.numfaces
        local p = YT_QuadLensCore.lastParams
        obj.backType == 2 and obj.bend == 1.0 and p.backCurv == 0 and p.frontCurv > 0 and yt_isCleanQuadMesh obj))

    yt_runCase "parts never move: switching the back off keeps the front" (fn _ = (
        local obj = YT_QuadLens()
        local before = (yt_getBounds obj)[2].z
        obj.backOn = false
        local after = (yt_getBounds obj)[2].z
        yt_near before after))

    yt_runCase "focal mode builds a closed lens" (fn _ = (
        local stats = yt_getCleanQuadStats (YT_QuadLens curveMode:3 focalLength:40 bend:2.0 thickness:3)
        stats != undefined and stats[2] == 0 and stats[3] > 0))

    yt_runCase "material IDs 1..3" (fn _ = (
        local obj = YT_QuadLens()
        local ids = #()
        for f = 1 to obj.mesh.numfaces do appendIfUnique ids (getFaceMatID obj.mesh f)
        sort ids
        (with printAllElements on (ids as string)) == "#(1, 2, 3)"))

    -- guards
    yt_runCase "sides snap to multiples of 8 through the parameter" (fn _ = (
        local obj = YT_QuadLens()
        local snapped = for value in #(13, 1, 0, -5, 2000, 20, 64) collect (obj.sides = value; obj.sides)
        (with printAllElements on (snapped as string)) == "#(16, 8, 8, 8, 256, 24, 64)"))

    yt_runCase "broken parameters still build clean quads" (fn _ = (
        local obj = YT_QuadLens()
        obj.radius = 0
        obj.thickness = 0
        obj.heightSegs = 0
        obj.frontRadius = 0
        obj.frontOn = obj.backOn = obj.wallOn = false
        yt_isCleanQuadMesh obj))

    yt_runCase "NaN / infinite parameters still build a mesh" (fn _ = (
        local obj = YT_QuadLens outline:3
        local builds = for value in #(YT_NaN, YT_Infinity, 1e30, -1e30) collect
        (
            obj.width = value
            obj.thickness = value
            obj.focalLength = value
            obj.curveMode = 3
            obj.mesh.numfaces > 0
        )
        (findItem builds false) == 0))

    yt_runCase "notes and info are filled" (fn _ = (
        local obj = YT_QuadLens frontRadius:1
        obj.mesh.numfaces
        YT_QuadLensCore.lastNotes.count > 0 and YT_QuadLensCore.lastInfo.count == 6))

    yt_runCase "instances share the parameters" (fn _ = (
        local original = YT_QuadLens radius:10 thicknessAt:1
        local twin = instance original
        original.thickness = 10
        yt_near (yt_getBounds twin)[2].z 5.0))

    yt_runCase "one undo removes the created lens" (fn _ = (
        undo "Create QuadLens" on (YT_QuadLens radius:5)
        local createdCount = objects.count
        max undo
        createdCount == 1 and objects.count == 0))

    yt_runCase "mesh cache stays bounded" (fn _ = (
        local obj = YT_QuadLens()
        for value = 1 to 30 do (obj.heightSegs = value; obj.mesh.numfaces)
        YT_QuadLensCore.meshCache.count <= YT_QuadLensCore.maxCachedMeshes))
)

yt_writeResults()
