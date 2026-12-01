/*  ==========================================================================
    QuadBox  v1.1.0  (2026-12-01)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad box in two shapes.
        cornerRadius = 0 : box with every edge chamfered (flat) or rounded
            (fillet); the corners are quad patches, no triangles, no poles.
        cornerRadius > 0 : rounded rectangle (plan) extruded by the height,
            the top / bottom rim chamfered or filleted; quad-grid caps.
        chamferRadius = 0 gives sharp edges. Cube mode keeps width, length,
        height (and their segments) equal. Top / bottom can be open. Pivot at
        the bottom, centre or top. UVs fill 0..1 with even texel density,
        smoothing groups keep hard edges sharp. Material IDs follow the shared
        pattern (PRINCIPLES.md section 14), each one adjustable, matIds:false = all 1:
          1 top, 2 bottom, 3 wall (all sides), 5 chamfer, 6 chamfer corners (box only)
        Panel: rollouts Caps, Chamfer, Rounded corners; closed: Support loops,
        Pivot (1 bottom, 2 centre, 3 top), Material IDs, Notes.
        Convert to Editable Poly gives pure quads. Parameters cannot break the
        mesh: conflicting values are adjusted and listed in the panel.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools > QuadBox:
        click the centre, drag the base, click, move the mouse for the height,
        click (in cube mode the second click finishes).
        chamferSegs works like the Chamfer modifier: 0 = one flat segment, n = n + 1 segments.
        supportLoops adds an edge loop loopInset away from every edge (holds the shape under TurboSmooth).
        From a script: YT_QuadBox width:20 length:10 height:5 chamferRadius:1 chamferSegs:3
                       YT_QuadBox width:20 length:20 height:20 chamferRadius:2 chamferSegs:0 supportLoops:true loopInset:0.5
                       YT_QuadBox cube:true width:10 chamferRadius:2
                       YT_QuadBox width:30 length:20 height:4 cornerRadius:5 chamferRadius:1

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

global YT_QuadBoxCore

-- isRound: rounded-rectangle shape (cornerRadius > chamferRadius); otherwise the chamfered box lattice.
-- chamferSegs (resolved): box -> segments per face half of an edge (fillet) or 1 (flat); round shape -> profile segments.
-- The user parameter chamferSegs works like the Chamfer modifier: 0 = one flat segment, n = n + 1 rounded segments.
-- loopX / loopY / loopZ / loopCap: support loop inset per axis (box) or wall / cap (round shape); 0 = none.
-- cornerHalfSegs: round shape -> corner arc has 2 x this many segments.
struct YT_QuadBoxParams (width, length, height, widthSegs, lengthSegs, heightSegs, capTop, capBottom,
    chamferRadius, chamferSegs, isFlat, cornerRadius, cornerHalfSegs, isRound, innerX, innerY, pivotMode,
    loopX, loopY, loopZ, loopCap, matIdTable)

-- quad collector shared by both builders; vertices are welded by integer id
struct YT_QuadBoxCollector
(
    vertexOfId, points, quadIndices, cornerUVs, uvKeys, faceIslands, faceParts, faceKinds,

    -- island: UV island; part: smoothing group part; kind: material part (1 top, 2 bottom, 3 wall, 5 chamfer, 6 corner)
    fn addQuad ids pts uvs island part seamSide kind =
    (
        for c = 1 to 4 do
        (
            local id = ids[c]
            local vertexIndex
            if hasDictValue vertexOfId id then vertexIndex = vertexOfId[id]
            else (append points pts[c]; vertexIndex = points.count; vertexOfId[id] = vertexIndex)
            append quadIndices vertexIndex
            append cornerUVs uvs[c]
            append uvKeys (((vertexIndex * 8 + island) * 2) + seamSide[c])
        )
        append faceIslands island
        append faceParts part
        append faceKinds kind
    )
)

-- plan layout of the rounded rectangle: a grid (0..gx, 0..gy) whose border is the outline ring
struct YT_QuadBoxPlan
(
    k, nx, ny, ax, ay, gx, gy, ringCount,
    loopInset = 0.0,

    xStations, yStations,

    -- straight-part position of grid column / row index (stations include the support loops)
    fn getStraight index stations = stations[index - k + 1],

    -- quarter disc of radius r over a kk x kk grid (Coons patch); tx, ty count from the straight part
    fn getCornerPatch tx ty r kk =
    (
        local u = 1.0 * tx / kk
        local v = 1.0 * ty / kk
        local leftEdge = [0.0, v * r]
        local rightEdge = r * [cos (45.0 * v), sin (45.0 * v)]
        local bottomEdge = [u * r, 0.0]
        local topEdge = r * [sin (45.0 * u), cos (45.0 * u)]
        local c11 = r * [cos 45.0, sin 45.0]
        (1 - u) * leftEdge + u * rightEdge + (1 - v) * bottomEdge + v * topEdge \
            - ((1 - u) * v * [0.0, r] + u * (1 - v) * [r, 0.0] + u * v * c11)
    ),

    -- radial position of ring t (0..k) inside the corner zone; with a support loop ring k - 1 sits loopInset inside
    fn getRadial t r =
    (
        if loopInset > 0 and k >= 2 and t < k then (r - loopInset) * t / (k - 1)
        else r * t / k
    ),

    -- grid point (i, j) of a plan outline with corner radius r, as Point2
    fn getPlanPoint i j r =
    (
        local zx = if i < k then -1 else if i > k + nx then 1 else 0
        local zy = if j < k then -1 else if j > k + ny then 1 else 0
        local tx = if zx < 0 then k - i else if zx > 0 then i - k - nx else 0
        local ty = if zy < 0 then k - j else if zy > 0 then j - k - ny else 0
        if zx != 0 and zy != 0 then
        (
            -- support loop: the inner (k-1) x (k-1) patch is the corner of an outline loopInset smaller
            local patch = if loopInset > 0 and k >= 2 and tx < k and ty < k \
                then getCornerPatch tx ty (r - loopInset) (k - 1) else getCornerPatch tx ty r k
            [zx * (ax + patch.x), zy * (ay + patch.y)]
        )
        else
        (
            local x = if zx != 0 then zx * (ax + getRadial tx r) else getStraight i xStations
            local y = if zy != 0 then zy * (ay + getRadial ty r) else getStraight j yStations
            [x, y]
        )
    ),

    fn isBorder i j = (i == 0 or j == 0 or i == gx or j == gy),

    -- border grid point -> ring index (0 = right side, lower end of its straight part, then CCW)
    fn getRingIndex i j =
    (
        local m = if i == gx then j - k
            else if j == gy then (gy - k) + (gx - i)
            else if i == 0 then (gy - k) + gx + (gy - j)
            else (gy - k) + gx + gy + i
        local wrapped = mod m ringCount
        if wrapped < 0 do wrapped += ringCount
        wrapped as integer
    ),

    fn getRingGrid m =
    (
        local s = (mod (m + k) ringCount) as integer
        if s < gy then [gx, s]
        else if s < gy + gx then [gx - (s - gy), gy]
        else if s < 2 * gy + gx then [0, gy - (s - gy - gx)]
        else [s - 2 * gy - gx, 0]
    ),

    fn getRingPoint m r = (local ij = getRingGrid m; getPlanPoint (ij.x as integer) (ij.y as integer) r)
)

struct YT_QuadBoxTool
(
    toolName = "QuadBox",
    version = "1.1.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    minSize = 1e-4,
    maxAbsValue = 1e9,
    maxAspect = 10000.0,
    minEdgeFraction = 1e-5,
    minChamferFraction = 0.002,
    uvGap = 0.02,
    maxCachedMeshes = 12,
    meshCache = undefined,
    lastNotes = #(),
    lastError = undefined,

    -- guards ----------------------------------------------------------------

    fn getUsableNumber value fallback label notes =
    (
        if not (isKindOf value Number) or not (bit.isFinite (value as float)) then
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

    fn getSize value fallback label notes =
    (
        local v = (getUsableNumber value fallback label notes) as float
        if v < 0 do (append notes (label + " negative -> " + ((-v) as string)); v = -v)
        if v < minSize do (append notes (label + " too small -> 0.0001"); v = minSize)
        v
    ),

    fn getCount value fallback lo hi label notes =
    (
        local v = getUsableNumber value fallback label notes
        local n = amin hi (amax lo ((floor (v + 0.5)) as integer))
        if n != value do append notes (label + " -> " + (n as string))
        n
    ),

    -- segments of a straight run; 0 when the run has (almost) no length
    fn getRunSegs runLength segs minEdge label notes =
    (
        if runLength < minEdge then 0
        else
        (
            local n = segs
            while n > 1 and runLength / n < minEdge do n -= 1
            if n != segs do append notes (label + " -> " + (n as string) + " (too thin)")
            n
        )
    ),

    -- any values -> #(YT_QuadBoxParams, notes); the result always builds a valid mesh
    fn resolveParams width length height widthSegs lengthSegs heightSegs cube capTop capBottom chamferRadius chamferSegs cornerRadius cornerSegs pivotMode supportLoops loopInset =
    (
        local notes = #()
        cube = cube == true
        capTop = capTop == true
        capBottom = capBottom == true
        local w = getSize width 1.0 "width" notes
        local l = getSize length 1.0 "length" notes
        local h = getSize height 1.0 "height" notes
        if cube do l = h = w
        local maxDim = amax w l h
        local floorDim = maxDim / maxAspect
        if w < floorDim do (w = floorDim; append notes ("width -> " + (w as string) + " (at least 1/10000 of the largest size)"))
        if l < floorDim do (l = floorDim; append notes ("length -> " + (l as string) + " (at least 1/10000 of the largest size)"))
        if h < floorDim do (h = floorDim; append notes ("height -> " + (h as string) + " (at least 1/10000 of the largest size)"))
        local minEdge = minEdgeFraction * maxDim
        local minDim = amin w l h

        local nx = getCount widthSegs 1 1 1000 "width segs" notes
        local ny = if cube then nx else getCount lengthSegs 1 1 1000 "length segs" notes
        local nz = if cube then nx else getCount heightSegs 1 1 1000 "height segs" notes
        local chamferCount = getCount chamferSegs 4 0 64 "chamfer segs" notes
        local cornerCount = getCount cornerSegs 8 2 512 "corner segs" notes
        if (mod cornerCount 2) != 0 do (cornerCount += 1; append notes ("corner segs -> " + (cornerCount as string) + " (even)"))
        local pivot = getCount pivotMode 1 1 3 "pivot mode" notes

        -- chamfer
        local ends = (if capTop then 1 else 0) + (if capBottom then 1 else 0)
        local c = (getUsableNumber chamferRadius 0.0 "chamfer radius" notes) as float
        if c < 0 do (append notes ("chamfer radius negative -> " + ((-c) as string)); c = -c)
        local cMax = amin (w / 2.0) (l / 2.0)
        if ends > 0 do cMax = amin cMax (h / ends)
        if c > 0 and c < amax (minChamferFraction * minDim) (2 * minEdge) do
        (
            append notes "chamfer radius too small -> 0 (sharp)"
            c = 0.0
        )
        if c > cMax then
        (
            c = cMax
            append notes ("chamfer radius -> " + (c as string) + " (must fit into the box)")
        )
        else if c > cMax - minEdge do c = cMax

        -- corner radius: > chamfer -> rounded rectangle shape, otherwise the chamfered box
        local r = (getUsableNumber cornerRadius 0.0 "corner radius" notes) as float
        if r < 0 do (append notes ("corner radius negative -> " + ((-r) as string)); r = -r)
        local isRound = false
        if r > 0 do
        (
            local rMax = amin (w / 2.0) (l / 2.0)
            if r > rMax then
            (
                r = rMax
                append notes ("corner radius -> " + (r as string) + " (half of width / length)")
            )
            else if r > rMax - minEdge do r = rMax
            if r < c then
            (
                append notes ("corner radius -> " + (c as string) + " (at least the chamfer radius)")
                r = c
            )
            else if r - c < amax (2 * minEdge) (minChamferFraction * minDim) then
            (
                if c == 0 then append notes "corner radius too small -> 0 (sharp)"
                r = c
            )
            else isRound = true
        )
        if not isRound do r = 0.0

        -- segments like the Chamfer modifier: 0 = one flat segment, n = n + 1 rounded segments
        local isFlat = chamferCount == 0
        chamferCount += 1
        local cornerHalf = cornerCount / 2

        -- support loops: requested inset distance (0 = off)
        local d = 0.0
        if supportLoops == true do
        (
            d = (getUsableNumber loopInset 0.0 "loop inset" notes) as float
            if d < 0 do (append notes ("loop inset negative -> " + ((-d) as string)); d = -d)
            if d < minEdge do (append notes "loop inset too small -> no support loops"; d = 0.0)
        )
        -- inset that fits into a run with loops at loopEnds ends (a middle part stays)
        fn fitLoop d run loopEnds minEdge label notes =
        (
            if d <= 0 or loopEnds == 0 then 0.0
            else
            (
                local fitted = amin d (run / (loopEnds + 1.0))
                if fitted < minEdge then (append notes ("loop inset (" + label + ") -> off (no room)"); 0.0)
                else
                (
                    if fitted < d do append notes ("loop inset (" + label + ") -> " + (fitted as string))
                    fitted
                )
            )
        )

        local innerX = 0.0
        local innerY = 0.0
        local loopX = 0.0
        local loopY = 0.0
        local loopZ = 0.0
        local loopCap = 0.0
        local wallHeight = h - c * ends
        if isRound then
        (
            -- profile segments: any count; corner arc: 2 x cornerHalf
            if c > 0 and not isFlat do
            (
                local requested = chamferCount
                while chamferCount > 2 and 2.0 * c * (sin (45.0 / chamferCount)) < minEdge do chamferCount -= 1
                if chamferCount != requested do append notes ("chamfer segs -> " + ((chamferCount - 1) as string) + " (too small)")
            )
            local innerR = r - c
            if d > 0 and ends > 0 and cornerHalf < 2 do
            (
                cornerHalf = 2
                append notes "corner segs -> 4 (support loops on the caps)"
            )
            local requestedHalf = cornerHalf
            while cornerHalf > 1 and (2.0 * innerR * (sin (22.5 / cornerHalf)) < minEdge or innerR / cornerHalf < minEdge) do cornerHalf -= 1
            if cornerHalf != requestedHalf do append notes ("corner segs -> " + ((2 * cornerHalf) as string) + " (too small)")
            innerX = w / 2.0 - r
            innerY = l / 2.0 - r
            if innerX < minEdge do innerX = 0.0
            if innerY < minEdge do innerY = 0.0
            nx = getRunSegs (2 * innerX) nx minEdge "width segs" notes
            ny = getRunSegs (2 * innerY) ny minEdge "length segs" notes
            loopZ = fitLoop d wallHeight ends minEdge "wall" notes
            if ends > 0 and cornerHalf >= 2 do loopCap = fitLoop d (innerR * 1.5) 2 minEdge "cap" notes
            -- vertical loops on the straight wall parts, next to where the rounded corners start
            if nx > 0 do loopX = fitLoop d (2 * innerX) 2 minEdge "width" notes
            if ny > 0 do loopY = fitLoop d (2 * innerY) 2 minEdge "length" notes
        )
        else
        (
            -- box lattice: a rounded edge needs an even segment count (two halves meet in quad corners)
            if c > 0 and not isFlat do
            (
                if (mod chamferCount 2) != 0 do
                (
                    chamferCount += 1
                    append notes ("chamfer segs -> " + ((chamferCount - 1) as string) + " (odd: even segment count for quad corners)")
                )
                local half = chamferCount / 2
                local requestedHalf = half
                while half > 1 and 2.0 * c * (sin (22.5 / half)) < minEdge do half -= 1
                if half != requestedHalf do append notes ("chamfer segs -> " + ((2 * half - 1) as string) + " (too small)")
                chamferCount = half
            )
            if isFlat do chamferCount = 1
            nx = getRunSegs (w - 2 * c) nx minEdge "width segs" notes
            ny = getRunSegs (l - 2 * c) ny minEdge "length segs" notes
            loopX = fitLoop d (w - 2 * c) 2 minEdge "width" notes
            loopY = fitLoop d (l - 2 * c) 2 minEdge "length" notes
            loopZ = fitLoop d wallHeight ends minEdge "height" notes
        )
        if c == 0 do (chamferCount = 1; isFlat = true)
        nz = getRunSegs wallHeight nz minEdge "height segs" notes

        local resolved = YT_QuadBoxParams width:w length:l height:h widthSegs:nx lengthSegs:ny heightSegs:nz \
            capTop:capTop capBottom:capBottom chamferRadius:c chamferSegs:chamferCount isFlat:isFlat \
            cornerRadius:r cornerHalfSegs:cornerHalf isRound:isRound innerX:innerX innerY:innerY pivotMode:pivot \
            loopX:loopX loopY:loopY loopZ:loopZ loopCap:loopCap
        #(resolved, notes)
    ),

    -- shared ------------------------------------------------------------------

    fn newCollector =
        YT_QuadBoxCollector vertexOfId:(Dictionary #integer) points:#() quadIndices:#() cornerUVs:#() \
            uvKeys:#() faceIslands:#() faceParts:#() faceKinds:#(),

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

    -- box lattice -----------------------------------------------------------

    -- stations along one axis: #(positions, unwrapped positions, innerLo, innerHi)
    fn buildStations start size c0 c1 segs half isFlat loop0 loop1 =
    (
        local lo = start + c0
        local hi = start + size - c1
        if segs == 0 do (local mid = 0.5 * (lo + hi); lo = hi = mid)
        fn getTau t half isFlat = if t == half then 1.0 else if isFlat then 1.0 * t / half else tan (45.0 * t / half)
        fn getArc t c half isFlat =
        (
            local tau = if t == half then 1.0 else 1.0 * t / half
            if isFlat then (sqrt 2.0) * c * tau / (1.0 + tau) else c * (degToRad (45.0 * t / half))
        )
        local positions = #()
        local unwrapped = #()
        if c0 > 0 do for t = half to 1 by -1 do
        (
            append positions (lo - c0 * (getTau t half isFlat))
            append unwrapped (lo - getArc t c0 half isFlat)
        )
        -- support loops sit loop0 / loop1 inside the straight part
        local a = lo + loop0
        local b = hi - loop1
        if loop0 > 0 do (append positions lo; append unwrapped lo)
        for i = 0 to segs do
        (
            local x = if segs == 0 then a else a + (b - a) * i / segs
            append positions x
            append unwrapped x
        )
        if loop1 > 0 do (append positions hi; append unwrapped hi)
        if c1 > 0 do for t = 1 to half do
        (
            append positions (hi + c1 * (getTau t half isFlat))
            append unwrapped (hi + getArc t c1 half isFlat)
        )
        #(positions, unwrapped, lo, hi)
    ),

    -- UV islands: 1 top, 2 bottom, 3 front (-Y), 4 right (+X), 5 back (+Y), 6 left (-X)
    -- parts (material ID table index): 1 top, 2 bottom, 3 wall, 5 chamfer, 6 chamfer corner
    fn buildLatticeData p =
    (
        local c = p.chamferRadius
        local half = p.chamferSegs
        local isFlat = p.isFlat
        local sx = buildStations (-p.width / 2.0) p.width c c p.widthSegs half isFlat p.loopX p.loopX
        local sy = buildStations (-p.length / 2.0) p.length c c p.lengthSegs half isFlat p.loopY p.loopY
        local sz = buildStations 0.0 p.height (if p.capBottom then c else 0.0) (if p.capTop then c else 0.0) p.heightSegs half isFlat \
            (if p.capBottom then p.loopZ else 0.0) (if p.capTop then p.loopZ else 0.0)
        local xs = sx[1]
        local ys = sy[1]
        local zs = sz[1]
        local ux = sx[2]
        local uy = sy[2]
        local uz = sz[2]
        local lastX = xs.count - 1
        local lastY = ys.count - 1
        local lastZ = zs.count - 1
        local strideY = xs.count
        local strideZ = xs.count * ys.count
        local inLo = [sx[3], sy[3], sz[3]]
        local inHi = [sx[4], sy[4], sz[4]]
        local part = if c > 0 and not isFlat then 1 else 0

        fn getLatticePoint i j k xs ys zs inLo inHi c isFlat =
        (
            local pt = [xs[i + 1], ys[j + 1], zs[k + 1]]
            if c <= 0 then pt
            else
            (
                local inner = [amin inHi.x (amax inLo.x pt.x), amin inHi.y (amax inLo.y pt.y), amin inHi.z (amax inLo.z pt.z)]
                local e = pt - inner
                local n = if isFlat then (abs e.x) + (abs e.y) + (abs e.z) else length e
                if n < 1e-12 then pt else inner + e * (c / n)
            )
        )

        -- 1 where a lattice cell lies in a chamfer zone of that axis
        local chamX = for i = 0 to lastX - 1 collect (if c > 0 and (i < half or i >= lastX - half) then 1 else 0)
        local chamY = for j = 0 to lastY - 1 collect (if c > 0 and (j < half or j >= lastY - half) then 1 else 0)
        local chamZ = for k = 0 to lastZ - 1 collect \
            (if c > 0 and ((p.capBottom and k < half) or (p.capTop and k >= lastZ - half)) then 1 else 0)
        -- part of a cell: no chamfer axis -> the face's own part, one -> chamfer (5), two -> chamfer corner (6)
        fn getCellKind facePart chamferCount = (if chamferCount == 0 then facePart else if chamferCount == 1 then 5 else 6)

        local data = newCollector()
        local noSeam = #(0, 0, 0, 0)
        -- one face: corners as #(i, j, k) lattice indices, uv as Point2
        fn addFace data corners uvs island part kind xs ys zs inLo inHi c isFlat strideY strideZ noSeam getLatticePoint =
        (
            local ids = for q in corners collect (q[1] + q[2] * strideY + q[3] * strideZ)
            local pts = for q in corners collect (getLatticePoint q[1] q[2] q[3] xs ys zs inLo inHi c isFlat)
            data.addQuad ids pts uvs island part noSeam kind
        )

        -- top (+Z) / bottom (-Z)
        for isTop in #(true, false) where (if isTop then p.capTop else p.capBottom) do
        (
            local k = if isTop then lastZ else 0
            for i = 0 to lastX - 1 do for j = 0 to lastY - 1 do
            (
                local corners = #(#(i, j, k), #(i + 1, j, k), #(i + 1, j + 1, k), #(i, j + 1, k))
                if not isTop do corners = #(corners[1], corners[4], corners[3], corners[2])
                local uvs = for q in corners collect [ux[q[1] + 1], (if isTop then uy[q[2] + 1] else -uy[q[2] + 1])]
                local kind = getCellKind (if isTop then 1 else 2) (chamX[i + 1] + chamY[j + 1])
                addFace data corners uvs (if isTop then 1 else 2) part kind xs ys zs inLo inHi c isFlat strideY strideZ noSeam getLatticePoint
            )
        )
        -- right (+X) / left (-X)
        for isRight in #(true, false) do
        (
            local i = if isRight then lastX else 0
            for j = 0 to lastY - 1 do for k = 0 to lastZ - 1 do
            (
                local corners = #(#(i, j, k), #(i, j + 1, k), #(i, j + 1, k + 1), #(i, j, k + 1))
                if not isRight do corners = #(corners[1], corners[4], corners[3], corners[2])
                local uvs = for q in corners collect [(if isRight then uy[q[2] + 1] else -uy[q[2] + 1]), uz[q[3] + 1]]
                local kind = getCellKind 3 (chamY[j + 1] + chamZ[k + 1])
                addFace data corners uvs (if isRight then 4 else 6) part kind xs ys zs inLo inHi c isFlat strideY strideZ noSeam getLatticePoint
            )
        )
        -- back (+Y) / front (-Y)
        for isBack in #(true, false) do
        (
            local j = if isBack then lastY else 0
            for i = 0 to lastX - 1 do for k = 0 to lastZ - 1 do
            (
                local corners = #(#(i, j, k), #(i, j, k + 1), #(i + 1, j, k + 1), #(i + 1, j, k))
                if not isBack do corners = #(corners[1], corners[4], corners[3], corners[2])
                local uvs = for q in corners collect [(if isBack then -ux[q[1] + 1] else ux[q[1] + 1]), uz[q[3] + 1]]
                local kind = getCellKind 3 (chamX[i + 1] + chamZ[k + 1])
                addFace data corners uvs (if isBack then 5 else 3) part kind xs ys zs inLo inHi c isFlat strideY strideZ noSeam getLatticePoint
            )
        )
        data
    ),

    -- rounded rectangle sweep -------------------------------------------------

    -- profile levels bottom -> top as Point2 (inset from the outline, z); #(levels, bottomRows, topRows)
    fn buildProfile p =
    (
        local cr = p.chamferRadius
        local segs = p.chamferSegs
        local chamferBottom = cr > 0 and p.capBottom
        local chamferTop = cr > 0 and p.capTop
        local levels = #()
        if chamferBottom do for k = 0 to segs - 1 do
        (
            local phi = -90.0 + 90.0 * k / segs
            append levels (if k > 0 then [cr - cr * (cos phi), cr + cr * (sin phi)] else [cr, 0.0])
        )
        local wallBottom = if chamferBottom then cr else 0.0
        local wallTop = if chamferTop then p.height - cr else p.height
        local rows = p.heightSegs
        -- support loops sit loopZ inside the wall at each closed end
        local loopBottom = if p.capBottom then p.loopZ else 0.0
        local loopTop = if p.capTop then p.loopZ else 0.0
        local a = wallBottom + loopBottom
        local b = wallTop - loopTop
        if loopBottom > 0 do append levels [0.0, wallBottom]
        for k = 0 to rows do append levels [0.0, (if k < rows then a + (b - a) * k / rows else b)]
        if loopTop > 0 do append levels [0.0, wallTop]
        if chamferTop do for k = 1 to segs do
        (
            local phi = 90.0 * k / segs
            append levels (if k < segs then [cr - cr * (cos phi), p.height - cr + cr * (sin phi)] else [cr, p.height])
        )
        #(levels, (if chamferBottom then segs else 0), (if chamferTop then segs else 0))
    ),

    -- islands: 1 wall, 2 top, 3 bottom -> material IDs 3, 1, 2
    -- smoothing parts: 1 wall (+ fillets), 2 bottom flat chamfer, 3 top flat chamfer, 4 top cap, 5 bottom cap
    fn buildRoundData p =
    (
        local k = p.cornerHalfSegs
        -- straight part of each side; vertical support loops sit loopX / loopY inside its ends
        fn getStraightStations half segs loop =
        (
            if segs == 0 then #(0.0)
            else
            (
                local stations = #()
                local a = -half + loop
                local b = half - loop
                if loop > 0 do append stations (-half)
                for i = 0 to segs do append stations (a + (b - a) * i / segs)
                if loop > 0 do append stations half
                stations
            )
        )
        local xStations = getStraightStations p.innerX p.widthSegs p.loopX
        local yStations = getStraightStations p.innerY p.lengthSegs p.loopY
        local nx = xStations.count - 1
        local ny = yStations.count - 1
        local gx = 2 * k + nx
        local gy = 2 * k + ny
        local plan = YT_QuadBoxPlan k:k nx:nx ny:ny ax:p.innerX ay:p.innerY gx:gx gy:gy ringCount:(2 * gx + 2 * gy) \
            loopInset:p.loopCap xStations:xStations yStations:yStations
        local ringCount = plan.ringCount
        local profileData = buildProfile p
        local levels = profileData[1]
        local bottomRows = profileData[2]
        local topRows = profileData[3]
        local rowCount = levels.count - 1
        local isFillet = not p.isFlat
        local r = p.cornerRadius
        local gridBase = (rowCount + 1) * ringCount
        local gridSize = (gx + 1) * (gy + 1)

        -- unwrapped coordinates: along the outline (u) and along the profile (v)
        local ringU = #(0.0)
        local prev = plan.getRingPoint 0 r
        for m = 1 to ringCount do
        (
            local cur = plan.getRingPoint (if m == ringCount then 0 else m) r
            append ringU (ringU[m] + (distance prev cur))
            prev = cur
        )
        local levelV = #(0.0)
        for i = 1 to rowCount do append levelV (levelV[i] + (distance levels[i] levels[i + 1]))

        local data = newCollector()
        fn getWallPoint plan levels r level m = (local xy = plan.getRingPoint m (r - levels[level + 1].x); [xy.x, xy.y, levels[level + 1].y])

        -- wall and rim chamfers
        for i = 0 to rowCount - 1 do
        (
            local rowKind = if i < bottomRows then 2 else if i >= rowCount - topRows then 3 else 1
            local part = if isFillet or rowKind == 1 then 1 else rowKind
            for m = 0 to ringCount - 1 do
            (
                local m1 = if m + 1 == ringCount then 0 else m + 1
                local farSide = if m + 1 == ringCount then 1 else 0
                local ids = #(i * ringCount + m, i * ringCount + m1, (i + 1) * ringCount + m1, (i + 1) * ringCount + m)
                local pts = #(getWallPoint plan levels r i m, getWallPoint plan levels r i m1,
                    getWallPoint plan levels r (i + 1) m1, getWallPoint plan levels r (i + 1) m)
                local uvs = #([ringU[m + 1], levelV[i + 1]], [ringU[m + 2], levelV[i + 1]], [ringU[m + 2], levelV[i + 2]], [ringU[m + 1], levelV[i + 2]])
                data.addQuad ids pts uvs 1 part #(0, farSide, farSide, 0) (if rowKind == 1 then 3 else 5)
            )
        )

        -- caps: grid inside the top / bottom ring
        for isTop in #(true, false) where (if isTop then p.capTop else p.capBottom) do
        (
            local level = if isTop then rowCount else 0
            local capR = r - levels[level + 1].x
            local z = levels[level + 1].y
            local hasChamfer = (if isTop then topRows else bottomRows) > 0
            local part = if hasChamfer and isFillet then 1 else (if isTop then 4 else 5)
            local island = if isTop then 2 else 3
            fn getCapId plan level ringCount gridBase gridSize isTop i j =
                if plan.isBorder i j then level * ringCount + (plan.getRingIndex i j)
                else gridBase + (if isTop then gridSize else 0) + i * (plan.gy + 1) + j
            for i = 0 to gx - 1 do for j = 0 to gy - 1 do
            (
                local cell = #([i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1])
                if not isTop do cell = #(cell[1], cell[4], cell[3], cell[2])
                local ids = for q in cell collect (getCapId plan level ringCount gridBase gridSize isTop (q.x as integer) (q.y as integer))
                local xys = for q in cell collect (plan.getPlanPoint (q.x as integer) (q.y as integer) capR)
                local pts = for xy in xys collect [xy.x, xy.y, z]
                local uvs = for xy in xys collect (if isTop then xy else [xy.x, -xy.y])
                data.addQuad ids pts uvs island part #(0, 0, 0, 0) (if isTop then 1 else 2)
            )
        )
        data
    ),

    -- mesh ------------------------------------------------------------------

    fn buildTriMesh p =
    (
        local data = if p.isRound then buildRoundData p else buildLatticeData p
        local faceKinds = data.faceKinds
        local points = data.points
        local quadIndices = data.quadIndices
        local cornerUVs = packIslandsUV data.cornerUVs data.faceIslands
        local uvKeys = data.uvKeys
        local faceIslands = data.faceIslands
        local faceParts = data.faceParts
        local quadCount = faceIslands.count

        -- pivot: 1 bottom, 2 centre, 3 top
        local zShift = if p.pivotMode == 2 then p.height / 2.0 else if p.pivotMode == 3 then p.height else 0.0
        if zShift != 0 do for i = 1 to points.count do points[i] = points[i] - [0, 0, zShift]

        local uvVertexOfKey = Dictionary #integer
        local uvVertices = #()
        local uvIndices = for m = 1 to uvKeys.count collect
        (
            local key = uvKeys[m]
            if hasDictValue uvVertexOfKey key then uvVertexOfKey[key]
            else (append uvVertices cornerUVs[m]; uvVertexOfKey[key] = uvVertices.count; uvVertices.count)
        )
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
        local boxMesh = trimesh()
        setMesh boxMesh vertices:points faces:triangles
        setNumTVerts boxMesh uvVertices.count
        for i = 1 to uvVertices.count do setTVert boxMesh i [uvVertices[i].x, uvVertices[i].y, 0.0]
        buildTVFaces boxMesh
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local quadIndex = (f + 1) / 2
            local isFirstHalf = (mod f 2) == 1
            local part = faceParts[quadIndex]
            setTVFace boxMesh f uvTriangles[f]
            setFaceSmoothGroup boxMesh f (if part == 0 then 0 else bit.shift 1 (part - 1))
            setFaceMatID boxMesh f p.matIdTable[faceKinds[quadIndex]]
            setEdgeVis boxMesh f 1 isFirstHalf
            setEdgeVis boxMesh f 2 true
            setEdgeVis boxMesh f 3 (not isFirstHalf)
        )
        boxMesh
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
            if not (isKindOf v Number) or not (bit.isFinite (v as float)) then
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

    fn getCachedMesh p =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = p as string
        if not (hasDictValue meshCache cacheKey) do meshCache[cacheKey] = buildTriMesh p
        meshCache[cacheKey]
    ),

    -- plugin entry: any parameter values -> #(mesh copy, notes)
    -- matIdTable: IDs of the parts #(top, bottom, wall, slice, chamfer, chamfer corner), or undefined = all ID 1
    fn buildBoxMesh width length height widthSegs lengthSegs heightSegs cube capTop capBottom chamferRadius chamferSegs cornerRadius cornerSegs pivotMode supportLoops loopInset matIdTable =
    (
        local resolved = resolveParams width length height widthSegs lengthSegs heightSegs cube capTop capBottom \
            chamferRadius chamferSegs cornerRadius cornerSegs pivotMode supportLoops loopInset
        resolved[1].matIdTable = getMatIdTable matIdTable resolved[2]
        lastNotes = resolved[2]
        #(copy (getCachedMesh resolved[1]), resolved[2])
    )
)

YT_QuadBoxCore = YT_QuadBoxTool()

-- reloading the script while the Modify panel is open can leave the rollouts drawn with a stale layout
-- (clipped spinners): the panel is closed while the plugin is redefined and opened again at the end of the file
global YT_QuadPrimitivesReopenModify = try (getCommandPanelTaskMode() == #modify) catch false
if YT_QuadPrimitivesReopenModify do try (max create mode) catch ()

plugin simpleObject YT_QuadBox
    name:"QuadBox"
    classID:#(0x5a1e7c93, 0x2f4b8d61)
    category:"YT_Tools"
    version:2
(
    local isSyncing = false
    local adjustNotes = #()

    parameters main rollout:params
    (
        cube type:#boolean default:false ui:chkCube
        width type:#worldUnits default:1.0 ui:spnWidth
        length type:#worldUnits default:1.0 ui:spnLength
        height type:#worldUnits default:1.0 ui:spnHeight
        widthSegs type:#integer default:1 ui:spnWidthSegs
        lengthSegs type:#integer default:1 ui:spnLengthSegs
        heightSegs type:#integer default:1 ui:spnHeightSegs

        -- cube: sizes and segments stay equal
        on cube set value do
            if value and not isSyncing do (isSyncing = true; length = height = width; lengthSegs = heightSegs = widthSegs; isSyncing = false)
        on width set value do
            if cube and not isSyncing do (isSyncing = true; length = height = value; isSyncing = false)
        on length set value do
            if cube and not isSyncing do (isSyncing = true; width = height = value; isSyncing = false)
        on height set value do
            if cube and not isSyncing do (isSyncing = true; width = length = value; isSyncing = false)
        on widthSegs set value do
            if cube and not isSyncing do (isSyncing = true; lengthSegs = heightSegs = value; isSyncing = false)
        on lengthSegs set value do
            if cube and not isSyncing do (isSyncing = true; widthSegs = heightSegs = value; isSyncing = false)
        on heightSegs set value do
            if cube and not isSyncing do (isSyncing = true; widthSegs = lengthSegs = value; isSyncing = false)
    )

    parameters capsBlock rollout:rltCaps
    (
        capTop type:#boolean default:true ui:chkCapTop
        capBottom type:#boolean default:true ui:chkCapBottom
    )

    parameters chamferBlock rollout:rltChamfer
    (
        chamferRadius type:#worldUnits default:0.0 ui:spnChamferRadius
        chamferSegs type:#integer default:3 ui:spnChamferSegs
    )

    parameters cornersBlock rollout:rltCorners
    (
        cornerRadius type:#worldUnits default:0.0 ui:spnCornerRadius
        cornerSegs type:#integer default:8 ui:spnCornerSegs
    )

    parameters loopsBlock rollout:rltLoops
    (
        supportLoops type:#boolean default:false ui:chkSupportLoops
        loopInset type:#worldUnits default:0.02 ui:spnLoopInset
    )

    parameters pivotBlock rollout:rltPivot
    (
        pivotMode type:#integer default:1 ui:rdoPivot
    )

    parameters idsBlock rollout:rltIds
    (
        matIds type:#boolean default:true ui:chkMatIds
        matIdTop type:#integer default:1 ui:spnIdTop
        matIdBottom type:#integer default:2 ui:spnIdBottom
        matIdWall type:#integer default:3 ui:spnIdWall
        matIdChamfer type:#integer default:5 ui:spnIdChamfer
        matIdCorner type:#integer default:6 ui:spnIdCorner
    )

    rollout params "QuadBox v1.1.0"
    (
        checkbox chkCube "Cube (all sides equal)"
        spinner spnWidth "Width:" type:#worldunits range:[0, 1e9, 1.0]
        spinner spnLength "Length:" type:#worldunits range:[0, 1e9, 1.0]
        spinner spnHeight "Height:" type:#worldunits range:[-1e9, 1e9, 1.0]
        spinner spnWidthSegs "Width segs:" type:#integer range:[1, 1000, 1]
        spinner spnLengthSegs "Length segs:" type:#integer range:[1, 1000, 1]
        spinner spnHeightSegs "Height segs:" type:#integer range:[1, 1000, 1]
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

        -- cube: length and height follow the width
        fn refresh =
        (
            spnLength.enabled = spnHeight.enabled = spnLengthSegs.enabled = spnHeightSegs.enabled = not cube
        )
        on params open do try (refresh()) catch ()
        on chkCube changed value do try (refresh()) catch ()
    )

    rollout rltCaps "Caps"
    (
        checkbox chkCapTop "Top" across:2
        checkbox chkCapBottom "Bottom"
    )

    rollout rltChamfer "Chamfer"
    (
        spinner spnChamferRadius "Radius:" type:#worldunits range:[0, 1e9, 0.0]
        spinner spnChamferSegs "Segments:" type:#integer range:[0, 64, 3]
        label lblChamferHint1 "radius 0 = sharp" align:#right
        label lblChamferHint2 "segs 0 = flat" align:#right

        fn refresh = (spnChamferSegs.enabled = chamferRadius > 0)
        on rltChamfer open do try (refresh()) catch ()
        on spnChamferRadius changed value do try (refresh()) catch ()
    )

    rollout rltCorners "Rounded corners"
    (
        spinner spnCornerRadius "Radius:" type:#worldunits range:[0, 1e9, 0.0]
        spinner spnCornerSegs "Segments:" type:#integer range:[2, 512, 8] scale:2
        label lblCornerHint1 "0 = chamfered box" align:#right
        label lblCornerHint2 "> 0 = rounded plan" align:#right

        fn refresh = (spnCornerSegs.enabled = cornerRadius > 0)
        on rltCorners open do try (refresh()) catch ()
        on spnCornerRadius changed value do try (refresh()) catch ()
    )

    rollout rltLoops "Support loops" rolledUp:true
    (
        checkbox chkSupportLoops "Support loops (subdivision)"
        spinner spnLoopInset "Loop inset:" type:#worldunits range:[0, 1e9, 0.02]

        fn refresh = (spnLoopInset.enabled = supportLoops)
        on rltLoops open do try (refresh()) catch ()
        on chkSupportLoops changed value do try (refresh()) catch ()
    )

    rollout rltPivot "Pivot" rolledUp:true
    (
        radiobuttons rdoPivot "" labels:#("Bottom", "Centre", "Top") columns:3 align:#left
    )

    rollout rltIds "Material IDs" rolledUp:true
    (
        checkbox chkMatIds "Material IDs by part"
        spinner spnIdTop "Top:" type:#integer range:[1, 65535, 1]
        spinner spnIdBottom "Bottom:" type:#integer range:[1, 65535, 2]
        spinner spnIdWall "Wall:" type:#integer range:[1, 65535, 3]
        spinner spnIdChamfer "Chamfer:" type:#integer range:[1, 65535, 5]
        spinner spnIdCorner "Corners:" type:#integer range:[1, 65535, 6]
        label lblIdsOff "off: all faces ID 1" align:#right
        button btnResetIds "Reset" width:100

        -- a spinner is enabled only when its part is built
        fn refresh =
        (
            local hasCorners = chamferRadius > 0 and cornerRadius <= chamferRadius
            spnIdTop.enabled = matIds and capTop
            spnIdBottom.enabled = matIds and capBottom
            spnIdWall.enabled = matIds
            spnIdChamfer.enabled = matIds and chamferRadius > 0
            spnIdCorner.enabled = matIds and hasCorners
            btnResetIds.enabled = matIds
        )
        on rltIds open do try (refresh()) catch ()
        on chkMatIds changed value do try (refresh()) catch ()
        on btnResetIds pressed do
        (
            undo "Reset material IDs" on
            (
                local ids = YT_QuadBoxCore.defaultMatIds
                matIdTop = ids[1]
                matIdBottom = ids[2]
                matIdWall = ids[3]
                matIdChamfer = ids[5]
                matIdCorner = ids[6]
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

    -- keeps every open rollout in step with the parameters (disabled states, notes)
    fn refreshPanel =
    (
        try (if params.open do params.refresh()) catch ()
        try (if rltChamfer.open do rltChamfer.refresh()) catch ()
        try (if rltCorners.open do rltCorners.refresh()) catch ()
        try (if rltLoops.open do rltLoops.refresh()) catch ()
        try (if rltIds.open do rltIds.refresh()) catch ()
        try (if rltNotes.open do rltNotes.showNotes()) catch ()
    )

    on buildMesh do
    (
        local idTable = if matIds then #(matIdTop, matIdBottom, matIdWall, 4, matIdChamfer, matIdCorner) else undefined
        local result = try (YT_QuadBoxCore.buildBoxMesh width length height widthSegs lengthSegs heightSegs cube \
                capTop capBottom chamferRadius chamferSegs cornerRadius cornerSegs pivotMode supportLoops loopInset idTable) \
            catch (YT_QuadBoxCore.lastError = getCurrentException(); #(trimesh(), #("Unexpected error: " + YT_QuadBoxCore.lastError)))
        adjustNotes = result[2]
        mesh = result[1]
        refreshPanel()
    )

    tool create
    (
        on mousePoint click do case click of
        (
            1: nodeTM.translation = gridPoint
            2: if cube do #stop
            3: #stop
        )
        on mouseMove click do case click of
        (
            2:
            (
                local w = 2.0 * (abs gridDist.x)
                local l = 2.0 * (abs gridDist.y)
                if cube then width = amax w l
                else (width = w; length = l; height = 0.01 * (amax w l))
            )
            3: height = gridDist.z
        )
    )
)

if YT_QuadPrimitivesReopenModify do (YT_QuadPrimitivesReopenModify = false; try (max modify mode) catch ())
