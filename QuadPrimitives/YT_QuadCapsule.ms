/*  ==========================================================================
    QuadCapsule  v1.2.0  (2026-11-29)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad capsule built like a construction kit.
        The ends are QuadSphere hemispheres (spherified cube, no triangle
        poles), the middle is a straight quad wall. Every part can be switched
        on or off: top hemisphere, middle, bottom hemisphere, front half
        (y <= 0), back half (y >= 0). With one half only, the cut can be
        closed with a flat quad face. Height 0 joins the two hemispheres into
        a full QuadSphere. Pivot in one of 5 places: top end, top hemisphere
        centre, centre, bottom hemisphere centre, bottom end. UVs fill 0..1 with even texel density (wall, top,
        bottom and slice islands), material IDs: 1 top hemisphere, 2 bottom
        hemisphere, 3 middle wall, 4 slice face. Convert to Editable Poly
        gives pure quads. Parameters cannot break the mesh: conflicting
        values are adjusted and listed in the panel.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools >
        QuadCapsule: click the centre, drag the radius, click, move the
        mouse for the height of the middle part, click.
        To have it on every start, copy the file to
        %LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\
        From a script: YT_QuadCapsule radius:10 height:30 sides:32 backHalf:false pivotMode:3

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

global YT_QuadCapsuleCore

struct YT_QuadCapsuleParams (radius, height, sides, heightSegs, hemisphereTop, hemisphereBottom, middle,
    frontHalf, backHalf, capSlice, uvBalance, smooth, isWelded, pivot, pivotZ)

-- geometry of one build, before the pivot shift: bottom pole z = 0, bottom hemisphere centre z = radius,
-- top hemisphere centre z = radius + height, the middle runs between them.
-- point keys (5 items): #(1, level, angle) wall ring, #(2, isTop, i, j, k) hemisphere lattice (k >= 1),
-- #(3, isTop, c, r) slice half-disc interior, #(4, level, c) slice line point
struct YT_QuadCapsuleLayout
(
    sides, half, n, radius, height, rowCount, topLevel, tanLattice, cosTable, sinTable,
    hemiBase, discBase, lineBase,

    fn wrapAngle a = (local m = a - (a / sides) * sides; if m < 0 do m += sides; m),

    fn getCosSin a =
    (
        local quarter = sides / 4
        local m = wrapAngle a
        local quadrant = m / quarter
        local k = m - quadrant * quarter + 1
        case quadrant of
        (
            0: [cosTable[k], sinTable[k]]
            1: [-sinTable[k], cosTable[k]]
            2: [-cosTable[k], -sinTable[k]]
            default: [sinTable[k], -cosTable[k]]
        )
    ),

    -- angle index of an equator lattice point (|gi| == half or |gj| == half)
    fn getGridAngle gi gj =
    (
        if gi == half then wrapAngle gj
        else if gj == half then 2 * half - gi
        else if gi == -half then 4 * half - gj
        else wrapAngle (6 * half + gi)
    ),

    fn getLevelZ level = radius + height * (level as float) / rowCount,
    fn getCentreZ isTop = if isTop then radius + height else radius,
    fn getEquatorLevel isTop = if isTop then topLevel else 0,
    fn getTan k = if k < 0 then -tanLattice[1 - k] else tanLattice[k + 1],
    fn getUnitPoint i j k = normalize [getTan i, getTan j, getTan k],

    fn getWallKey level a = #(1, level, wrapAngle a, 0, 0),

    fn getLatticeKey i j k isTop =
    (
        if k == 0 then getWallKey (getEquatorLevel isTop) (getGridAngle i j)
        else #(2, (if isTop then 1 else 0), i, j, k)
    ),

    fn getLineKey level c =
    (
        if c == 0 then getWallKey level (sides / 2)
        else if c == n then getWallKey level 0
        else #(4, level, c, 0, 0)
    ),

    -- slice half-disc grid: c 0..n along the diameter (x from -r to r), r 0..half from the diameter to the pole
    fn getDiscKey c r isTop =
    (
        if r == 0 then getLineKey (getEquatorLevel isTop) c
        else if c == 0 then getLatticeKey (-half) 0 r isTop
        else if c == n then getLatticeKey half 0 r isTop
        else if r == half then getLatticeKey (c - half) 0 half isTop
        else #(3, (if isTop then 1 else 0), c, r, 0)
    ),

    fn getKeyId key =
    (
        local side = n + 1
        case key[1] of
        (
            1: key[2] * sides + key[3]
            2: hemiBase + ((key[2] * side + (key[3] + half)) * side + (key[4] + half)) * half + (key[5] - 1)
            3: discBase + (key[2] * side + key[3]) * (half + 1) + key[4]
            default: lineBase + key[2] * side + key[3]
        )
    ),

    fn getSliceUnit i k = (local p = getUnitPoint i 0 k; [p.x, p.z]),

    -- Coons patch over the half-disc border, unit coordinates (x, z above the equator)
    fn getDiscUnit c r =
    (
        local u = (c as float) / n
        local v = (r as float) / half
        local pB = [-1.0 + 2.0 * u, 0.0]
        local pT = getSliceUnit (c - half) half
        local pL = getSliceUnit (-half) r
        local pR = getSliceUnit half r
        local c00 = [-1.0, 0.0]
        local c10 = [1.0, 0.0]
        local c01 = getSliceUnit (-half) half
        local c11 = getSliceUnit half half
        (1 - v) * pB + v * pT + (1 - u) * pL + u * pR \
            - ((1 - u) * (1 - v) * c00 + u * (1 - v) * c10 + (1 - u) * v * c01 + u * v * c11)
    ),

    fn getKeyPoint key =
    (
        case key[1] of
        (
            1: (local cs = getCosSin key[3]; [radius * cs.x, radius * cs.y, getLevelZ key[2]])
            2: (
                local isTop = key[2] == 1
                local u = getUnitPoint key[3] key[4] key[5]
                [radius * u.x, radius * u.y, (getCentreZ isTop) + (if isTop then 1 else -1) * radius * u.z]
            )
            3: (
                local isTop = key[2] == 1
                local d = getDiscUnit key[3] key[4]
                [radius * d.x, 0.0, (getCentreZ isTop) + (if isTop then 1 else -1) * radius * d.y]
            )
            default: [radius * (-1.0 + 2.0 * key[3] / n), 0.0, getLevelZ key[2]]
        )
    )
)

struct YT_QuadCapsuleTool
(
    toolName = "QuadCapsule",
    version = "1.2.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    minSize = 1e-4,
    maxAbsValue = 1e9,
    maxAspect = 1000.0,
    minEdgeFraction = 1e-5,
    maxSidesCount = 256,
    hemisphereKiteSize = 0.6,
    uvGap = 0.02,
    maxCachedMeshes = 12,
    meshCache = undefined,
    lastNotes = #(),
    lastError = undefined,

    -- guards ----------------------------------------------------------------

    fn isFiniteNumber value = (isKindOf value Number) and (bit.isFinite (value as float)),

    fn getUsableNumber value fallback label notes =
    (
        if not (isFiniteNumber value) then
        (
            append notes (label + " is not a number -> " + (fallback as string))
            fallback
        )
        else if abs value > maxAbsValue then
        (
            append notes (label + " too large -> " + (maxAbsValue as string))
            if value > 0 then maxAbsValue else (-maxAbsValue)
        )
        else value
    ),

    fn getSnappedSides value =
    (
        local count = if isFiniteNumber value then amin 1e6 (amax (-1e6) value) else 16
        amin maxSidesCount (amax 8 (8 * ((floor (count / 8.0 + 0.5)) as integer)))
    ),

    fn getSafeBalance value =
    (
        local balance = if isFiniteNumber value then amin 1.0 (amax 0.0 value) else 0.5
        (floor (balance * 1000.0 + 0.5)) / 1000.0
    ),

    -- any values -> #(YT_QuadCapsuleParams, notes); the result always builds a valid mesh
    -- pivot: 1 top end, 2 top hemisphere centre, 3 centre, 4 bottom hemisphere centre, 5 bottom end
    -- ends and centre follow the parts that are built; hemisphere centres are fixed points
    fn getPivotZ pivot r h hemisphereTop hemisphereBottom middle =
    (
        local bottomZ = if hemisphereBottom then 0.0 else if middle then r else r + h
        local topZ = if hemisphereTop then 2.0 * r + h else if middle then r + h else r
        case pivot of
        (
            1: topZ
            2: r + h
            3: 0.5 * (bottomZ + topZ)
            4: r
            default: bottomZ
        )
    ),

    fn resolveParams radius height sides heightSegs hemisphereTop hemisphereBottom middle frontHalf backHalf capSlice uvBalance smooth pivot =
    (
        local notes = #()
        hemisphereTop = hemisphereTop == true
        hemisphereBottom = hemisphereBottom == true
        middle = middle == true
        frontHalf = frontHalf == true
        backHalf = backHalf == true
        capSlice = capSlice == true
        smooth = smooth == true
        radius = getUsableNumber radius 1.0 "radius" notes
        height = getUsableNumber height 2.0 "height" notes
        sides = getUsableNumber sides 16 "sides" notes
        heightSegs = getUsableNumber heightSegs 1 "height segments" notes

        local r = radius as float
        if r < 0 do (append notes ("radius negative -> " + ((-r) as string)); r = -r)
        if r < minSize do (append notes "radius too small -> 0.0001"; r = minSize)
        local h = height as float
        if h < 0 do (append notes ("height negative -> " + ((-h) as string)); h = -h)
        if h > maxAspect * r do
        (
            h = maxAspect * r
            append notes ("height -> " + (h as string) + " (at most 1000 x radius)")
        )
        local minEdge = minEdgeFraction * (amax r h)
        if h > 0 and h < amax minEdge (r / maxAspect) do
        (
            append notes "height too small -> 0 (hemispheres meet)"
            h = 0.0
        )
        local isWelded = h == 0

        local sideCount = getSnappedSides sides
        if sideCount != sides do append notes ("sides " + (sides as string) + " -> " + (sideCount as string) + " (multiple of 8)")
        local rowCount = amin 1000 (amax 1 ((floor (heightSegs + 0.5)) as integer))
        if rowCount != heightSegs do append notes ("height segments -> " + (rowCount as string))

        if isWelded and middle do (append notes "height 0 -> no middle part"; middle = false)
        if not (hemisphereTop or hemisphereBottom or middle) do
        (
            if isWelded then (append notes "no part is on -> both hemispheres on"; hemisphereTop = hemisphereBottom = true)
            else (append notes "no part is on -> middle on"; middle = true)
        )
        if not (frontHalf or backHalf) do (append notes "no half is on -> both halves on"; frontHalf = backHalf = true)

        if middle and h / rowCount < minEdge do
        (
            rowCount = amax 1 ((h / minEdge) as integer)
            append notes ("height segments -> " + (rowCount as string) + " (rows too thin)")
        )
        local maxSides = amax 8 (8 * ((2.0 * pi * r / (minEdge * 8)) as integer))
        if sideCount > maxSides do (sideCount = maxSides; append notes ("sides -> " + (sideCount as string) + " (cells too small)"))

        local pivotIndex = if isFiniteNumber pivot then (amin 5 (amax 1 ((floor (pivot + 0.5)) as integer))) else 5
        if pivotIndex != pivot do append notes ("pivot -> " + (pivotIndex as string) + " (1..5)")

        local resolved = YT_QuadCapsuleParams radius:r height:h sides:sideCount heightSegs:rowCount \
            hemisphereTop:hemisphereTop hemisphereBottom:hemisphereBottom middle:middle \
            frontHalf:frontHalf backHalf:backHalf capSlice:capSlice uvBalance:(getSafeBalance uvBalance) \
            smooth:smooth isWelded:isWelded pivot:pivotIndex \
            pivotZ:(getPivotZ pivotIndex r h hemisphereTop hemisphereBottom middle)
        #(resolved, notes)
    ),

    -- math ------------------------------------------------------------------

    fn getSign x = (if x > 0 then 1 else if x < 0 then -1 else 0),

    fn getBilinearPoint c00 c10 c11 c01 s t =
    (
        local bottomPoint = c00 + (c10 - c00) * s
        local topPoint = c01 + (c11 - c01) * s
        bottomPoint + (topPoint - bottomPoint) * t
    ),

    -- hemisphere UV in -1..1 (same mapping as QuadSphere hemisphere): lattice i j k, unit position, octant signs
    fn getHemisphereUV i j k unitPos signX signY half balance =
    (
        local ai = abs i
        local aj = abs j
        local ak = abs k
        local gx = if i != 0 then getSign i else signX
        local gy = if j != 0 then getSign j else signY
        local halfF = half as float
        local c = hemisphereKiteSize
        local kiteUV = if ak == half then getBilinearPoint [0, 0] [c, 0] [c, c] [0, c] (ai / halfF) (aj / halfF)
            else if ai == half then getBilinearPoint [c, 0] [1, 0] [1, 1] [c, c] (1 - ak / halfF) (aj / halfF)
            else getBilinearPoint [0, c] [c, c] [1, 1] [0, 1] (ai / halfF) (1 - ak / halfF)
        local rho = sqrt (amax 0.0 (1.0 - unitPos.z))
        local ax = abs unitPos.x
        local ay = abs unitPos.y
        local areaUV = if ax >= ay then
            [rho, if ax > 0 then rho * (atan2 ay ax) / 45.0 else 0.0]
        else
            [rho * (atan2 ax ay) / 45.0, rho]
        local blended = kiteUV * (1.0 - balance) + areaUV * balance
        [gx * blended.x, gy * blended.y]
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
        local hi = 1.0 / biggestSide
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

    -- state: #(vertexOfId, points, quadIndices, cornerUVs, uvKeys, faceIslands, faceParts)
    -- orientMode: 1 = away from the point orientValue, 2 = radial in XY, 3 = along the direction orientValue
    fn addQuad layout state keys uvs seamSide island part orientMode orientValue =
    (
        local positions = for key in keys collect layout.getKeyPoint key
        local centroid = (positions[1] + positions[2] + positions[3] + positions[4]) / 4.0
        local expected = case orientMode of
        (
            1: centroid - orientValue
            2: [centroid.x, centroid.y, 0.0]
            default: orientValue
        )
        local faceNormal = cross (positions[3] - positions[1]) (positions[4] - positions[2])
        local order = if (dot faceNormal expected) < 0 then #(1, 4, 3, 2) else #(1, 2, 3, 4)
        local vertexOfId = state[1]
        local points = state[2]
        for c in order do
        (
            local id = layout.getKeyId keys[c]
            local vertexIndex
            if hasDictValue vertexOfId id then vertexIndex = vertexOfId[id]
            else (append points positions[c]; vertexIndex = points.count; vertexOfId[id] = vertexIndex)
            append state[3] vertexIndex
            append state[4] uvs[c]
            append state[5] (((vertexIndex * 6 + island) * 2) + seamSide[c])
        )
        append state[6] island
        append state[7] part
    ),

    -- islands: 1 wall, 2 top hemisphere, 3 bottom hemisphere, 4 slice (5 top slice when it is separate)
    -- smoothing parts: 1 round surface, 2 slice face
    -- returns #(points, quadIndices, cornerUVs, uvKeys, faceIslands, faceParts)
    fn buildCapsuleData p =
    (
        local sides = p.sides
        local n = sides / 4
        local half = sides / 8
        local quarter = sides / 4
        local cosTable = for k = 0 to quarter collect (cos (90.0 * k / quarter))
        cosTable[1] = 1.0
        cosTable[quarter + 1] = 0.0
        local sinTable = for k = 0 to quarter collect cosTable[quarter - k + 1]
        local tanLattice = for k = 0 to half collect (tan (45.0 * k / half))
        tanLattice[1] = 0.0
        tanLattice[half + 1] = 1.0
        local rowCount = p.heightSegs
        local side = n + 1
        local hemiBase = (rowCount + 1) * sides
        local discBase = hemiBase + 2 * side * side * half
        local layout = YT_QuadCapsuleLayout sides:sides half:half n:n radius:p.radius height:p.height \
            rowCount:rowCount topLevel:(if p.isWelded then 0 else rowCount) tanLattice:tanLattice \
            cosTable:cosTable sinTable:sinTable hemiBase:hemiBase discBase:discBase \
            lineBase:(discBase + 2 * side * (half + 1))
        local state = #(Dictionary #integer, #(), #(), #(), #(), #(), #())
        local noSeam = #(0, 0, 0, 0)
        local halfSigns = #()
        if p.frontHalf do append halfSigns -1
        if p.backHalf do append halfSigns 1

        -- hemispheres: QuadSphere octant patches, z mirrored for the bottom one
        local octantQuads = buildOctantQuads half
        local uvScale = p.radius * (sqrt (2.0 * pi)) / 2.0
        for isTop in #(true, false) where (if isTop then p.hemisphereTop else p.hemisphereBottom) do
        (
            local island = if isTop then 2 else 3
            local centre = [0.0, 0.0, layout.getCentreZ isTop]
            for signY in halfSigns do for signX in #(1, -1) do for quad in octantQuads do
            (
                local keys = #()
                local uvs = #()
                for lattice in quad do
                (
                    local i = lattice[1] * signX
                    local j = lattice[2] * signY
                    local k = lattice[3]
                    append keys (layout.getLatticeKey i j k isTop)
                    local uv = getHemisphereUV i j k (layout.getUnitPoint i j k) signX signY half p.uvBalance
                    append uvs (if isTop then uv * uvScale else [uv.x, -uv.y] * uvScale)
                )
                addQuad layout state keys uvs noSeam island 1 1 centre
            )
        )

        -- middle wall
        local firstAngle = if p.backHalf then 0 else sides / 2
        local lastAngle = if p.frontHalf then sides - 1 else sides / 2 - 1
        local isFull = p.frontHalf and p.backHalf
        if p.middle do
        (
            local edgeLength = 2.0 * p.radius * (sin (180.0 / sides))
            for i = 0 to rowCount - 1 do
            (
                local va = layout.getLevelZ i
                local vb = layout.getLevelZ (i + 1)
                for a = firstAngle to lastAngle do
                (
                    -- full: seam at the back (+Y); a half: one strip without a seam
                    local ua = if isFull then (layout.wrapAngle (a - sides / 4)) * edgeLength else (a - firstAngle) * edgeLength
                    local ub = ua + edgeLength
                    local farSide = if isFull and (layout.wrapAngle (a + 1 - sides / 4)) == 0 then 1 else 0
                    addQuad layout state #(layout.getWallKey i a, layout.getWallKey i (a + 1), layout.getWallKey (i + 1) (a + 1), layout.getWallKey (i + 1) a) \
                        #([ua, va], [ub, va], [ub, vb], [ua, vb]) #(0, farSide, farSide, 0) 1 1 2 [0, 0, 0]
                )
            )
        )

        -- flat slice face at y = 0 when only one half is built
        if p.capSlice and not isFull do
        (
            local normalY = if p.frontHalf then 1.0 else -1.0
            local sliceDirection = [0.0, normalY, 0.0]
            local isSplit = not p.middle and not p.isWelded
            fn getSliceUVs layout keys normalY = for key in keys collect
                (local v = layout.getKeyPoint key; [(if normalY > 0 then -v.x else v.x), v.z])
            for isTop in #(true, false) where (if isTop then p.hemisphereTop else p.hemisphereBottom) do
            (
                local island = if isSplit and isTop then 5 else 4
                for c = 0 to n - 1 do for r = 0 to half - 1 do
                (
                    local keys = #(layout.getDiscKey c r isTop, layout.getDiscKey (c + 1) r isTop,
                        layout.getDiscKey (c + 1) (r + 1) isTop, layout.getDiscKey c (r + 1) isTop)
                    addQuad layout state keys (getSliceUVs layout keys normalY) noSeam island 2 3 sliceDirection
                )
            )
            if p.middle do for i = 0 to rowCount - 1 do for c = 0 to n - 1 do
            (
                local keys = #(layout.getLineKey i c, layout.getLineKey i (c + 1),
                    layout.getLineKey (i + 1) (c + 1), layout.getLineKey (i + 1) c)
                addQuad layout state keys (getSliceUVs layout keys normalY) noSeam 4 2 3 sliceDirection
            )
        )

        packIslandsUV state[4] state[6]
        #(state[2], state[3], state[4], state[5], state[6], state[7])
    ),

    -- mesh ------------------------------------------------------------------

    fn buildTriMesh p =
    (
        local capsuleData = buildCapsuleData p
        local points = capsuleData[1]
        local quadIndices = capsuleData[2]
        local cornerUVs = capsuleData[3]
        local uvKeys = capsuleData[4]
        local faceIslands = capsuleData[5]
        local faceParts = capsuleData[6]
        local quadCount = faceIslands.count

        -- texture vertices: one per (vertex, island, seam side)
        local uvVertexOfKey = Dictionary #integer
        local uvVertices = #()
        local uvIndices = for m = 1 to uvKeys.count collect
        (
            local key = uvKeys[m]
            if hasDictValue uvVertexOfKey key then uvVertexOfKey[key]
            else (append uvVertices cornerUVs[m]; uvVertexOfKey[key] = uvVertices.count; uvVertices.count)
        )
        local materialOfIsland = #(3, 1, 2, 4, 4)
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
        local pivotShift = [0.0, 0.0, p.pivotZ]
        for i = 1 to points.count do points[i] -= pivotShift
        local capsuleMesh = trimesh()
        setMesh capsuleMesh vertices:points faces:triangles
        setNumTVerts capsuleMesh uvVertices.count
        for i = 1 to uvVertices.count do setTVert capsuleMesh i [uvVertices[i].x, uvVertices[i].y, 0.0]
        buildTVFaces capsuleMesh
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local quadIndex = (f + 1) / 2
            local isFirstHalf = (mod f 2) == 1
            setTVFace capsuleMesh f uvTriangles[f]
            setFaceSmoothGroup capsuleMesh f (if p.smooth then bit.shift 1 (faceParts[quadIndex] - 1) else 0)
            setFaceMatID capsuleMesh f materialOfIsland[faceIslands[quadIndex]]
            setEdgeVis capsuleMesh f 1 isFirstHalf
            setEdgeVis capsuleMesh f 2 true
            setEdgeVis capsuleMesh f 3 (not isFirstHalf)
        )
        capsuleMesh
    ),

    fn getCachedMesh p =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = p as string
        if not (hasDictValue meshCache cacheKey) do meshCache[cacheKey] = buildTriMesh p
        meshCache[cacheKey]
    ),

    -- plugin entry: any parameter values -> #(mesh copy, notes)
    fn buildCapsuleMesh radius height sides heightSegs hemisphereTop hemisphereBottom middle frontHalf backHalf capSlice uvBalance smooth pivot =
    (
        local resolved = resolveParams radius height sides heightSegs hemisphereTop hemisphereBottom middle frontHalf backHalf capSlice uvBalance smooth pivot
        lastNotes = resolved[2]
        #(copy (getCachedMesh resolved[1]), resolved[2])
    )
)

YT_QuadCapsuleCore = YT_QuadCapsuleTool()

plugin simpleObject YT_QuadCapsule
    name:"QuadCapsule"
    classID:#(0x7b2e91c4, 0x15d3a6f8)
    category:"YT_Tools"
    version:1
(
    local isFixingSides = false
    local adjustNotes = #()
    local quadCount = 0

    parameters main rollout:params
    (
        radius type:#worldUnits default:1.0 ui:spnRadius
        height type:#worldUnits default:2.0 ui:spnHeight
        sides type:#integer default:16 ui:spnSides
        heightSegs type:#integer default:4 ui:spnHeightSegs
        hemisphereTop type:#boolean default:true ui:chkHemisphereTop
        middle type:#boolean default:true ui:chkMiddle
        hemisphereBottom type:#boolean default:true ui:chkHemisphereBottom
        frontHalf type:#boolean default:true ui:chkFrontHalf
        backHalf type:#boolean default:true ui:chkBackHalf
        capSlice type:#boolean default:true ui:chkCapSlice
        uvBalance type:#float default:0.5 ui:spnBalance
        smooth type:#boolean default:true ui:chkSmooth
        pivotMode type:#integer default:5 ui:rdoPivot

        on sides set value do
        (
            if not isFixingSides do
            (
                local snappedSides = YT_QuadCapsuleCore.getSnappedSides value
                if snappedSides != value do (isFixingSides = true; sides = snappedSides; isFixingSides = false)
            )
        )
    )

    rollout params "QuadCapsule v1.2.0"
    (
        group "Size"
        (
            spinner spnRadius "Radius:" type:#worldunits range:[0, 1e9, 1.0]
            spinner spnHeight "Height:" type:#worldunits range:[0, 1e9, 2.0]
            label lblHeight "straight middle, 0 = sphere" align:#right
            spinner spnSides "Sides:" type:#integer range:[8, 256, 16] scale:8
            label lblSides "multiple of 8" align:#right
            spinner spnHeightSegs "Height segs:" type:#integer range:[1, 1000, 4]
        )
        group "Parts"
        (
            checkbox chkHemisphereTop "Top hemisphere"
            checkbox chkMiddle "Middle"
            checkbox chkHemisphereBottom "Bottom hemisphere"
            checkbox chkFrontHalf "Front half" across:2
            checkbox chkBackHalf "Back half"
            checkbox chkCapSlice "Close slice (one half)"
        )
        group "Pivot"
        (
            radiobuttons rdoPivot "" labels:#("Top end", "Top hemisphere centre", "Centre", "Bottom hemisphere centre", "Bottom end") columns:1 align:#left default:5
        )
        group "Surface"
        (
            spinner spnBalance "UV balance:" range:[0, 1, 0.5] scale:0.05
            label lblBalance "0 = angles, 1 = even texel" align:#right
            checkbox chkSmooth "Smooth"
        )
        label lblQuadCount "" align:#left
        label lblAdjusted "" align:#left
        edittext edtNotes "" height:70 readOnly:true labelOnTop:true
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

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
            lblQuadCount.text = "Quads: " + (quadCount as string)
            lblAdjusted.text = "Auto-adjusted: " + (if adjustNotes.count == 0 then "nothing" else (adjustNotes.count as string))
            local text = ""
            for note in adjustNotes do
                for line in (getWrappedLines note 24) do text += line + "\r\n"
            edtNotes.text = text
        )
        on params open do try (showNotes()) catch ()
    )

    on buildMesh do
    (
        local result = try (YT_QuadCapsuleCore.buildCapsuleMesh radius height sides heightSegs hemisphereTop \
                hemisphereBottom middle frontHalf backHalf capSlice uvBalance smooth pivotMode) \
            catch (YT_QuadCapsuleCore.lastError = getCurrentException(); #(trimesh(), #("Unexpected error: " + YT_QuadCapsuleCore.lastError)))
        adjustNotes = result[2]
        mesh = result[1]
        quadCount = mesh.numfaces / 2
        try (if params.open do params.showNotes()) catch ()
    )

    tool create
    (
        on mousePoint click do case click of
        (
            1: nodeTM.translation = gridPoint
            3: #stop
        )
        on mouseMove click do case click of
        (
            2: (radius = length gridDist; height = 0.0)
            3: height = amax 0.0 gridDist.z
        )
    )
)
