/*  ==========================================================================
    QuadSphere  v1.0.0  (2026-11-24)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad sphere (spherified cube) or hemisphere
        with clean UVs filling the whole 0..1 square, no relaxation - every UV
        is computed by formula from the 8 octant patches. Convert to Editable
        Poly gives pure quads. Full sphere: 6*n^2 quads, UV cross seam at the
        back (+Y). Hemisphere: open equator, UV without seams.
        UV balance: 0 = straight grid lines, 1 = even texel density.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools >
        QuadSphere: click the centre, drag the radius.
        To have it on every start, copy the file to
        %LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\
        From a script: YT_QuadSphere radius:50 segments:8 hemisphere:true

    Compatibility: 3ds Max 2024 and newer

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        Free for personal and commercial use.
        Do not sell, re-upload or redistribute this script, modified or not,
        without written permission of the author - share a link to the
        author's page instead.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
        OR IMPLIED. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY CLAIM,
        DAMAGES, DATA LOSS OR OTHER LIABILITY ARISING FROM THE USE OF THIS
        SCRIPT. USE AT YOUR OWN RISK AND SAVE YOUR SCENE BEFORE USING IT.
    ========================================================================== */

global YT_QuadSphereCore

struct YT_QuadSphereTool
(
    toolName = "QuadSphere",
    version = "1.0.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    maxSegments = 64,
    defaultSegments = 8,
    minRadius = 1e-4,
    maxAbsValue = 1e9,
    hemisphereKiteSize = 0.6,
    fullSphereKiteCentre = 0.42,
    maxCachedMeshes = 12,
    meshCache = undefined,
    lastError = undefined,

    -- guards ----------------------------------------------------------------

    fn isFiniteNumber value =
    (
        (isKindOf value Number) and (bit.isFinite (value as float))
    ),

    fn getEvenSegments value =
    (
        local count = if isFiniteNumber value then (amin maxAbsValue (amax (-maxAbsValue) value)) as integer else defaultSegments
        count = amin maxSegments (amax 2 count)
        if (mod count 2) != 0 do count += 1
        count
    ),

    fn getSafeRadius value =
    (
        if isFiniteNumber value then amin maxAbsValue (amax minRadius (abs value)) else 1.0
    ),

    fn getSafeBalance value =
    (
        local balance = if isFiniteNumber value then amin 1.0 (amax 0.0 value) else 0.5
        (floor (balance * 1000.0 + 0.5)) / 1000.0
    ),

    -- math ------------------------------------------------------------------

    fn getSign x = (if x > 0 then 1 else if x < 0 then -1 else 0),

    fn getBilinearPoint c00 c10 c11 c01 s t =
    (
        local bottomPoint = c00 + (c10 - c00) * s
        local topPoint = c01 + (c11 - c01) * s
        bottomPoint + (topPoint - bottomPoint) * t
    ),

    -- UV in -1..1 of one face corner: lattice point i j k, unit position, octant signs (for zero coordinates)
    fn getCornerUV i j k unitPos signX signY signZ half isHemisphere balance =
    (
        local ai = abs i
        local aj = abs j
        local ak = abs k
        local gx = if i != 0 then getSign i else signX
        local gy = if j != 0 then getSign j else signY
        local gz = if k != 0 then getSign k else signZ
        local halfF = half as float
        if isHemisphere then
        (
            -- octant quarter of the square: pole (0,0), X (1,0), corner (1,1), Y (0,1)
            local c = hemisphereKiteSize
            local kiteUV = if ak == half then getBilinearPoint [0, 0] [c, 0] [c, c] [0, c] (ai / halfF) (aj / halfF)
                else if ai == half then getBilinearPoint [c, 0] [1, 0] [1, 1] [c, c] (1 - ak / halfF) (aj / halfF)
                else getBilinearPoint [0, c] [c, c] [1, 1] [0, 1] (ai / halfF) (1 - ak / halfF)
            -- Lambert equal-area radius, angle around the pole -> proportion along the square side
            local rho = sqrt (amax 0.0 (1.0 - unitPos.z))
            local ax = abs unitPos.x
            local ay = abs unitPos.y
            local areaUV = if ax >= ay then
                [rho, if ax > 0 then rho * (atan2 ay ax) / 45.0 else 0.0]
            else
                [rho * (atan2 ax ay) / 45.0, rho]
            local blended = kiteUV * (1.0 - balance) + areaUV * balance
            [gx * blended.x, gy * blended.y]
        )
        else
        (
            -- octant triangle of the diamond: Y pole (0,0), X (1,0), Z (0,1), centre (g,g)
            local g = fullSphereKiteCentre
            local kiteUV = if aj == half then getBilinearPoint [0, 0] [0.5, 0] [g, g] [0, 0.5] (ai / halfF) (ak / halfF)
                else if ai == half then getBilinearPoint [1, 0] [0.5, 0.5] [g, g] [0.5, 0] (ak / halfF) (aj / halfF)
                else getBilinearPoint [0, 1] [0, 0.5] [g, g] [0.5, 0.5] (aj / halfF) (ai / halfF)
            -- octahedral equal area: radius from the nearest Y pole, angle around it -> proportion
            local r = sqrt (amax 0.0 (1.0 - abs unitPos.y))
            local ax = abs unitPos.x
            local az = abs unitPos.z
            local alongSide = if ax > 0 or az > 0 then (atan2 az ax) / 90.0 * r else 0.0
            local blended = kiteUV * (1.0 - balance) + [r - alongSide, alongSide] * balance
            local u = gx * blended.x
            local v = gz * blended.y
            if j > 0 do
            (
                -- back half (+Y) folds into the corner triangles
                local foldedU = gx * (1.0 - abs v)
                local foldedV = gz * (1.0 - abs u)
                u = foldedU
                v = foldedV
            )
            [u, v]
        )
    ),

    fn buildOctantQuads half =
    (
        local faceAxes = #(#(2, 3), #(3, 1), #(1, 2))
        local cornerStepU = #(0, 1, 1, 0)
        local cornerStepV = #(0, 0, 1, 1)
        local octantQuads = #()
        for axis = 1 to 3 do
        (
            local axisU = faceAxes[axis][1]
            local axisV = faceAxes[axis][2]
            for s = 0 to half - 1 do for t = 0 to half - 1 do
                append octantQuads (for c = 1 to 4 collect
                (
                    local lattice = #(0, 0, 0)
                    lattice[axis] = half
                    lattice[axisU] = s + cornerStepU[c]
                    lattice[axisV] = t + cornerStepV[c]
                    lattice
                ))
        )
        octantQuads
    ),

    -- #(points, quadIndices, uvPoints, uvIndices): flat 1-based index arrays, 4 per quad, uv in 0..1
    fn buildSphereData segmentCount isHemisphere balance =
    (
        local half = segmentCount / 2
        local tanLattice = for k = 0 to half collect (tan (45.0 * k / half))
        tanLattice[1] = 0.0
        tanLattice[half + 1] = 1.0
        local octantQuads = buildOctantQuads half
        local octantSigns = #()
        for signZ in (if isHemisphere then #(1) else #(1, -1)) do
            for signY in #(1, -1) do for signX in #(1, -1) do append octantSigns #(signX, signY, signZ)

        local side = segmentCount + 1
        local vertexOfKey = Dictionary #integer
        local uvOfKey = Dictionary #integer
        local points = #()
        local quadIndices = #()
        local uvPoints = #()
        local uvIndices = #()
        for octant in octantSigns do
        (
            local signX = octant[1]
            local signY = octant[2]
            local signZ = octant[3]
            local isMirrored = signX * signY * signZ < 0
            for quad in octantQuads do for c = 1 to 4 do
            (
                local lattice = quad[if isMirrored then 5 - c else c]
                local i = lattice[1] * signX
                local j = lattice[2] * signY
                local k = lattice[3] * signZ
                local latticeKey = ((i + half) * side + (j + half)) * side + (k + half)
                local vertexIndex
                if hasDictValue vertexOfKey latticeKey then vertexIndex = vertexOfKey[latticeKey]
                else
                (
                    local x = if i < 0 then -tanLattice[1 - i] else tanLattice[i + 1]
                    local y = if j < 0 then -tanLattice[1 - j] else tanLattice[j + 1]
                    local z = if k < 0 then -tanLattice[1 - k] else tanLattice[k + 1]
                    append points (normalize [x, y, z])
                    vertexIndex = points.count
                    vertexOfKey[latticeKey] = vertexIndex
                )
                append quadIndices vertexIndex
                -- one UV vertex per vertex; on the back cross seam one per back quarter
                local isOnSeam = (not isHemisphere) and j > 0 and (i == 0 or k == 0)
                local uvKey = vertexIndex * 9 + (if isOnSeam then (signX + 1) * 3 + (signZ + 1) else 4)
                local uvIndex
                if hasDictValue uvOfKey uvKey then uvIndex = uvOfKey[uvKey]
                else
                (
                    local uv = getCornerUV i j k points[vertexIndex] signX signY signZ half isHemisphere balance
                    append uvPoints [0.5 + 0.5 * uv.x, 0.5 + 0.5 * uv.y]
                    uvIndex = uvPoints.count
                    uvOfKey[uvKey] = uvIndex
                )
                append uvIndices uvIndex
            )
        )
        #(points, quadIndices, uvPoints, uvIndices)
    ),

    -- mesh ------------------------------------------------------------------

    fn buildUnitMesh segmentCount isHemisphere balance isSmooth =
    (
        local sphereData = buildSphereData segmentCount isHemisphere balance
        local points = sphereData[1]
        local quadIndices = sphereData[2]
        local uvPoints = sphereData[3]
        local uvIndices = sphereData[4]
        local quadCount = quadIndices.count / 4
        local triangles = #()
        local uvTriangles = #()
        triangles.count = uvTriangles.count = 2 * quadCount
        for f = 0 to quadCount - 1 do
        (
            local quad = for c = 1 to 4 collect quadIndices[4 * f + c]
            local uvQuad = for c = 1 to 4 collect uvIndices[4 * f + c]
            local order = if distance points[quad[1]] points[quad[3]] <= distance points[quad[2]] points[quad[4]] \
                then #(1, 2, 3, 4) else #(2, 3, 4, 1)
            triangles[2 * f + 1] = [quad[order[1]], quad[order[2]], quad[order[3]]]
            triangles[2 * f + 2] = [quad[order[1]], quad[order[3]], quad[order[4]]]
            uvTriangles[2 * f + 1] = [uvQuad[order[1]], uvQuad[order[2]], uvQuad[order[3]]]
            uvTriangles[2 * f + 2] = [uvQuad[order[1]], uvQuad[order[3]], uvQuad[order[4]]]
        )
        local unitMesh = trimesh()
        setMesh unitMesh vertices:points faces:triangles
        setNumTVerts unitMesh uvPoints.count
        for i = 1 to uvPoints.count do setTVert unitMesh i [uvPoints[i].x, uvPoints[i].y, 0.0]
        buildTVFaces unitMesh
        local smoothGroup = if isSmooth then 1 else 0
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local isFirstHalf = (mod f 2) == 1
            setTVFace unitMesh f uvTriangles[f]
            setFaceSmoothGroup unitMesh f smoothGroup
            setFaceMatID unitMesh f 1
            setEdgeVis unitMesh f 1 isFirstHalf
            setEdgeVis unitMesh f 2 true
            setEdgeVis unitMesh f 3 (not isFirstHalf)
        )
        #(unitMesh, points)
    ),

    fn getUnitMesh segmentCount isHemisphere balance isSmooth =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = (segmentCount as string) + "|" + (isHemisphere as string) + "|" + (balance as string) + "|" + (isSmooth as string)
        if not (hasDictValue meshCache cacheKey) do
            meshCache[cacheKey] = buildUnitMesh segmentCount isHemisphere balance isSmooth
        meshCache[cacheKey]
    ),

    fn buildSphereMesh radius segments isHemisphere balance isSmooth =
    (
        local unit = getUnitMesh (getEvenSegments segments) (isHemisphere == true) (getSafeBalance balance) (isSmooth == true)
        local safeRadius = getSafeRadius radius
        local sphereMesh = copy unit[1]
        meshop.setVert sphereMesh #{1..unit[2].count} (for p in unit[2] collect p * safeRadius)
        sphereMesh
    )
)

YT_QuadSphereCore = YT_QuadSphereTool()

plugin simpleObject YT_QuadSphere
    name:"QuadSphere"
    classID:#(0x51a7c3e9, 0x2d8f4b61)
    category:"YT_Tools"
    version:1
(
    local isFixingSegments = false

    parameters main rollout:params
    (
        radius type:#worldUnits default:1.0 ui:spnRadius
        segments type:#integer default:8 ui:spnSegments
        hemisphere type:#boolean default:false ui:chkHemisphere
        uvBalance type:#float default:0.5 ui:spnBalance
        smooth type:#boolean default:true ui:chkSmooth

        on segments set value do
        (
            if not isFixingSegments do
            (
                local evenSegments = YT_QuadSphereCore.getEvenSegments value
                if evenSegments != value do
                (
                    isFixingSegments = true
                    segments = evenSegments
                    isFixingSegments = false
                )
            )
        )
    )

    rollout params "QuadSphere v1.0.0"
    (
        spinner spnRadius "Radius:" type:#worldunits range:[0, 1e9, 1.0]
        spinner spnSegments "Segments:" type:#integer range:[2, 64, 8] scale:2
        label lblSegments "even, per cube edge" align:#right
        checkbox chkHemisphere "Hemisphere"
        spinner spnBalance "UV balance:" range:[0, 1, 0.5] scale:0.05
        label lblBalance "0 = angles, 1 = even texel" align:#right
        checkbox chkSmooth "Smooth"
        label lblQuadCount "" align:#left
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[0,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate ((bit.intAsChar 0x2665) + " Donate") address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

        fn showQuadCount =
        (
            local count = if hemisphere then 3 * segments * segments else 6 * segments * segments
            lblQuadCount.text = "Quads: " + (count as string)
        )
        on params open do showQuadCount()
        on spnSegments changed value do showQuadCount()
        on chkHemisphere changed value do showQuadCount()
    )

    on buildMesh do
    (
        mesh = try (YT_QuadSphereCore.buildSphereMesh radius segments hemisphere uvBalance smooth)
               catch (YT_QuadSphereCore.lastError = getCurrentException(); trimesh())
    )

    tool create
    (
        on mousePoint click do case click of
        (
            1: nodeTM.translation = gridPoint
            2: #stop
        )
        on mouseMove click do case click of
        (
            2: radius = length gridDist
        )
    )
)
