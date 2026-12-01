/*  ==========================================================================
    QuadCylinder  v1.2.0  (2026-12-01)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad cylinder with quad-grid caps (no poles,
        no triangle fans), optional inset ring, flat chamfer or rounded fillet
        on the top / bottom edge, semi-cylinder with a quad flat face, open
        ends. UVs fill the whole 0..1 square with even texel density (wall,
        caps and flat face islands), smoothing groups keep hard edges sharp,
        support loops for subdivision, pivot bottom / centre / top,
        material IDs: 1 top cap, 2 bottom cap, 3 wall, 4 flat face, 5 chamfer.
        Convert to Editable Poly gives pure quads. Parameters cannot break the
        mesh: conflicting values are adjusted and listed in the panel.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools >
        QuadCylinder: click the centre, drag the radius, click, move the
        mouse for the height, click.
        To have it on every start, copy the file to
        %LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\
        From a script: YT_QuadCylinder radius:10 height:30 sides:32 chamferTop:true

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

global YT_QuadCylinderCore

-- chamferSegs here is the number of chamfer rows (the parameter + 1); loopTop / loopBottom: distance of the
-- cap support loop from the cap rim, 0 = none; wallLoopTop / wallLoopBottom: the same on the wall
struct YT_QuadCylinderParams (radius, height, sides, heightSegs, capTop, capBottom, inset, semi,
    chamferRadius, chamferSegs, chamferTop, chamferBottom, capRadiusTop, capRadiusBottom, insetTop,
    insetBottom, hasRing, loopTop = 0.0, loopBottom = 0.0, wallLoopTop = 0.0, wallLoopBottom = 0.0,
    pivotMode = 1, matIdTable = #(1, 1, 1, 1, 1, 1), sliceLoop = 0.0)

-- geometry of one build; point keys: #(1, ringLevel, angle, 0) wall ring, #(2, isTop, gi, gj) cap grid,
-- #(3, row, column, 0) inner point of the semi-cylinder flat face, #(4, isTop, angle, 0) cap support loop;
-- slice support loop (semi-cylinder, plane y = -sliceLoop): #(5, ringLevel, side, 0) on the wall,
-- #(6, isTop, side, 0) on the cap loop ring, #(7, isTop, gi, 0) on the cap grid; side 0 = x < 0, 1 = x > 0
struct YT_QuadCylinderLayout
(
    sides, g, height, rowCount, hasRing, capRadiusTop, capRadiusBottom, insetTop, insetBottom,
    columnCount, gridSide, gridBase, flatBase, cosTable, sinTable, profile, arcLength, cutBottom, cutTop,
    loopTop = 0.0, loopBottom = 0.0, loopBase = 0, sliceLoop = 0.0, sliceBase = 0,
    ringRoundness = 0.5,
    flatBlendPower = 2.0,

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

    fn getGridAngle gi gj =
    (
        if gi == g then wrapAngle gj
        else if gj == g then 2 * g - gi
        else if gi == -g then 4 * g - gj
        else wrapAngle (6 * g + gi)
    ),

    -- point on the cap grid border (inner border of the inset ring)
    fn getBorderPoint gi gj isTop =
    (
        local rho = if isTop then capRadiusTop - loopTop else capRadiusBottom - loopBottom
        local cs = getCosSin (getGridAngle gi gj)
        if not hasRing then [rho * cs.x, rho * cs.y]
        else
        (
            local innerRadius = rho - (if isTop then insetTop else insetBottom)
            local squareWeight = (1.0 - ringRoundness) / (g * (sqrt 2.0))
            [innerRadius * (squareWeight * gi + ringRoundness * cs.x), innerRadius * (squareWeight * gj + ringRoundness * cs.y)]
        )
    ),

    -- Coons patch over the border, computed in one quarter and mirrored
    fn getGridPoint gi gj isTop =
    (
        local ai = abs gi
        local aj = abs gj
        local xy
        if ai == g or aj == g then xy = getBorderPoint ai aj isTop
        else
        (
            local u = (ai + g) / (2.0 * g)
            local v = (aj + g) / (2.0 * g)
            local pL = getBorderPoint (-g) aj isTop
            local pR = getBorderPoint g aj isTop
            local pB = getBorderPoint ai (-g) isTop
            local pT = getBorderPoint ai g isTop
            local c00 = getBorderPoint (-g) (-g) isTop
            local c10 = getBorderPoint g (-g) isTop
            local c01 = getBorderPoint (-g) g isTop
            local c11 = getBorderPoint g g isTop
            local x = (1 - u) * pL.x + u * pR.x + (1 - v) * pB.x + v * pT.x \
                - ((1 - u) * (1 - v) * c00.x + u * (1 - v) * c10.x + (1 - u) * v * c01.x + u * v * c11.x)
            local y = (1 - u) * pL.y + u * pR.y + (1 - v) * pB.y + v * pT.y \
                - ((1 - u) * (1 - v) * c00.y + u * (1 - v) * c10.y + (1 - u) * v * c01.y + u * v * c11.y)
            xy = [x, y]
        )
        [(if gi > 0 then abs xy.x else if gi < 0 then -(abs xy.x) else 0.0),
         (if gj > 0 then abs xy.y else if gj < 0 then -(abs xy.y) else 0.0)]
    ),

    fn getWallKey i a = #(1, i, wrapAngle a, 0),

    -- slice support loop ------------------------------------------------------
    fn hasSliceLoop = sliceLoop > 0,

    -- point of a circle of radius rho on the loop plane y = -sliceLoop, on the left (side 0) or right side
    fn getSlicePlanePoint rho side z =
    (
        local x = sqrt (amax 0.0 (rho * rho - sliceLoop * sliceLoop))
        [(if side == 0 then -x else x), -sliceLoop, z]
    ),

    -- 0: the left end of the cut (angle sides / 2), 1: the right end (angle 0), -1: not on the cut
    fn getCutSide a = (local m = wrapAngle a; if m == sides / 2 then 0 else if m == 0 then 1 else -1),

    -- a point on the slice border moved onto the loop plane; any other key comes back as the same array
    fn getSliceLoopKey key =
    (
        if not (hasSliceLoop()) then key
        else if key[1] == 1 or key[1] == 4 then
        (
            local side = getCutSide key[3]
            if side < 0 then key else #((if key[1] == 1 then 5 else 6), key[2], side, 0)
        )
        else if key[1] == 2 and key[4] == 0 then #(7, key[2], key[3], 0)
        else key
    ),

    -- a quad next to the slice border: #(quad with its border points moved onto the loop plane, band quads
    -- between the border and the loop); the quad order (normal side) is kept
    fn getSliceLoopQuads keys =
    (
        local moved = for key in keys collect getSliceLoopKey key
        local quads = #(moved)
        for c = 1 to 4 do
        (
            local n = if c == 4 then 1 else c + 1
            -- a moved key has another key type (5, 6 or 7)
            if moved[c][1] != keys[c][1] and moved[n][1] != keys[n][1] do append quads #(keys[c], keys[n], moved[n], moved[c])
        )
        quads
    ),

    fn hasLoop isTop = (if isTop then loopTop else loopBottom) > 0,

    -- outer ring of the cap inside the rim: the support loop, or the rim itself
    fn getRimKey a isTop =
    (
        if hasLoop isTop then #(4, (if isTop then 1 else 0), wrapAngle a, 0)
        else getWallKey (if isTop then rowCount else 0) a
    ),

    fn getGridKey gi gj isTop =
    (
        if not hasRing and ((abs gi) == g or (abs gj) == g) then getRimKey (getGridAngle gi gj) isTop
        else #(2, (if isTop then 1 else 0), gi, gj)
    ),

    fn getKeyId key =
    (
        case key[1] of
        (
            1: key[2] * sides + key[3]
            2: gridBase + key[2] * gridSide * gridSide + (key[3] + g) * gridSide + (key[4] + g)
            4: loopBase + key[2] * sides + key[3]
            5: sliceBase + key[2] * 2 + key[3]
            6: sliceBase + 2 * (rowCount + 1) + key[2] * 2 + key[3]
            7: sliceBase + 2 * (rowCount + 1) + 4 + key[2] * gridSide + (key[3] + g)
            default: flatBase + key[2] * columnCount + key[3]
        )
    ),

    fn getFlatPoint i j =
    (
        local ringLevel = profile[i + 1]
        local f = ringLevel.y / height
        local mirrorJ = columnCount - 1 - j
        local nearJ = amin j mirrorJ
        local t = abs ((1 - f) * cutBottom[nearJ + 1] + f * cutTop[nearJ + 1])
        local w = t ^ flatBlendPower
        local z = (1.0 - w) * height * arcLength[i + 1] / arcLength[rowCount + 1] + w * ringLevel.y
        local signX = if j < mirrorJ then -1.0 else 1.0
        [(if j == mirrorJ then 0.0 else signX * t * ringLevel.x), 0.0, z]
    ),

    fn getKeyPoint key =
    (
        case key[1] of
        (
            1: (local ringLevel = profile[key[2] + 1]; local cs = getCosSin key[3]; [ringLevel.x * cs.x, ringLevel.x * cs.y, ringLevel.y])
            2: (local xy = getGridPoint key[3] key[4] (key[2] == 1); [xy.x, xy.y, (if key[2] == 1 then height else 0.0)])
            4:
            (
                local isTop = key[2] == 1
                local rho = if isTop then capRadiusTop - loopTop else capRadiusBottom - loopBottom
                local cs = getCosSin key[3]
                [rho * cs.x, rho * cs.y, (if isTop then height else 0.0)]
            )
            5: (local ringLevel = profile[key[2] + 1]; getSlicePlanePoint ringLevel.x key[3] ringLevel.y)
            6:
            (
                local isTop = key[2] == 1
                local rho = if isTop then capRadiusTop - loopTop else capRadiusBottom - loopBottom
                getSlicePlanePoint rho key[3] (if isTop then height else 0.0)
            )
            7: (local xy = getGridPoint key[3] 0 (key[2] == 1); [xy.x, -sliceLoop, (if key[2] == 1 then height else 0.0)])
            default: getFlatPoint key[2] key[3]
        )
    ),

    -- points where a cap is cut by the semi-cylinder plane, left to right along x
    fn getCutKeys isTop =
    (
        local ringLevel = if isTop then rowCount else 0
        local keys = #()
        if hasLoop isTop do append keys (getWallKey ringLevel (sides / 2))
        if hasRing do append keys (getRimKey (sides / 2) isTop)
        for gi = -g to g do append keys (getGridKey gi 0 isTop)
        if hasRing do append keys (getRimKey 0 isTop)
        if hasLoop isTop do append keys (getWallKey ringLevel 0)
        keys
    ),

    fn getCutFractions isTop =
    (
        local rho = if isTop then capRadiusTop else capRadiusBottom
        for key in getCutKeys isTop collect (getKeyPoint key).x / rho
    )
)

struct YT_QuadCylinderTool
(
    toolName = "QuadCylinder",
    version = "1.2.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    minSize = 1e-4,
    maxAbsValue = 1e9,
    maxAspect = 1000.0,
    minEdgeFraction = 1e-5,
    capKeepFraction = 0.05,
    wallKeepFraction = 0.02,
    innerKeepFraction = 0.15,
    -- a cap inset below this part of the radius is dropped (a sliver ring); measured from the radius, not the cap
    -- radius, so the chamfer never switches the inset ring (and the cap topology) on and off
    minInsetFraction = 0.01,
    minLoopFraction = 0.001,
    minChamferFraction = 0.005,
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

    fn getSnappedSides value =
    (
        local count = if (isKindOf value Number) and (bit.isFinite (value as float)) then amin 1e6 (amax (-1e6) value) else 16
        amin 1024 (amax 8 (8 * ((floor (count / 8.0 + 0.5)) as integer)))
    ),

    -- any values -> #(YT_QuadCylinderParams, notes); the result always builds a valid mesh
    fn resolveParams radius height sides heightSegs capTop capBottom inset semi chamferRadius chamferSegs chamferTop chamferBottom \
        supportLoops:false loopInset:0.0 pivotMode:1 =
    (
        local notes = #()
        capTop = capTop == true
        capBottom = capBottom == true
        semi = semi == true
        chamferTop = chamferTop == true
        chamferBottom = chamferBottom == true
        radius = getUsableNumber radius 1.0 "radius" notes
        height = getUsableNumber height 2.0 "height" notes
        sides = getUsableNumber sides 16 "sides" notes
        heightSegs = getUsableNumber heightSegs 1 "height segments" notes
        inset = getUsableNumber inset 0.0 "cap inset" notes
        chamferRadius = getUsableNumber chamferRadius 0.0 "chamfer radius" notes
        chamferSegs = getUsableNumber chamferSegs 3 "chamfer segments" notes
        loopInset = getUsableNumber loopInset 0.0 "loop inset" notes

        local r = radius as float
        if r < 0 do (append notes ("radius negative -> " + ((-r) as string)); r = -r)
        if r < minSize do (append notes "radius too small -> 0.0001"; r = minSize)
        local h = height as float
        if h < 0 do (append notes ("height negative -> " + ((-h) as string)); h = -h)
        if h < minSize do (append notes "height too small -> 0.0001"; h = minSize)
        if h > maxAspect * r then
        (
            h = maxAspect * r
            append notes ("height -> " + (h as string) + " (at most 1000 x radius)")
        )
        else if h < r / maxAspect do
        (
            h = r / maxAspect
            append notes ("height -> " + (h as string) + " (at least radius / 1000)")
        )
        local minEdge = minEdgeFraction * (amax r h)

        local sideCount = getSnappedSides sides
        if sideCount != sides do append notes ("sides " + (sides as string) + " -> " + (sideCount as string) + " (multiple of 8)")
        local rowCount = amin 1000 (amax 1 ((floor (heightSegs + 0.5)) as integer))
        if rowCount != heightSegs do append notes ("height segments -> " + (rowCount as string))
        -- counted like the Chamfer modifier: 0 = one flat segment, n = n + 1 rows
        local chamferCount = 1 + (amin 63 (amax 0 ((floor (chamferSegs + 0.5)) as integer)))
        if chamferCount - 1 != chamferSegs do append notes ("chamfer segments -> " + ((chamferCount - 1) as string))

        if chamferTop and not capTop do (append notes "top chamfer needs the top cap -> off"; chamferTop = false)
        if chamferBottom and not capBottom do (append notes "bottom chamfer needs the bottom cap -> off"; chamferBottom = false)
        local cr = chamferRadius as float
        if cr < 0 do (append notes ("chamfer radius negative -> " + ((-cr) as string)); cr = -cr)
        local chamferEnds = (if chamferTop then 1 else 0) + (if chamferBottom then 1 else 0)
        if chamferEnds > 0 do
        (
            if cr < amax (minChamferFraction * (amin r h)) (2 * minEdge) then
            (
                append notes "chamfer radius too small -> chamfer off"
                chamferTop = chamferBottom = false
                chamferEnds = 0
            )
            else
            (
                local maxChamfer = amin (r * (1.0 - capKeepFraction)) (h * (1.0 - wallKeepFraction) / chamferEnds)
                if cr > maxChamfer do
                (
                    cr = maxChamfer
                    append notes ("chamfer radius -> " + (cr as string) + " (must fit into radius and height)")
                )
                local requestedCount = chamferCount
                while chamferCount > 1 and 2.0 * cr * (sin (45.0 / chamferCount)) < minEdge do chamferCount -= 1
                if chamferCount != requestedCount do append notes ("chamfer segments -> " + ((chamferCount - 1) as string) + " (too small)")
            )
        )
        if chamferEnds == 0 do cr = 0.0

        local wallHeight = h - cr * chamferEnds
        if wallHeight / rowCount < minEdge do
        (
            rowCount = amax 1 ((wallHeight / minEdge) as integer)
            append notes ("height segments -> " + (rowCount as string) + " (rows too thin)")
        )

        local capRadiusTop = if chamferTop then r - cr else r
        local capRadiusBottom = if chamferBottom then r - cr else r

        -- support loops: one ring on each side of the rim (or of both chamfer borders), loopInset away
        local loopTop = 0.0
        local loopBottom = 0.0
        local wallLoopTop = 0.0
        local wallLoopBottom = 0.0
        if supportLoops == true do
        (
            local d = abs (loopInset as float)
            if not (capTop or capBottom or semi) then append notes "support loops need a cap or a semi-cylinder -> no loops"
            else if d < minEdge or d < minLoopFraction * r then
                append notes "loop inset too small -> no loops"
            else
            (
                local wallEnds = amax 1 ((if capTop then 1 else 0) + (if capBottom then 1 else 0))
                local wallRoom = 0.25 * wallHeight / wallEnds
                local capRoom = 0.25 * (amin capRadiusTop capRadiusBottom)
                local wallD = amin d wallRoom
                local capD = amin d capRoom
                if wallD < d do append notes ("loop inset on the wall -> " + (wallD as string) + " (no room)")
                if capD < d do append notes ("loop inset on the cap -> " + (capD as string) + " (no room)")
                if capTop do wallLoopTop = wallD
                if capBottom do wallLoopBottom = wallD
                -- a semi-cylinder needs the ring at both ends, so the flat face rows match
                if capTop or semi do loopTop = capD
                if capBottom or semi do loopBottom = capD
            )
        )

        local ins = inset as float
        if ins < 0 do (append notes ("cap inset negative -> " + ((-ins) as string)); ins = -ins)
        local usesCapLayout = capTop or capBottom or semi
        if ins > 0 and ins < amax (minInsetFraction * r) minEdge do
        (
            if usesCapLayout do append notes "cap inset too small -> 0 (no inset ring)"
            ins = 0.0
        )
        local insetTop = amin ins ((1.0 - innerKeepFraction) * (capRadiusTop - loopTop))
        local insetBottom = amin ins ((1.0 - innerKeepFraction) * (capRadiusBottom - loopBottom))
        if usesCapLayout and (amin insetTop insetBottom) < ins do
            append notes ("cap inset -> " + ((amin insetTop insetBottom) as string) + " (cap grid keeps 15% of the cap radius)")

        local gridRadius = r
        if usesCapLayout do
            gridRadius = if ins > 0 then amin (capRadiusTop - loopTop - insetTop) (capRadiusBottom - loopBottom - insetBottom) \
                else amin (capRadiusTop - loopTop) (capRadiusBottom - loopBottom)
        local maxSides = amax 8 (8 * ((gridRadius * pi / (minEdge * 8)) as integer))
        if sideCount > maxSides do (sideCount = maxSides; append notes ("sides -> " + (sideCount as string) + " (cap cells too small)"))

        -- slice support loop of a semi-cylinder: the plane y = -d next to the flat face, on the wall and the caps;
        -- on the flat face itself the cap loop rings and the wall loop levels already run along its border
        local sliceLoop = 0.0
        if semi and loopTop > 0 do
        (
            local d = abs (loopInset as float)
            local innerRadius = amin (capRadiusTop - loopTop) (capRadiusBottom - loopBottom)
            local maxD = 0.25 * (amin (gridRadius / (sideCount / 8)) (innerRadius * (sin (360.0 / sideCount))))
            if d > maxD do
            (
                d = maxD
                append notes ("loop inset along the slice -> " + (formattedPrint d format:".4g") + " (no room)")
            )
            sliceLoop = d
        )

        local resolved = YT_QuadCylinderParams radius:r height:h sides:sideCount heightSegs:rowCount \
            capTop:capTop capBottom:capBottom inset:(amax insetTop insetBottom) semi:semi chamferRadius:cr \
            chamferSegs:chamferCount chamferTop:chamferTop chamferBottom:chamferBottom \
            capRadiusTop:capRadiusTop capRadiusBottom:capRadiusBottom insetTop:insetTop insetBottom:insetBottom \
            hasRing:(ins > 0) loopTop:loopTop loopBottom:loopBottom wallLoopTop:wallLoopTop wallLoopBottom:wallLoopBottom \
            sliceLoop:sliceLoop
        local pivot = if (isKindOf pivotMode Number) and (bit.isFinite (pivotMode as float)) then (floor (pivotMode + 0.5)) as integer else 1
        if pivot < 1 or pivot > 3 do (append notes ("pivotMode " + (pivot as string) + " -> 1 (bottom)"); pivot = 1)
        resolved.pivotMode = pivot
        #(resolved, notes)
    ),

    -- math ------------------------------------------------------------------

    -- profile levels bottom -> top as Point2 (rho, z); returns #(levels, bottomChamferRows, topChamferRows)
    fn buildProfile p =
    (
        local r = p.radius
        local cr = p.chamferRadius
        local segs = p.chamferSegs
        local levels = #()
        if p.chamferBottom do for k = 0 to segs - 1 do
        (
            local phi = -90.0 + 90.0 * k / segs
            append levels (if k > 0 then [r - cr + cr * (cos phi), cr + cr * (sin phi)] else [r - cr, 0.0])
        )
        local wallBottom = if p.chamferBottom then cr else 0.0
        local wallTop = if p.chamferTop then p.height - cr else p.height
        local rows = p.heightSegs
        -- support loops sit next to the wall ends; the height segments fill the rest
        append levels [r, wallBottom]
        local gridBottom = wallBottom + p.wallLoopBottom
        local gridTop = wallTop - p.wallLoopTop
        if p.wallLoopBottom > 0 do append levels [r, gridBottom]
        for k = 1 to rows - 1 do append levels [r, gridBottom + (gridTop - gridBottom) * k / rows]
        if p.wallLoopTop > 0 do append levels [r, gridTop]
        append levels [r, wallTop]
        if p.chamferTop do for k = 1 to segs do
        (
            local phi = 90.0 * k / segs
            append levels (if k < segs then [r - cr + cr * (cos phi), p.height - cr + cr * (sin phi)] else [r - cr, p.height])
        )
        #(levels, (if p.chamferBottom then segs else 0), (if p.chamferTop then segs else 0))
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

    -- islands: 1 wall, 2 top cap, 3 bottom cap, 4 flat face
    -- smoothing parts: 1 wall, 2 bottom chamfer, 3 top chamfer, 4 top cap, 5 bottom cap, 6 flat face
    -- returns #(points, quadIndices, cornerUVs, uvKeys, faceIslands, faceParts)
    fn buildCylinderData p =
    (
        local sides = p.sides
        local g = sides / 8
        local profileData = buildProfile p
        local levels = profileData[1]
        local bottomChamferRows = profileData[2]
        local topChamferRows = profileData[3]
        local rowCount = levels.count - 1
        local isSemi = p.semi
        local isFillet = p.chamferSegs >= 2
        local quarter = sides / 4
        local cosTable = for k = 0 to quarter collect (cos (90.0 * k / quarter))
        cosTable[1] = 1.0
        cosTable[quarter + 1] = 0.0
        local sinTable = for k = 0 to quarter collect cosTable[quarter - k + 1]
        local arcLength = #(0.0)
        for i = 1 to rowCount do append arcLength (arcLength[i] + (distance levels[i] levels[i + 1]))
        local columnCount = 2 * g + 1 + (if p.hasRing then 2 else 0) + (if p.loopTop > 0 then 2 else 0)
        local gridSide = 2 * g + 1
        local gridBase = (rowCount + 1) * sides
        local flatBase = gridBase + 2 * gridSide * gridSide
        local layout = YT_QuadCylinderLayout sides:sides g:g height:p.height rowCount:rowCount hasRing:p.hasRing \
            capRadiusTop:p.capRadiusTop capRadiusBottom:p.capRadiusBottom insetTop:p.insetTop insetBottom:p.insetBottom \
            columnCount:columnCount gridSide:gridSide gridBase:gridBase flatBase:flatBase \
            cosTable:cosTable sinTable:sinTable profile:levels arcLength:arcLength \
            loopTop:p.loopTop loopBottom:p.loopBottom loopBase:(flatBase + (rowCount + 1) * columnCount) \
            sliceLoop:(if isSemi then p.sliceLoop else 0.0) \
            sliceBase:(flatBase + (rowCount + 1) * columnCount + 2 * sides)
        if isSemi do (layout.cutBottom = layout.getCutFractions false; layout.cutTop = layout.getCutFractions true)

        local vertexOfId = Dictionary #integer
        local points = #()
        local quadIndices = #()
        local cornerUVs = #()
        local uvKeys = #()
        local faceIslands = #()
        local faceParts = #()
        local faceKinds = #()
        fn addQuad keys uvs island part seamSide layout vertexOfId points quadIndices cornerUVs uvKeys faceIslands faceParts =
        (
            for c = 1 to 4 do
            (
                local key = keys[c]
                local id = layout.getKeyId key
                local vertexIndex
                if hasDictValue vertexOfId id then vertexIndex = vertexOfId[id]
                else (append points (layout.getKeyPoint key); vertexIndex = points.count; vertexOfId[id] = vertexIndex)
                append quadIndices vertexIndex
                append cornerUVs uvs[c]
                append uvKeys (((vertexIndex * 5 + island) * 2) + seamSide[c])
            )
            append faceIslands island
            append faceParts part
        )

        -- wall and chamfers
        local edgeLength = 2.0 * p.radius * (sin (180.0 / sides))
        local firstAngle = if isSemi then sides / 2 else 0
        local noSeam = #(0, 0, 0, 0)
        for i = 0 to rowCount - 1 do
        (
            local rowKind = if i < bottomChamferRows then 2 else if i >= rowCount - topChamferRows then 3 else 1
            local part = if isFillet or rowKind == 1 then 1 else rowKind
            for a = firstAngle to sides - 1 do
            (
                local ua = if isSemi then (a - sides / 2) * edgeLength else (layout.wrapAngle (a - sides / 4)) * edgeLength
                local ub = ua + edgeLength
                -- the vertex on the back seam gets its own UV vertex at the far end of the strip
                local farSide = if (not isSemi) and (layout.wrapAngle (a + 1 - sides / 4)) == 0 then 1 else 0
                local keys = #(layout.getWallKey i a, layout.getWallKey i (a + 1), layout.getWallKey (i + 1) (a + 1), layout.getWallKey (i + 1) a)
                if layout.hasSliceLoop() and (a == firstAngle or a == sides - 1) then
                (
                    -- next to the flat face: the loop column at the plane y = -sliceLoop, u measured from the cut
                    for quad in layout.getSliceLoopQuads keys do
                    (
                        local uvs = for key in quad collect
                        (
                            local u = if key[1] == 5 then (if key[3] == 0 then layout.sliceLoop else (sides / 2) * edgeLength - layout.sliceLoop)
                                else if key[3] == 0 then (sides / 2) * edgeLength else (key[3] - sides / 2) * edgeLength
                            [u, arcLength[key[2] + 1]]
                        )
                        addQuad quad uvs 1 part noSeam layout vertexOfId points quadIndices cornerUVs uvKeys faceIslands faceParts
                        append faceKinds (if rowKind == 1 then 3 else 5)
                    )
                )
                else
                (
                    addQuad keys #([ua, arcLength[i + 1]], [ub, arcLength[i + 1]], [ub, arcLength[i + 2]], [ua, arcLength[i + 2]]) 1 part #(0, farSide, farSide, 0) \
                        layout vertexOfId points quadIndices cornerUVs uvKeys faceIslands faceParts
                    append faceKinds (if rowKind == 1 then 3 else 5)
                )
            )
        )

        -- caps
        for isTop in #(true, false) do
        (
            local hasCap = if isTop then p.capTop else p.capBottom
            if hasCap do
            (
                local island = if isTop then 2 else 3
                local hasChamfer = if isTop then p.chamferTop else p.chamferBottom
                local part = if hasChamfer and isFillet then 1 else (if isTop then 4 else 5)
                local ringLevel = if isTop then rowCount else 0
                local lastGj = if isSemi then 0 else g
                local cells = #()
                for gi = -g to g - 1 do for gj = -g to lastGj - 1 do
                    append cells #(layout.getGridKey gi gj isTop, layout.getGridKey (gi + 1) gj isTop,
                        layout.getGridKey (gi + 1) (gj + 1) isTop, layout.getGridKey gi (gj + 1) isTop)
                if p.hasRing do
                (
                    local gridOfAngle = #()
                    for gi = -g to g do for gj in #(-g, g) do
                    (
                        gridOfAngle[(layout.getGridAngle gi gj) + 1] = [gi, gj]
                        gridOfAngle[(layout.getGridAngle gj gi) + 1] = [gj, gi]
                    )
                    for a = firstAngle to sides - 1 do
                    (
                        local gridA = gridOfAngle[(layout.wrapAngle a) + 1]
                        local gridB = gridOfAngle[(layout.wrapAngle (a + 1)) + 1]
                        append cells #(layout.getRimKey a isTop, layout.getRimKey (a + 1) isTop,
                            layout.getGridKey (gridB.x as integer) (gridB.y as integer) isTop,
                            layout.getGridKey (gridA.x as integer) (gridA.y as integer) isTop)
                    )
                )
                -- support loop band between the rim and the loop ring
                if layout.hasLoop isTop do
                    for a = firstAngle to sides - 1 do
                        append cells #(layout.getWallKey ringLevel a, layout.getWallKey ringLevel (a + 1),
                            layout.getRimKey (a + 1) isTop, layout.getRimKey a isTop)
                -- with a slice loop the cells on the cut line get the loop line y = -sliceLoop and a band
                local quads = #()
                for cell in cells do
                    if layout.hasSliceLoop() then join quads (layout.getSliceLoopQuads cell) else append quads cell
                for cell in quads do
                (
                    local keys = if isTop then cell else #(cell[1], cell[4], cell[3], cell[2])
                    local uvs = for key in keys collect (local v = layout.getKeyPoint key; if isTop then [v.x, v.y] else [v.x, -v.y])
                    addQuad keys uvs island part noSeam layout vertexOfId points quadIndices cornerUVs uvKeys faceIslands faceParts
                    append faceKinds (if isTop then 1 else 2)
                )
            )
        )

        -- flat face of the semi-cylinder (y = 0, normal +Y)
        if isSemi do
        (
            local rows = #()
            for i = 0 to rowCount do
            (
                if i == 0 then append rows (layout.getCutKeys false)
                else if i == rowCount then append rows (layout.getCutKeys true)
                else
                (
                    local row = #(layout.getWallKey i (sides / 2))
                    for j = 1 to columnCount - 2 do append row #(3, i, j, 0)
                    append row (layout.getWallKey i 0)
                    append rows row
                )
            )
            for i = 1 to rowCount do for j = 1 to columnCount - 1 do
            (
                local keys = #(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1])
                local uvs = for key in keys collect (local v = layout.getKeyPoint key; [-v.x, v.z])
                addQuad keys uvs 4 6 noSeam layout vertexOfId points quadIndices cornerUVs uvKeys faceIslands faceParts
                append faceKinds 4
            )
        )

        packIslandsUV cornerUVs faceIslands
        #(points, quadIndices, cornerUVs, uvKeys, faceIslands, faceParts, faceKinds)
    ),

    -- mesh ------------------------------------------------------------------

    fn buildTriMesh p =
    (
        local cylinderData = buildCylinderData p
        local points = cylinderData[1]
        local quadIndices = cylinderData[2]
        local cornerUVs = cylinderData[3]
        local uvKeys = cylinderData[4]
        local faceIslands = cylinderData[5]
        local faceParts = cylinderData[6]
        local faceKinds = cylinderData[7]
        -- pivot: 1 bottom, 2 centre, 3 top
        local zShift = if p.pivotMode == 2 then p.height / 2.0 else if p.pivotMode == 3 then p.height else 0.0
        if zShift != 0 do for i = 1 to points.count do points[i] = points[i] - [0, 0, zShift]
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
        local cylinderMesh = trimesh()
        setMesh cylinderMesh vertices:points faces:triangles
        setNumTVerts cylinderMesh uvVertices.count
        for i = 1 to uvVertices.count do setTVert cylinderMesh i [uvVertices[i].x, uvVertices[i].y, 0.0]
        buildTVFaces cylinderMesh
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local quadIndex = (f + 1) / 2
            local isFirstHalf = (mod f 2) == 1
            setTVFace cylinderMesh f uvTriangles[f]
            setFaceSmoothGroup cylinderMesh f (bit.shift 1 (faceParts[quadIndex] - 1))
            setFaceMatID cylinderMesh f p.matIdTable[faceKinds[quadIndex]]
            setEdgeVis cylinderMesh f 1 isFirstHalf
            setEdgeVis cylinderMesh f 2 true
            setEdgeVis cylinderMesh f 3 (not isFirstHalf)
        )
        cylinderMesh
    ),

    fn getCachedMesh p =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = p as string
        if not (hasDictValue meshCache cacheKey) do meshCache[cacheKey] = buildTriMesh p
        meshCache[cacheKey]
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

    -- plugin entry: any parameter values -> #(mesh copy, notes)
    -- chamferSegs: 0 = flat, n = n + 1 rounded segments (Chamfer modifier)
    -- matIdTable: IDs of the parts #(top, bottom, wall, slice, chamfer, chamfer corner), or undefined = all ID 1
    fn buildCylinderMesh radius height sides heightSegs capTop capBottom inset semi chamferRadius chamferSegs chamferTop chamferBottom \
        supportLoops:false loopInset:0.0 pivotMode:1 matIdTable:#(1, 2, 3, 4, 5, 6) =
    (
        local resolved = resolveParams radius height sides heightSegs capTop capBottom inset semi chamferRadius chamferSegs \
            chamferTop chamferBottom supportLoops:supportLoops loopInset:loopInset pivotMode:pivotMode
        resolved[1].matIdTable = getMatIdTable matIdTable resolved[2]
        lastNotes = resolved[2]
        #(copy (getCachedMesh resolved[1]), resolved[2])
    )
)

YT_QuadCylinderCore = YT_QuadCylinderTool()

-- reloading the script while the Modify panel is open can leave the rollouts drawn with a stale layout
-- (clipped spinners): the panel is closed while the plugin is redefined and opened again at the end of the file
global YT_QuadPrimitivesReopenModify = try (getCommandPanelTaskMode() == #modify) catch false
if YT_QuadPrimitivesReopenModify do try (max create mode) catch ()

plugin simpleObject YT_QuadCylinder
    name:"QuadCylinder"
    classID:#(0x3c71a2d5, 0x6e09b4f3)
    category:"YT_Tools"
    version:2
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
        semi type:#boolean default:false ui:chkSemi

        on sides set value do
        (
            if not isFixingSides do
            (
                local snappedSides = YT_QuadCylinderCore.getSnappedSides value
                if snappedSides != value do (isFixingSides = true; sides = snappedSides; isFixingSides = false)
            )
        )
    )

    parameters capsBlock rollout:rltCaps
    (
        capTop type:#boolean default:true ui:chkCapTop
        capBottom type:#boolean default:true ui:chkCapBottom
        capInset type:#worldUnits default:0.2 ui:spnInset
    )

    parameters chamferBlock rollout:rltChamfer
    (
        chamferTop type:#boolean default:false ui:chkChamferTop
        chamferBottom type:#boolean default:false ui:chkChamferBottom
        chamferRadius type:#worldUnits default:0.1 ui:spnChamferRadius
        chamferSegs type:#integer default:3 ui:spnChamferSegs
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
        matIdSlice type:#integer default:4 ui:spnIdSlice
        matIdChamfer type:#integer default:5 ui:spnIdChamfer
    )

    rollout params "QuadCylinder v1.2.0"
    (
        spinner spnRadius "Radius:" type:#worldunits range:[0, 1e9, 1.0]
        spinner spnHeight "Height:" type:#worldunits range:[-1e9, 1e9, 2.0]
        spinner spnSides "Sides:" type:#integer range:[8, 1024, 16] scale:8
        label lblSides "multiple of 8" align:#right
        spinner spnHeightSegs "Height segs:" type:#integer range:[1, 1000, 4]
        checkbox chkSemi "Semi-cylinder"
        label lblQuadCount "" align:#left
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

        fn refresh = (lblQuadCount.text = "Quads: " + (quadCount as string))
        on params open do try (refresh()) catch ()
    )

    rollout rltCaps "Caps"
    (
        checkbox chkCapTop "Top" across:2
        checkbox chkCapBottom "Bottom"
        spinner spnInset "Cap inset:" type:#worldunits range:[0, 1e9, 0.2]
        label lblInset "0 = no inset ring" align:#right

        fn refresh = (spnInset.enabled = capTop or capBottom or semi)
        on rltCaps open do try (refresh()) catch ()
    )

    rollout rltChamfer "Chamfer"
    (
        checkbox chkChamferTop "Top" across:2
        checkbox chkChamferBottom "Bottom"
        spinner spnChamferRadius "Radius:" type:#worldunits range:[0, 1e9, 0.1]
        spinner spnChamferSegs "Segments:" type:#integer range:[0, 63, 3]
        label lblChamferHint "segs 0 = flat" align:#right

        fn refresh =
        (
            chkChamferTop.enabled = capTop
            chkChamferBottom.enabled = capBottom
            local isOn = (chamferTop and capTop) or (chamferBottom and capBottom)
            spnChamferRadius.enabled = isOn
            spnChamferSegs.enabled = isOn and chamferRadius > 0
        )
        on rltChamfer open do try (refresh()) catch ()
    )

    rollout rltLoops "Support loops" rolledUp:true
    (
        checkbox chkSupportLoops "Support loops (subdivision)"
        spinner spnLoopInset "Loop inset:" type:#worldunits range:[0, 1e9, 0.02]
        label lblLoopsHint "cap rims and slice border" align:#right

        fn refresh =
        (
            local hasRim = capTop or capBottom or semi
            chkSupportLoops.enabled = hasRim
            spnLoopInset.enabled = hasRim and supportLoops
        )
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
        spinner spnIdSlice "Slice:" type:#integer range:[1, 65535, 4]
        spinner spnIdChamfer "Chamfer:" type:#integer range:[1, 65535, 5]
        label lblIdsOff "off: all faces ID 1" align:#right
        button btnResetIds "Reset" width:100

        -- a spinner is enabled only when its part is built
        fn refresh =
        (
            spnIdTop.enabled = matIds and capTop
            spnIdBottom.enabled = matIds and capBottom
            spnIdWall.enabled = matIds
            spnIdSlice.enabled = matIds and semi
            spnIdChamfer.enabled = matIds and chamferRadius > 0 and ((chamferTop and capTop) or (chamferBottom and capBottom))
            btnResetIds.enabled = matIds
        )
        on rltIds open do try (refresh()) catch ()
        on chkMatIds changed value do try (refresh()) catch ()
        on btnResetIds pressed do
        (
            undo "Reset material IDs" on
            (
                local ids = YT_QuadCylinderCore.defaultMatIds
                matIdTop = ids[1]
                matIdBottom = ids[2]
                matIdWall = ids[3]
                matIdSlice = ids[4]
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
        local idTable = if matIds then #(matIdTop, matIdBottom, matIdWall, matIdSlice, matIdChamfer, 6) else undefined
        local result = try (YT_QuadCylinderCore.buildCylinderMesh radius height sides heightSegs capTop capBottom \
                capInset semi chamferRadius chamferSegs chamferTop chamferBottom \
                supportLoops:supportLoops loopInset:loopInset pivotMode:pivotMode matIdTable:idTable) \
            catch (YT_QuadCylinderCore.lastError = getCurrentException(); #(trimesh(), #("Unexpected error: " + YT_QuadCylinderCore.lastError)))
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
            3: #stop
        )
        on mouseMove click do case click of
        (
            2: (radius = length gridDist; height = 0.01 * radius)
            3: height = gridDist.z
        )
    )
)

if YT_QuadPrimitivesReopenModify do (YT_QuadPrimitivesReopenModify = false; try (max modify mode) catch ())
