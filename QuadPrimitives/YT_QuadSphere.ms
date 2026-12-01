/*  ==========================================================================
    QuadSphere  v1.2.1  (2026-12-02)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad sphere (spherified cube) or hemisphere
        with clean UVs filling the whole 0..1 square, no relaxation - every UV
        is computed by formula from the 8 octant patches. Convert to Editable
        Poly gives pure quads. Full sphere: 6*n^2 quads, UV cross seam at the
        back (+Y). Hemisphere: open equator (UV without seams) or closed with
        a flat cap, optional rim chamfer / fillet and support loops.
        UV balance: 0 = straight grid lines, 1 = even texel density.
        Pivot: bottom, centre, top or sphere centre. Material IDs by part
        (1 top half / dome, 2 bottom half / flat cap, 5 chamfer).

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools >
        QuadSphere: click the centre, drag the radius.
        To have it on every start, copy the file to
        %LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\
        From a script: YT_QuadSphere radius:50 segs:8 hemisphere:true chamferRadius:2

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

-- resolved, always valid values; built from the plugin parameters by resolveParams
struct YT_QuadSphereParams (radius, segs, isHemisphere, balance, isSmooth, hasCap, chamferRadius, chamferCount,
    isFlat, loopAngle, loopCap, pivotMode, matIdTable)

struct YT_QuadSphereTool
(
    toolName = "QuadSphere",
    version = "1.2.1",
    authorUrl = "https://www.artstation.com/yegortsyba",
    maxSegments = 64,
    defaultSegments = 8,
    minRadius = 1e-4,
    maxAbsValue = 1e9,
    hemisphereKiteSize = 0.6,
    fullSphereKiteCentre = 0.42,
    maxChamferFraction = 0.45,
    minChamferFraction = 0.002,
    maxLoopFraction = 0.25,
    uvGap = 0.02,
    maxCachedMeshes = 12,
    meshCache = undefined,
    lastNotes = #(),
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

    -- #(points, quadIndices, uvPoints, uvIndices, quadTops): flat 1-based index arrays, 4 per quad, uv in 0..1;
    -- quadTops[f] = the quad lies in the upper half (z >= 0)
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
        local quadTops = #()
        for octant in octantSigns do
        (
            local signX = octant[1]
            local signY = octant[2]
            local signZ = octant[3]
            local isMirrored = signX * signY * signZ < 0
            for quad in octantQuads do append quadTops (signZ > 0)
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
        #(points, quadIndices, uvPoints, uvIndices, quadTops)
    ),

    -- parameters ------------------------------------------------------------

    fn formatValue v = formattedPrint v format:".4g",

    -- chamfer of the cap rim: #(elevation of the dome end in degrees, radius of the flat cap)
    fn getRimGeometry radius chamfer =
    (
        if chamfer <= 0 then #(0.0, radius)
        else
        (
            local capRadius = sqrt (amax 0.0 ((radius - chamfer) ^ 2 - chamfer ^ 2))
            #(atan2 chamfer capRadius, capRadius)
        )
    ),

    -- any values -> #(YT_QuadSphereParams, notes); the result always builds a valid mesh
    fn resolveParams radius segs hemisphere uvBalance smooth capBottom chamferRadius chamferSegs supportLoops loopInset pivotMode =
    (
        local notes = #()
        local r = getSafeRadius radius
        local n = getEvenSegments segs
        local isHemisphere = hemisphere == true
        local hasCap = isHemisphere and capBottom == true
        local chamfer = 0.0
        local chamferCount = 1
        local isFlat = false
        local loopAngle = 0.0
        local loopCap = 0.0
        if hasCap do
        (
            chamfer = if isFiniteNumber chamferRadius then abs chamferRadius else 0.0
            if chamfer > 0 and chamfer < r * minChamferFraction do
            (
                append notes "chamfer radius too small -> 0"
                chamfer = 0.0
            )
            if chamfer > r * maxChamferFraction do
            (
                chamfer = r * maxChamferFraction
                append notes ("chamfer radius -> " + (formatValue chamfer) + " (max 45% of the radius)")
            )
            if chamfer > 0 do
            (
                local s = if isFiniteNumber chamferSegs then amin 64 (amax 0 ((floor (chamferSegs + 0.5)) as integer)) else 3
                if s != chamferSegs do append notes ("chamfer segs -> " + (s as string))
                chamferCount = s + 1
                isFlat = s == 0
            )
            if supportLoops == true do
            (
                local d = if isFiniteNumber loopInset then abs loopInset else 0.0
                if d < r * 1e-4 then append notes "loop inset 0 -> no support loops"
                else
                (
                    local rim = getRimGeometry r chamfer
                    local domeRoom = r * (degToRad (90.0 - rim[1])) * maxLoopFraction
                    local capRoom = rim[2] * maxLoopFraction
                    local domeInset = amin d domeRoom
                    local capInset = amin d capRoom
                    if domeInset < d do append notes ("loop inset on the dome -> " + (formatValue domeInset) + " (no room)")
                    if capInset < d do append notes ("loop inset on the cap -> " + (formatValue capInset) + " (no room)")
                    loopAngle = radToDeg (domeInset / r)
                    loopCap = capInset
                )
            )
        )
        local pivot = if isFiniteNumber pivotMode then (floor (pivotMode + 0.5)) as integer else 4
        if pivot < 1 or pivot > 4 do (append notes ("pivotMode " + (pivot as string) + " -> 4 (sphere centre)"); pivot = 4)
        local resolved = YT_QuadSphereParams radius:r segs:n isHemisphere:isHemisphere balance:(getSafeBalance uvBalance) \
            isSmooth:(smooth == true) hasCap:hasCap chamferRadius:chamfer chamferCount:chamferCount isFlat:isFlat \
            loopAngle:loopAngle loopCap:loopCap pivotMode:pivot matIdTable:#(1, 1, 1, 1, 1, 1)
        #(resolved, notes)
    ),

    -- shared default pattern (PRINCIPLES.md section 14): top, bottom, wall, slice, chamfer, chamfer corner
    defaultMatIds = #(1, 2, 3, 4, 5, 6),
    matIdLabels = #("top", "bottom", "wall", "slice", "chamfer", "chamfer corner"),

    -- any value -> 6 valid IDs (1..65535); undefined = material IDs off (all 1)
    fn getMatIdTable ids notes =
    (
        if not (isKindOf ids Array) then #(1, 1, 1, 1, 1, 1)
        else for i = 1 to 6 collect
        (
            local v = if i <= ids.count then ids[i] else defaultMatIds[i]
            if not (isFiniteNumber v) then
            (
                append notes ("material ID " + matIdLabels[i] + " is not a number -> " + (defaultMatIds[i] as string))
                defaultMatIds[i]
            )
            else
            (
                local id = amin 65535 (amax 1 ((floor (v + 0.5)) as integer))
                if id != v do append notes ("material ID " + matIdLabels[i] + " -> " + (id as string))
                id
            )
        )
    ),

    -- UV packing --------------------------------------------------------------

    -- shelf packing of the islands into 0..1 with one scale for all (even texel density)
    fn packIslandsUV cornerUVs faceIslands =
    (
        local boxes = #()
        local islands = #()
        for f = 1 to faceIslands.count do
        (
            local island = faceIslands[f]
            if boxes[island] == undefined do (boxes[island] = #(1e30, 1e30, -1e30, -1e30); append islands island)
            local bounds = boxes[island]
            for c = 1 to 4 do
            (
                local uv = cornerUVs[4 * (f - 1) + c]
                if uv.x < bounds[1] do bounds[1] = uv.x
                if uv.y < bounds[2] do bounds[2] = uv.y
                if uv.x > bounds[3] do bounds[3] = uv.x
                if uv.y > bounds[4] do bounds[4] = uv.y
            )
        )
        if islands.count == 0 do return cornerUVs
        sort islands
        for i = 2 to islands.count do
        (
            local island = islands[i]
            local islandHeight = boxes[island][4] - boxes[island][2]
            local j = i - 1
            while j >= 1 and (boxes[islands[j]][4] - boxes[islands[j]][2]) < islandHeight do (islands[j + 1] = islands[j]; j -= 1)
            islands[j + 1] = island
        )
        fn placeShelves islands boxes scaleFactor gap =
        (
            local x = 0.0
            local y = 0.0
            local shelfHeight = 0.0
            local origins = #()
            local fitsWidth = true
            for island in islands do
            (
                local w = (boxes[island][3] - boxes[island][1]) * scaleFactor
                local h = (boxes[island][4] - boxes[island][2]) * scaleFactor
                if w > 1.0 do fitsWidth = false
                if x > 0 and x + w > 1.0 do (y += shelfHeight + gap; x = 0.0; shelfHeight = 0.0)
                origins[island] = [x, y]
                x += w + gap
                shelfHeight = amax shelfHeight h
            )
            #(origins, fitsWidth and y + shelfHeight <= 1.0)
        )
        local biggestSide = 0.0
        for island in islands do
            biggestSide = amax biggestSide (amax (boxes[island][3] - boxes[island][1]) (boxes[island][4] - boxes[island][2]))
        local lo = 0.0
        local hi = 1.0 / (amax biggestSide 1e-12)
        for iteration = 1 to 60 do
        (
            local mid = 0.5 * (lo + hi)
            if (placeShelves islands boxes mid uvGap)[2] then lo = mid else hi = mid
        )
        local origins = (placeShelves islands boxes lo uvGap)[1]
        for f = 1 to faceIslands.count do
        (
            local island = faceIslands[f]
            local origin = origins[island]
            local bounds = boxes[island]
            for c = 1 to 4 do
            (
                local m = 4 * (f - 1) + c
                local uv = cornerUVs[m]
                cornerUVs[m] = [amin 1.0 (amax 0.0 (origin.x + (uv.x - bounds[1]) * lo)), amin 1.0 (amax 0.0 (origin.y + (uv.y - bounds[2]) * lo))]
            )
        )
        cornerUVs
    ),

    -- geometry ----------------------------------------------------------------

    -- full sphere or open hemisphere: #(points, quadIndices, uvPoints, uvIndices, faceKinds, faceGroups)
    fn buildPlainData p =
    (
        local data = buildSphereData p.segs p.isHemisphere p.balance
        local points = for unitPoint in data[1] collect unitPoint * p.radius
        local group = if p.isSmooth then 1 else 0
        local kinds = for isTop in data[5] collect (if isTop then 1 else 2)
        local groups = for isTop in data[5] collect group
        #(points, data[2], data[3], data[4], kinds, groups)
    ),

    -- hemisphere closed by a flat cap; the rim is a chamfer / fillet when chamferRadius > 0.
    -- Below the dome every ring has 4 x segs vertices at the azimuths of the equator; the cap is the dome
    -- topology flattened (azimuthal equidistant), so the whole object stays all quads.
    -- #(points, quadIndices, uvPoints, uvIndices, faceKinds, faceGroups)
    fn buildCappedData p =
    (
        local data = buildSphereData p.segs true p.balance
        local unitPoints = data[1]
        local unitQuads = data[2]
        local unitUVs = data[3]
        local unitUVIndices = data[4]
        local r = p.radius
        local c = p.chamferRadius
        local rim = getRimGeometry r c
        local rimAngle = rim[1]
        local capRadius = rim[2]
        local domeBase = rimAngle + p.loopAngle
        local ringCount = 4 * p.segs
        local stepAngle = 360.0 / ringCount

        local domeGroup = if p.isSmooth then 1 else 0
        local capGroup = if not p.isSmooth then 0 else if c > 0 and not p.isFlat then 1 else 2
        local chamferGroup = if not p.isSmooth then 0 else if p.isFlat then 4 else 1

        local points = #()
        local quadIndices = #()
        local cornerUVs = #()
        local uvKeys = #()
        local faceIslands = #()
        local faceKinds = #()
        local faceGroups = #()

        -- dome: the unit hemisphere, elevation squeezed into domeBase..90
        local ringVertices = #()
        local firstRing = #()
        firstRing.count = ringCount
        local domeLength = 90.0 - domeBase
        for u in unitPoints do
        (
            local elevation = asin (amin 1.0 (amax -1.0 u.z))
            local planLength = sqrt (u.x * u.x + u.y * u.y)
            local dir = if planLength > 1e-9 then [u.x / planLength, u.y / planLength] else [1.0, 0.0]
            local newElevation = domeBase + elevation * domeLength / 90.0
            append points [dir.x * r * (cos newElevation), dir.y * r * (cos newElevation), r * (sin newElevation)]
            if abs u.z < 1e-6 do
            (
                local m = (floor ((atan2 u.y u.x) / stepAngle + 0.5)) as integer
                if m < 0 do m += ringCount
                if m >= ringCount do m -= ringCount
                firstRing[m + 1] = points.count
            )
        )
        append ringVertices firstRing
        local domeSide = r * sqrt (2.0 * pi * (amax 0.05 (1.0 - sin domeBase)))
        local quadCount = unitQuads.count / 4
        for f = 0 to quadCount - 1 do
        (
            for k = 1 to 4 do
            (
                local vertexIndex = unitQuads[4 * f + k]
                append quadIndices vertexIndex
                append cornerUVs (unitUVs[unitUVIndices[4 * f + k]] * domeSide)
                append uvKeys (vertexIndex * 8 + 1)
            )
            append faceIslands 1
            append faceKinds 1
            append faceGroups domeGroup
        )

        -- profile below the dome, as #(radius in plan, z); each ring after the first closes one band
        local profile = #([r * (cos domeBase), r * (sin domeBase)])
        local bandKinds = #()
        local bandGroups = #()
        if p.loopAngle > 0 do
        (
            append profile [r * (cos rimAngle), r * (sin rimAngle)]
            append bandKinds 1
            append bandGroups domeGroup
        )
        if c > 0 do
        (
            local domeEnd = [r * (cos rimAngle), r * (sin rimAngle)]
            local capEnd = [capRadius, 0.0]
            local centre = [capRadius, c]
            for t = 1 to p.chamferCount do
            (
                local point = if t == p.chamferCount then capEnd
                    else if p.isFlat then domeEnd + (capEnd - domeEnd) * (1.0 * t / p.chamferCount)
                    else
                    (
                        local a = rimAngle + (-90.0 - rimAngle) * t / p.chamferCount
                        centre + c * [cos a, sin a]
                    )
                append profile point
                append bandKinds 5
                append bandGroups chamferGroup
            )
        )
        if p.loopCap > 0 do
        (
            append profile [capRadius - p.loopCap, 0.0]
            append bandKinds 2
            append bandGroups capGroup
        )
        for i = 2 to profile.count do
            append ringVertices (for m = 0 to ringCount - 1 collect
            (
                local azimuth = m * stepAngle
                append points [profile[i].x * (cos azimuth), profile[i].x * (sin azimuth), profile[i].y]
                points.count
            ))

        -- bands: 4 UV islands (quarters), each a strip of all bands, world-scaled
        local profileLengths = #(0.0)
        for i = 2 to profile.count do append profileLengths (profileLengths[i - 1] + distance profile[i - 1] profile[i])
        local averageRadius = 0.0
        for point in profile do averageRadius += point.x
        averageRadius /= profile.count
        local quarterLength = 0.5 * pi * averageRadius
        for b = 1 to profile.count - 1 do
        (
            local upper = ringVertices[b]
            local lower = ringVertices[b + 1]
            local vTop = -profileLengths[b]
            local vBottom = -profileLengths[b + 1]
            for m = 0 to ringCount - 1 do
            (
                local next = if m == ringCount - 1 then 0 else m + 1
                local quarter = m / p.segs
                local island = 3 + quarter
                local u0 = quarterLength * (m - quarter * p.segs) / p.segs
                local u1 = quarterLength * (m + 1 - quarter * p.segs) / p.segs
                local corners = #(upper[m + 1], lower[m + 1], lower[next + 1], upper[next + 1])
                local uvs = #([u0, vTop], [u0, vBottom], [u1, vBottom], [u1, vTop])
                for k = 1 to 4 do
                (
                    append quadIndices corners[k]
                    append cornerUVs uvs[k]
                    append uvKeys (corners[k] * 8 + island)
                )
                append faceIslands island
                append faceKinds bandKinds[b]
                append faceGroups bandGroups[b]
            )
        )

        -- cap: the dome topology flattened, faces reversed (normal -Z), UV mirrored to stay unflipped
        local lastRing = ringVertices[ringVertices.count]
        local innerRadius = profile[profile.count].x
        local capVertexOf = for i = 1 to unitPoints.count collect
        (
            local u = unitPoints[i]
            if abs u.z < 1e-6 then
            (
                local m = (floor ((atan2 u.y u.x) / stepAngle + 0.5)) as integer
                if m < 0 do m += ringCount
                if m >= ringCount do m -= ringCount
                lastRing[m + 1]
            )
            else
            (
                local elevation = asin (amin 1.0 (amax -1.0 u.z))
                local planLength = sqrt (u.x * u.x + u.y * u.y)
                local dir = if planLength > 1e-9 then [u.x / planLength, u.y / planLength] else [1.0, 0.0]
                local planRadius = innerRadius * (90.0 - elevation) / 90.0
                append points [dir.x * planRadius, dir.y * planRadius, 0.0]
                points.count
            )
        )
        local capSide = innerRadius * sqrt pi
        for f = 0 to quadCount - 1 do
        (
            for k = 4 to 1 by -1 do
            (
                local vertexIndex = capVertexOf[unitQuads[4 * f + k]]
                local uv = unitUVs[unitUVIndices[4 * f + k]]
                append quadIndices vertexIndex
                append cornerUVs ([1.0 - uv.x, uv.y] * capSide)
                append uvKeys (vertexIndex * 8 + 2)
            )
            append faceIslands 2
            append faceKinds 2
            append faceGroups capGroup
        )

        cornerUVs = packIslandsUV cornerUVs faceIslands
        local uvVertexOfKey = Dictionary #integer
        local uvPoints = #()
        local uvIndices = for m = 1 to uvKeys.count collect
        (
            local key = uvKeys[m]
            if hasDictValue uvVertexOfKey key then uvVertexOfKey[key]
            else (append uvPoints cornerUVs[m]; uvVertexOfKey[key] = uvPoints.count; uvPoints.count)
        )
        #(points, quadIndices, uvPoints, uvIndices, faceKinds, faceGroups)
    ),

    -- mesh ------------------------------------------------------------------

    -- z of the pivot in sphere space: 1 bottom, 2 centre, 3 top, 4 sphere centre
    fn getPivotZ p =
    (
        local bottomZ = if p.isHemisphere then 0.0 else -p.radius
        case p.pivotMode of
        (
            1: bottomZ
            2: 0.5 * (bottomZ + p.radius)
            3: p.radius
            default: 0.0
        )
    ),

    fn buildTriMesh p =
    (
        local data = if p.hasCap then buildCappedData p else buildPlainData p
        local points = data[1]
        local quadIndices = data[2]
        local uvPoints = data[3]
        local uvIndices = data[4]
        local faceKinds = data[5]
        local faceGroups = data[6]
        local pivotZ = getPivotZ p
        if pivotZ != 0 do for i = 1 to points.count do points[i] = points[i] - [0, 0, pivotZ]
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
        local sphereMesh = trimesh()
        setMesh sphereMesh vertices:points faces:triangles
        setNumTVerts sphereMesh uvPoints.count
        for i = 1 to uvPoints.count do setTVert sphereMesh i [uvPoints[i].x, uvPoints[i].y, 0.0]
        buildTVFaces sphereMesh
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local quadIndex = (f + 1) / 2
            local isFirstHalf = (mod f 2) == 1
            setTVFace sphereMesh f uvTriangles[f]
            setFaceSmoothGroup sphereMesh f faceGroups[quadIndex]
            setFaceMatID sphereMesh f p.matIdTable[faceKinds[quadIndex]]
            setEdgeVis sphereMesh f 1 isFirstHalf
            setEdgeVis sphereMesh f 2 true
            setEdgeVis sphereMesh f 3 (not isFirstHalf)
        )
        sphereMesh
    ),

    fn getCachedMesh p =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = p as string
        if not (hasDictValue meshCache cacheKey) do meshCache[cacheKey] = buildTriMesh p
        meshCache[cacheKey]
    ),

    -- plugin entry: any parameter values -> #(mesh copy, notes)
    -- matIdTable: IDs of the parts #(top, bottom, wall, slice, chamfer, chamfer corner), or undefined = all ID 1
    fn buildSphereMesh radius segs hemisphere uvBalance smooth capBottom chamferRadius chamferSegs supportLoops loopInset pivotMode matIdTable =
    (
        local resolved = resolveParams radius segs hemisphere uvBalance smooth capBottom chamferRadius chamferSegs \
            supportLoops loopInset pivotMode
        resolved[1].matIdTable = getMatIdTable matIdTable resolved[2]
        lastNotes = resolved[2]
        #(copy (getCachedMesh resolved[1]), resolved[2])
    )
)

YT_QuadSphereCore = YT_QuadSphereTool()

-- reloading the script while the Modify panel is open can leave the rollouts drawn with a stale layout
-- (clipped spinners): the panel is closed while the plugin is redefined and opened again at the end of the file
global YT_QuadPrimitivesReopenModify = try (getCommandPanelTaskMode() == #modify) catch false
if YT_QuadPrimitivesReopenModify do try (max create mode) catch ()

plugin simpleObject YT_QuadSphere
    name:"QuadSphere"
    classID:#(0x51a7c3e9, 0x2d8f4b61)
    category:"YT_Tools"
    version:2
(
    local isFixingSegments = false
    local adjustNotes = #()
    local quadCount = 0

    parameters main rollout:params
    (
        radius type:#worldUnits default:1.0 ui:spnRadius
        segs type:#integer default:8 ui:spnSegments
        hemisphere type:#boolean default:false ui:chkHemisphere

        on segs set value do
        (
            if not isFixingSegments do
            (
                local evenSegments = YT_QuadSphereCore.getEvenSegments value
                if evenSegments != value do
                (
                    isFixingSegments = true
                    segs = evenSegments
                    isFixingSegments = false
                )
            )
        )
    )

    parameters capsBlock rollout:rltCaps
    (
        capBottom type:#boolean default:true ui:chkCapBottom
    )

    parameters chamferBlock rollout:rltChamfer
    (
        chamferRadius type:#worldUnits default:0.0 ui:spnChamferRadius
        chamferSegs type:#integer default:3 ui:spnChamferSegs
    )

    parameters loopsBlock rollout:rltLoops
    (
        supportLoops type:#boolean default:false ui:chkSupportLoops
        loopInset type:#worldUnits default:0.02 ui:spnLoopInset
    )

    parameters pivotBlock rollout:rltPivot
    (
        pivotMode type:#integer default:4 ui:rdoPivot
    )

    parameters surfaceBlock rollout:rltSurface
    (
        uvBalance type:#float default:0.5 ui:spnBalance
        smooth type:#boolean default:true ui:chkSmooth
    )

    parameters idsBlock rollout:rltIds
    (
        matIds type:#boolean default:true ui:chkMatIds
        matIdTop type:#integer default:1 ui:spnIdTop
        matIdBottom type:#integer default:2 ui:spnIdBottom
        matIdChamfer type:#integer default:5 ui:spnIdChamfer
    )

    -- spheres saved with v1 had an open hemisphere
    on update do if version == 1 do capBottom = false

    rollout params "QuadSphere v1.2.1"
    (
        spinner spnRadius "Radius:" type:#worldunits range:[0, 1e9, 1.0]
        spinner spnSegments "Segments:" type:#integer range:[2, 64, 8] scale:2
        label lblSegments "even, per cube edge" align:#right
        checkbox chkHemisphere "Hemisphere"
        label lblQuadCount "" align:#left
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

        fn refresh = (lblQuadCount.text = "Quads: " + (quadCount as string))
        on params open do try (refresh()) catch ()
    )

    rollout rltCaps "Caps"
    (
        checkbox chkCapBottom "Flat cap (hemisphere)"

        fn refresh = (chkCapBottom.enabled = hemisphere)
        on rltCaps open do try (refresh()) catch ()
    )

    rollout rltChamfer "Chamfer"
    (
        spinner spnChamferRadius "Radius:" type:#worldunits range:[0, 1e9, 0.0]
        spinner spnChamferSegs "Segments:" type:#integer range:[0, 64, 3]
        label lblChamferHint1 "rim of the flat cap" align:#right
        label lblChamferHint2 "segs 0 = flat" align:#right

        fn refresh =
        (
            local hasRim = hemisphere and capBottom
            spnChamferRadius.enabled = hasRim
            spnChamferSegs.enabled = hasRim and chamferRadius > 0
        )
        on rltChamfer open do try (refresh()) catch ()
    )

    rollout rltLoops "Support loops" rolledUp:true
    (
        checkbox chkSupportLoops "Support loops (subdivision)"
        spinner spnLoopInset "Loop inset:" type:#worldunits range:[0, 1e9, 0.02]
        label lblLoopsHint "hemisphere with a cap only" align:#right

        fn refresh =
        (
            local hasRim = hemisphere and capBottom
            chkSupportLoops.enabled = hasRim
            spnLoopInset.enabled = hasRim and supportLoops
        )
        on rltLoops open do try (refresh()) catch ()
        on chkSupportLoops changed value do try (refresh()) catch ()
    )

    rollout rltPivot "Pivot" rolledUp:true
    (
        radiobuttons rdoPivot "" labels:#("Bottom", "Centre", "Top", "Sphere centre") columns:1 align:#left
    )

    rollout rltSurface "Surface" rolledUp:true
    (
        spinner spnBalance "UV balance:" range:[0, 1, 0.5] scale:0.05
        label lblBalance "0 = angles, 1 = even texel" align:#right
        checkbox chkSmooth "Smooth"
    )

    rollout rltIds "Material IDs" rolledUp:true
    (
        checkbox chkMatIds "Material IDs by part"
        spinner spnIdTop "Top / dome:" type:#integer range:[1, 65535, 1]
        spinner spnIdBottom "Bottom / cap:" type:#integer range:[1, 65535, 2]
        spinner spnIdChamfer "Chamfer:" type:#integer range:[1, 65535, 5]
        label lblIdsOff "off: all faces ID 1" align:#right
        button btnResetIds "Reset" width:100

        -- a spinner is enabled only when its part is built
        fn refresh =
        (
            spnIdTop.enabled = matIds
            spnIdBottom.enabled = matIds and (not hemisphere or capBottom)
            spnIdChamfer.enabled = matIds and hemisphere and capBottom and chamferRadius > 0
            btnResetIds.enabled = matIds
        )
        on rltIds open do try (refresh()) catch ()
        on chkMatIds changed value do try (refresh()) catch ()
        on btnResetIds pressed do
        (
            undo "Reset material IDs" on
            (
                local ids = YT_QuadSphereCore.defaultMatIds
                matIdTop = ids[1]
                matIdBottom = ids[2]
                matIdChamfer = ids[5]
            )
        )
    )

    rollout rltNotes "Notes" rolledUp:true
    (
        label lblAdjusted "" align:#left
        edittext edtNotes "" height:70 readOnly:true labelOnTop:true

        fn getWrappedLines noteText maxChars =
        (
            local lines = #()
            local currentLine = ""
            for word in (filterString noteText " ") do
            (
                if currentLine != "" and (currentLine.count + 1 + word.count) > maxChars then
                (
                    append lines currentLine
                    currentLine = "  " + word
                )
                else currentLine = if currentLine == "" then word else (currentLine + " " + word)
            )
            if currentLine != "" do append lines currentLine
            lines
        )

        fn showNotes =
        (
            lblAdjusted.text = "Auto-adjusted: " + (if adjustNotes.count == 0 then "nothing" else (adjustNotes.count as string))
            local text = ""
            for note in adjustNotes do
                for line in (getWrappedLines note 24) do text += line + "\r\n"
            edtNotes.text = text
        )
        on rltNotes open do try (showNotes()) catch ()
    )

    -- keeps every open rollout in step with the parameters (disabled states, quad count, notes)
    fn refreshPanel =
    (
        try (if params.open do params.refresh()) catch ()
        try (if rltCaps.open do rltCaps.refresh()) catch ()
        try (if rltChamfer.open do rltChamfer.refresh()) catch ()
        try (if rltLoops.open do rltLoops.refresh()) catch ()
        try (if rltIds.open do rltIds.refresh()) catch ()
        try (if rltNotes.open do rltNotes.showNotes()) catch ()
    )

    on buildMesh do
    (
        local idTable = if matIds then #(matIdTop, matIdBottom, 3, 4, matIdChamfer, 6) else undefined
        local result = try (YT_QuadSphereCore.buildSphereMesh radius segs hemisphere uvBalance smooth \
                capBottom chamferRadius chamferSegs supportLoops loopInset pivotMode idTable) \
            catch (YT_QuadSphereCore.lastError = getCurrentException(); #(trimesh(), #("Unexpected error: " + YT_QuadSphereCore.lastError)))
        adjustNotes = result[2]
        mesh = result[1]
        quadCount = mesh.numfaces / 2
        refreshPanel()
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

if YT_QuadPrimitivesReopenModify do (YT_QuadPrimitivesReopenModify = false; try (max modify mode) catch ())
