/*  ==========================================================================
    QuadLens  v1.4.0  (2026-12-01)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Scripted primitive: an all-quad optical lens built like a construction
        kit. Each face is the QuadCapsule hemisphere layout (spherified cube,
        no triangle poles) spread over the outline, the edge is a quad wall.
        Every part can be switched off: front surface (+Z), back surface (-Z),
        side wall. Each surface is convex, flat or concave. Curvature is set
        by radius of curvature, by depth (sag), by focal length or by optical
        power in diopters (thick lens formula with IOR and bend). Outline:
        circle, ellipse or rounded rectangle (glasses, cropped lenses).
        Thickness is set at the edge (default: the wall stays fixed and the
        surfaces bulge out of it) or at the centre (the axis stays fixed).
        Optional rim chamfer on the front and / or back: radius 0 = sharp,
        0 segments = flat chamfer, more = rounded (as the Chamfer modifier).
        Support loops at the hard rims, pivot bottom / centre / top / lens centre.
        UVs fill 0..1 with even texel density (front, back, wall islands),
        material IDs: 1 front, 2 back, 3 side wall, 5 rim chamfer. Convert to Editable Poly
        gives pure quads. Parameters cannot break the mesh: conflicting
        values are adjusted and listed in the panel.

    How to use:
        Drag this file into a 3ds Max viewport or run it via
        Scripting > Run Script. Then Create > Geometry > YT_Tools >
        QuadLens: click the centre and drag the size.
        To have it on every start, copy the file to
        %LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\
        From a script: YT_QuadLens radius:20 frontRadius:60 backType:3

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

global YT_QuadLensCore

-- raw values as the user typed them (outline 1 circle, 2 ellipse, 3 rectangle; thicknessAt 1 centre, 2 edge;
-- curveMode 1 radius, 2 depth, 3 focal length, 4 diopters; front/backType 1 convex, 2 flat, 3 concave;
-- chamferRadius 0 = sharp rim, chamferSegs 0 = flat chamfer, n = n + 1 rounded segments (Chamfer modifier);
-- pivotMode 1 bottom, 2 centre, 3 top, 4 lens centre; matIdTable undefined = all ID 1)
struct YT_QuadLensInput
(
    outline = 1, radius = 10.0, width = 20.0, height = 14.0, cornerRadius = 3.0,
    sides = 32, heightSegs = 1, thicknessAt = 2, thickness = 1.5, curveMode = 1,
    frontOn = true, frontType = 1, frontRadius = 30.0, frontDepth = 1.7,
    backOn = true, backType = 1, backRadius = 30.0, backDepth = 1.7,
    focalLength = 30.0, diopters = 4.0, ior = 1.5, bend = 0.0,
    wallOn = true, chamferRadius = 0.0, chamferSegs = 3, chamferFront = true, chamferBack = true, smooth = true,
    supportLoops = false, loopInset = 0.05, pivotMode = 4, matIdTable = #(1, 2, 3, 4, 5, 6)
)

-- resolved values: curvatures are signed, + = convex (bulges away from the lens), - = concave;
-- frontEdge / backEdge: chamfer size of that rim, 0 = sharp
struct YT_QuadLensParams (outline, halfX, halfY, cornerRadius, rayMin, rayMax, sides, heightSegs,
    frontOn, backOn, wallOn, frontCurv, backCurv, centreThickness, frontApex, backApex, isWelded, frontEdge, backEdge, chamferSegs, smooth,
    frontLoop = 0.0, backLoop = 0.0, wallLoopFront = 0.0, wallLoopBack = 0.0, pivotMode = 4, matIdTable = #(1, 1, 1, 1, 1, 1))

-- geometry of one build. Front surface z = frontApex - sag(r), back z = backApex + sag(r); the pivot is the middle
-- of the wall (thickness at edge) or of the optical axis (thickness at centre).
-- point keys (5 items): #(1, level, angle) wall ring, #(2, isFront, i, j, k) surface lattice (k >= 1),
-- #(3, isFront, row, angle) edge band row (0 = surface rim, getBandRows = top of the wall): the support loop row
-- (when on), then the chamfer rows (when on)
struct YT_QuadLensLayout
(
    outline, sides, half, n, rowCount, topLevel, tanLattice, cosTable, sinTable, hemiBase, edgeBase,
    halfX, halfY, cornerRadius, cornerWeight, frontCurv, backCurv, frontApex, backApex, frontEdge, backEdge, chamferSegs,
    frontLoop = 0.0, backLoop = 0.0, wallLoopFront = 0.0, wallLoopBack = 0.0,
    planCache,

    fn wrapAngle a = (local m = a - (a / sides) * sides; if m < 0 do m += sides; m),

    fn getCosSin a =
    (
        local m = wrapAngle a
        local quadrant = m / n
        local k = m - quadrant * n + 1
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

    fn getTan k = if k < 0 then -tanLattice[1 - k] else tanLattice[k + 1],
    fn getUnitPoint i j k = normalize [getTan i, getTan j, getTan k],
    fn getWallKey level a = #(1, level, wrapAngle a, 0, 0),
    fn getEquatorLevel isFront = if isFront then topLevel else 0,
    fn getChamferInset isFront = if isFront then frontEdge else backEdge,
    fn getLoopInset isFront = if isFront then frontLoop else backLoop,
    -- inset of the surface lattice rim: the chamfer plus the support loop
    fn getInset isFront = (getChamferInset isFront) + (getLoopInset isFront),
    -- rows of the edge band: the support loop row, then the chamfer rows
    fn getBandRows isFront =
        (if (getLoopInset isFront) > 0 then 1 else 0) + (if (getChamferInset isFront) > 0 then chamferSegs else 0),
    fn getEdgeKey isFront row a = #(3, (if isFront then 1 else 0), row, wrapAngle a, 0),

    fn getLatticeKey i j k isFront =
    (
        if k > 0 then #(2, (if isFront then 1 else 0), i, j, k)
        else if (getBandRows isFront) > 0 then getEdgeKey isFront 0 (getGridAngle i j)
        else getWallKey (getEquatorLevel isFront) (getGridAngle i j)
    ),

    fn getKeyId key =
    (
        local side = n + 1
        case key[1] of
        (
            1: key[2] * sides + key[3]
            2: hemiBase + ((key[2] * side + (key[3] + half)) * side + (key[4] + half)) * half + (key[5] - 1)
            default: edgeBase + (key[2] * (chamferSegs + 2) + key[3]) * sides + key[4]
        )
    ),

    -- rounded rectangle, first quadrant. Octant A runs from the +X middle to the middle of the corner,
    -- octant B from there to the +Y middle. t 0..1 mixes arc length and turning angle (cornerWeight).
    -- inset > 0: the same point moved inside along the outline normal (a sharp corner moves along the mitre)
    fn getRectOctantPoint isFirst t inset =
    (
        local rc = cornerRadius
        local cx = halfX - rc
        local cy = halfY - rc
        local arcLength = rc * pi / 4.0
        local w = cornerWeight
        if isFirst then
        (
            local total = cy + arcLength
            if arcLength <= 0 then [halfX - inset, t * (halfY - inset)]
            else if t <= (1.0 - w) * cy / total then [halfX - inset, t * total / (1.0 - w)]
            else
            (
                local s = (t + w * cy / arcLength) / ((1.0 - w) / total + w / arcLength)
                local beta = 45.0 * (s - cy) / arcLength
                [cx + (rc - inset) * cos beta, cy + (rc - inset) * sin beta]
            )
        )
        else
        (
            local total = cx + arcLength
            if arcLength <= 0 then [(halfX - inset) * (1.0 - t), halfY - inset]
            else
            (
                local breakT = (1.0 - w) * arcLength / total + w
                if t <= breakT then
                (
                    local beta = 45.0 + 45.0 * (t / ((1.0 - w) / total + w / arcLength)) / arcLength
                    [cx + (rc - inset) * cos beta, cy + (rc - inset) * sin beta]
                )
                else [cx - (t - breakT) * total / (1.0 - w), halfY - inset]
            )
        )
    ),

    fn getMirrored p quadrant =
    (
        case quadrant of
        (
            0: p
            1: [-p.x, p.y]
            2: [-p.x, -p.y]
            default: [p.x, -p.y]
        )
    ),

    -- ellipse / circle point for [cos, sin] of the parameter, moved inside along the normal by inset
    fn getEllipsePoint cs inset =
    (
        local p = [halfX * cs.x, halfY * cs.y]
        if inset > 0 then p - inset * (normalize [cs.x / halfX, cs.y / halfY]) else p
    ),

    -- outline point of wall angle index a (exact on the axes and the corners)
    fn getBoundaryAtIndex a inset =
    (
        if outline == 3 then
        (
            local m = wrapAngle a
            local quadrant = m / n
            local k = m - quadrant * n
            if (mod quadrant 2) == 1 do k = n - k
            local p = if k <= half then getRectOctantPoint true ((k as float) / half) inset
                else getRectOctantPoint false (((k - half) as float) / half) inset
            getMirrored p quadrant
        )
        else getEllipsePoint (getCosSin a) inset
    ),

    -- outline point for any disc angle (degrees), the same parametrisation as getBoundaryAtIndex
    fn getBoundaryPoint theta inset =
    (
        if outline == 3 then
        (
            local m = mod theta 360.0
            if m < 0 do m += 360.0
            local quadrant = amin 3 ((floor (m / 90.0)) as integer)
            local angle = m - 90.0 * quadrant
            if (mod quadrant 2) == 1 do angle = 90.0 - angle
            local p = if angle <= 45.0 then getRectOctantPoint true (angle / 45.0) inset
                else getRectOctantPoint false ((angle - 45.0) / 45.0) inset
            getMirrored p quadrant
        )
        else getEllipsePoint [cos theta, sin theta] inset
    ),

    -- #(rho, outline point): rho 0..1 from the centre to the rim (azimuthal equidistant projection
    -- of the QuadSphere lattice), the outline point gives the direction and the length of the ray
    fn getPlan key =
    (
        local id = getKeyId key
        if hasDictValue planCache id then planCache[id]
        else
        (
            local plan = case key[1] of
            (
                1: #(1.0, getBoundaryAtIndex key[3] 0.0)
                2: (
                    local inset = getInset (key[2] == 1)
                    local u = getUnitPoint key[3] key[4] key[5]
                    local rho = (acos (amin 1.0 u.z)) / 90.0
                    local theta = if (abs u.x) + (abs u.y) < 1e-12 then 0.0 else atan2 u.y u.x
                    if outline == 3 then
                    (
                        -- rectangle: the smooth ellipse parametrisation inside, the exact outline at the rim
                        -- (keeps grid lines straight across the octant borders)
                        local ellipsePoint = [(halfX - inset) * cos theta, (halfY - inset) * sin theta]
                        #(rho, ellipsePoint + ((getBoundaryPoint theta inset) - ellipsePoint) * (rho * rho * rho))
                    )
                    else #(rho, getBoundaryPoint theta inset)
                )
                default: #(1.0, getBoundaryAtIndex key[4] (getInset (key[2] == 1)))
            )
            planCache[id] = plan
            plan
        )
    ),

    fn getSag c r = (local cr = c * r; c * r * r / (1.0 + sqrt (amax 0.0 (1.0 - cr * cr)))),
    fn getSurfaceZ isFront r = if isFront then frontApex - getSag frontCurv r else backApex + getSag backCurv r,

    -- rho -> radial fraction with even spacing along the curved surface (flat: unchanged)
    fn getRemap rho rayLength c =
    (
        local s = amin 1.0 ((abs c) * rayLength)
        if s < 1e-7 then rho else (local alpha = asin s; (sin (rho * alpha)) / (sin alpha))
    ),

    fn getArcFactor rayLength c =
    (
        local s = amin 1.0 ((abs c) * rayLength)
        if s < 1e-7 then 1.0 else (degToRad (asin s)) / s
    ),

    -- edge band of one rim at angle a, row 0..getBandRows: from the surface rim (inset) to the top of the wall.
    -- With a support loop, row 0 lies on the surface one loop inset further in. The chamfer rows: one segment =
    -- flat chamfer, more = rounded (quadratic Bezier through the sharp rim point)
    fn getEdgePoint isFront row a =
    (
        local loopRows = if (getLoopInset isFront) > 0 then 1 else 0
        local inset = getChamferInset isFront
        local outer = getBoundaryAtIndex a 0.0
        local rimZ = getSurfaceZ isFront (length outer)
        if row < loopRows then
        (
            local loopPoint = getBoundaryAtIndex a (getInset isFront)
            [loopPoint.x, loopPoint.y, getSurfaceZ isFront (length loopPoint)]
        )
        else if inset <= 0 then [outer.x, outer.y, rimZ]
        else
        (
            local inner = getBoundaryAtIndex a inset
            local startPoint = [inner.x, inner.y, getSurfaceZ isFront (length inner)]
            local cornerPoint = [outer.x, outer.y, rimZ]
            local endPoint = [outer.x, outer.y, rimZ + (if isFront then -inset else inset)]
            local t = ((row - loopRows) as float) / chamferSegs
            if chamferSegs == 1 then startPoint + (endPoint - startPoint) * t
            else (1 - t) * (1 - t) * startPoint + 2 * t * (1 - t) * cornerPoint + t * t * endPoint
        )
    ),

    -- wall level -> z between the back and the front wall ends; support loops sit next to the ends
    fn getWallZ level zBack zFront =
    (
        local bottomRows = if wallLoopBack > 0 then 1 else 0
        local topRows = if wallLoopFront > 0 then 1 else 0
        if level <= 0 then zBack
        else if level >= rowCount then zFront
        else
        (
            local zLo = zBack + wallLoopBack
            local zHi = zFront - wallLoopFront
            zLo + (zHi - zLo) * (level - bottomRows) / ((rowCount - bottomRows - topRows) as float)
        )
    ),

    fn getKeyPoint key =
    (
        case key[1] of
        (
            1: (
                local b = (getPlan key)[2]
                local rayLength = length b
                local zFront = (getSurfaceZ true rayLength) - frontEdge
                local zBack = (getSurfaceZ false rayLength) + backEdge
                [b.x, b.y, getWallZ key[2] zBack zFront]
            )
            2: (
                local plan = getPlan key
                local b = plan[2]
                local rayLength = length b
                local isFront = key[2] == 1
                local t = getRemap plan[1] rayLength (if isFront then frontCurv else backCurv)
                [t * b.x, t * b.y, getSurfaceZ isFront (t * rayLength)]
            )
            default: getEdgePoint (key[2] == 1) key[3] key[4]
        )
    ),

    -- surface UV: distance from the centre measured along the surface (back mirrored, seen from below);
    -- the edge band continues outward by its length along the band
    fn getSurfaceUV key isFront =
    (
        local plan = getPlan key
        local b = plan[2]
        local f = plan[1] * (getArcFactor (length b) (if isFront then frontCurv else backCurv))
        local uv = f * b
        if key[1] == 3 and key[3] > 0 do
        (
            local along = 0.0
            for row = 1 to key[3] do along += distance (getEdgePoint isFront (row - 1) key[4]) (getEdgePoint isFront row key[4])
            local outer = getBoundaryAtIndex key[4] 0.0
            uv += along * (normalize (outer - b))
        )
        if isFront then uv else [-uv.x, uv.y]
    )
)

struct YT_QuadLensTool
(
    toolName = "QuadLens",
    version = "1.4.0",
    authorUrl = "https://www.artstation.com/yegortsyba",
    minSize = 1e-4,
    maxAbsValue = 1e9,
    maxAspect = 1000.0,
    minEdgeFraction = 1e-5,
    maxSidesCount = 256,
    uvGap = 0.02,
    maxCachedMeshes = 12,
    meshCache = undefined,
    lastNotes = #(),
    lastInfo = #(),
    lastParams = undefined,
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
        else value as float
    ),

    fn getPositive value fallback label notes =
    (
        local v = getUsableNumber value fallback label notes
        if v < 0 do (append notes (label + " negative -> " + ((-v) as string)); v = -v)
        v
    ),

    fn getChoice value count fallback label notes =
    (
        local choice = if isFiniteNumber value then (floor (value + 0.5)) as integer else fallback
        if choice < 1 or choice > count do
        (
            append notes (label + " " + (value as string) + " -> " + (fallback as string))
            choice = fallback
        )
        choice
    ),

    fn getSnappedSides value =
    (
        local count = if isFiniteNumber value then amin 1e6 (amax (-1e6) value) else 32
        amin maxSidesCount (amax 8 (8 * ((floor (count / 8.0 + 0.5)) as integer)))
    ),

    fn getUnitsPerMeter =
    (
        local metersPerUnit = case units.SystemType of
        (
            #inches: 0.0254
            #feet: 0.3048
            #miles: 1609.344
            #millimeters: 0.001
            #centimeters: 0.01
            #meters: 1.0
            #kilometers: 1000.0
            default: 0.0254
        )
        local scaleValue = units.SystemScale
        if not (isFiniteNumber scaleValue) or scaleValue <= 0 do scaleValue = 1.0
        1.0 / (metersPerUnit * scaleValue)
    ),

    -- optics ----------------------------------------------------------------

    fn getSag c r = (local cr = c * r; c * r * r / (1.0 + sqrt (amax 0.0 (1.0 - cr * cr)))),

    -- #(min, max) of the lens thickness d - sagFront(r) - sagBack(r) for r in lo..hi
    fn getThicknessRange c1 c2 d lo hi count =
    (
        local lowest = 1e30
        local highest = -1e30
        for k = 0 to count do
        (
            local r = lo + (hi - lo) * k / (count as float)
            local t = d - (getSag c1 r) - (getSag c2 r)
            lowest = amin lowest t
            highest = amax highest t
        )
        #(lowest, highest)
    ),

    -- highest sag along the rim (r from rayMin to rayMax): there the surface is lowest on the wall
    fn getRimSag c rayMin rayMax = amax (getSag c rayMin) (getSag c rayMax),

    -- thinnest point of a lens whose surfaces stand on a wall of thickness t
    fn getEdgeLensLowest c1 c2 t rayMin rayMax =
        (getThicknessRange c1 c2 (t + (getRimSag c1 rayMin rayMax) + (getRimSag c2 rayMin rayMax)) 0.0 rayMax 128)[1],

    fn getRadiusValueText c = if c == 0 then "flat" else formattedPrint (1.0 / abs c) format:".5g",

    -- thick lens power, curvatures + = convex: P = (n - 1) (c1 + c2 - (n - 1) d c1 c2 / n)
    fn getPower c1 c2 d ior = (ior - 1.0) * (c1 + c2 - (ior - 1.0) * d * c1 * c2 / ior),

    -- curvatures #(front, back, isThin) for power P, bend q (-1 flat front, 0 equal, 1 flat back), centre thickness d
    fn getCurvaturesFromPower power ior bend d =
    (
        local k0 = power / (ior - 1.0)
        local a = (ior - 1.0) * d * (1.0 - bend * bend) / ior
        local root = 1.0 - a * k0
        local isThin = root < 0
        local k = k0 / (1.0 + sqrt (amax 0.0 root))
        #(k * (1.0 + bend), k * (1.0 - bend), isThin)
    ),

    fn getLimitedCurvature c rayMax label notes =
    (
        if (abs c) * rayMax > 1.0 then
        (
            append notes (label + " too strong -> hemisphere (radius " + (formattedPrint rayMax format:".4g") + ")")
            (if c > 0 then 1.0 else -1.0) / rayMax
        )
        else if (abs c) * rayMax < 1e-9 then 0.0
        else c
    ),

    fn getCurvatureFromRadius surfaceType value rayMax label notes =
    (
        if surfaceType == 2 then 0.0
        else
        (
            local r = abs value
            if r < rayMax do
            (
                append notes (label + " radius " + (formattedPrint r format:".4g") + " < half size -> " + (formattedPrint rayMax format:".4g") + " (hemisphere)")
                r = rayMax
            )
            (if surfaceType == 1 then 1.0 else -1.0) / r
        )
    ),

    fn getCurvatureFromDepth surfaceType value rayMax label notes =
    (
        local s = abs value
        if surfaceType == 2 or s < 1e-12 then 0.0
        else
        (
            if s > rayMax do
            (
                append notes (label + " depth > half size -> " + (formattedPrint rayMax format:".4g") + " (hemisphere)")
                s = rayMax
            )
            (if surfaceType == 1 then 1.0 else -1.0) * 2.0 * s / (rayMax * rayMax + s * s)
        )
    ),

    -- any values -> #(YT_QuadLensParams, notes, info lines); the result always builds a valid mesh
    fn resolveParams input =
    (
        local notes = #()
        local outline = getChoice input.outline 3 1 "outline" notes
        local thicknessAt = getChoice input.thicknessAt 2 1 "thickness at" notes
        local curveMode = getChoice input.curveMode 4 1 "curvature mode" notes
        local frontType = getChoice input.frontType 3 1 "front type" notes
        local backType = getChoice input.backType 3 1 "back type" notes
        local frontOn = input.frontOn == true
        local backOn = input.backOn == true
        local wallOn = input.wallOn == true
        local smooth = input.smooth == true

        -- outline
        local halfX
        local halfY
        local rc = 0.0
        if outline == 1 then
        (
            local r = getPositive input.radius 10.0 "radius" notes
            if r < minSize do (append notes "radius too small -> 0.0001"; r = minSize)
            halfX = halfY = r
        )
        else
        (
            local w = getPositive input.width 20.0 "width" notes
            local h = getPositive input.height 14.0 "height" notes
            if w < 2 * minSize do (append notes "width too small -> 0.0002"; w = 2 * minSize)
            if h < 2 * minSize do (append notes "height too small -> 0.0002"; h = 2 * minSize)
            if w > maxAspect * h do (h = w / maxAspect; append notes ("height -> " + (h as string) + " (at most 1000:1)"))
            if h > maxAspect * w do (w = h / maxAspect; append notes ("width -> " + (w as string) + " (at most 1000:1)"))
            halfX = w / 2.0
            halfY = h / 2.0
            if outline == 3 do
            (
                rc = getPositive input.cornerRadius 0.0 "corner radius" notes
                local maxCorner = amin halfX halfY
                if rc > maxCorner do
                (
                    rc = maxCorner
                    append notes ("corner radius -> " + (formattedPrint rc format:".4g") + " (half the short side)")
                )
            )
        )
        local rayMin = amin halfX halfY
        local rayMax = case outline of
        (
            1: halfX
            2: amax halfX halfY
            default: (length [halfX - rc, halfY - rc]) + rc
        )

        -- thickness and density
        local thicknessValue = getPositive input.thickness 4.0 "thickness" notes
        if thicknessValue > maxAspect * rayMax do
        (
            thicknessValue = maxAspect * rayMax
            append notes ("thickness -> " + (thicknessValue as string) + " (at most 1000 x size)")
        )
        local minEdge = minEdgeFraction * (amax rayMax thicknessValue)
        if outline == 3 and rc < minEdge do rc = 0.0
        local sidesValue = getUsableNumber input.sides 32 "sides" notes
        local sideCount = getSnappedSides sidesValue
        if sideCount != sidesValue do append notes ("sides " + (sidesValue as string) + " -> " + (sideCount as string) + " (multiple of 8)")
        local maxSides = amax 8 (8 * ((2.0 * pi * rayMin / (minEdge * 8)) as integer))
        if sideCount > maxSides do (sideCount = maxSides; append notes ("sides -> " + (sideCount as string) + " (cells too small)"))
        local segsValue = getUsableNumber input.heightSegs 1 "height segments" notes
        local rowCount = amin 1000 (amax 1 ((floor (segsValue + 0.5)) as integer))
        if rowCount != segsValue do append notes ("height segments -> " + (rowCount as string))

        -- curvature
        local iorValue = getUsableNumber input.ior 1.5 "IOR" notes
        if iorValue < 1.01 or iorValue > 4.0 do
        (
            local fixedIor = amin 4.0 (amax 1.01 iorValue)
            append notes ("IOR -> " + (fixedIor as string))
            iorValue = fixedIor
        )
        local power = 0.0
        local bendValue = 0.0
        if curveMode >= 3 do
        (
            bendValue = getUsableNumber input.bend 0.0 "bend" notes
            if abs bendValue > 10.0 do (bendValue = amin 10.0 (amax (-10.0) bendValue); append notes ("bend -> " + (bendValue as string)))
            if curveMode == 3 then
            (
                local f = getUsableNumber input.focalLength 30.0 "focal length" notes
                power = if (abs f) < 1e-9 then 0.0 else 1.0 / f
            )
            else power = (getUsableNumber input.diopters 4.0 "diopters" notes) / getUnitsPerMeter()
        )
        local c1 = 0.0
        local c2 = 0.0
        local thinNoted = false
        case curveMode of
        (
            1: (
                c1 = getCurvatureFromRadius frontType (getUsableNumber input.frontRadius 30.0 "front radius" notes) rayMax "front" notes
                c2 = getCurvatureFromRadius backType (getUsableNumber input.backRadius 30.0 "back radius" notes) rayMax "back" notes
            )
            2: (
                c1 = getCurvatureFromDepth frontType (getUsableNumber input.frontDepth 1.7 "front depth" notes) rayMax "front" notes
                c2 = getCurvatureFromDepth backType (getUsableNumber input.backDepth 1.7 "back depth" notes) rayMax "back" notes
            )
        )

        -- Thickness at the edge: the wall t is fixed and the pivot is its middle. Each surface stands on the wall at
        -- its lowest rim point and bulges outward (convex) or dips inward (concave), so the curvature of one side
        -- never moves the wall or the other side; a concave dip is limited by the thickness.
        -- Thickness at the centre: the axis thickness d is fixed, the pivot is its middle.
        -- With the focal modes the curvatures depend on d, so it is solved by iteration.
        local gap = minEdge
        local isEdge = thicknessAt == 2
        if isEdge and curveMode <= 2 and (c1 < 0 or c2 < 0) do
        (
            local wallT = amax thicknessValue gap
            if (getEdgeLensLowest c1 c2 wallT rayMin rayMax) < gap do
            (
                local lo = 0.0
                local hi = 1.0
                for step = 1 to 48 do
                (
                    local f = (lo + hi) / 2.0
                    local lowest = getEdgeLensLowest (if c1 < 0 then c1 * f else c1) (if c2 < 0 then c2 * f else c2) wallT rayMin rayMax
                    if lowest >= gap then lo = f else hi = f
                )
                if c1 < 0 do (c1 *= lo; append notes ("front dip > thickness -> radius " + (getRadiusValueText c1)))
                if c2 < 0 do (c2 *= lo; append notes ("back dip > thickness -> radius " + (getRadiusValueText c2)))
            )
        )
        local t = thicknessValue
        local d = thicknessValue
        local iterationCount = if curveMode >= 3 then 16 else 1
        for iteration = 1 to iterationCount do
        (
            if curveMode >= 3 do
            (
                local solved = getCurvaturesFromPower power iorValue bendValue d
                local strongNotes = if iteration == iterationCount then notes else #()
                c1 = getLimitedCurvature solved[1] rayMax "front curvature" strongNotes
                c2 = getLimitedCurvature solved[2] rayMax "back curvature" strongNotes
                if solved[3] and iteration == iterationCount and not thinNoted do
                (
                    append notes "lens too strong for its thickness -> thin lens estimate"
                    thinNoted = true
                )
            )
            t = thicknessValue
            d = if isEdge then t + (getRimSag c1 rayMin rayMax) + (getRimSag c2 rayMin rayMax) else thicknessValue
            local lowest = (getThicknessRange c1 c2 d 0.0 rayMax 128)[1]
            if lowest < gap do (d += gap - lowest; t += gap - lowest)
        )

        -- knife edge: a round lens whose thinnest point is the rim, with (almost) no edge left
        local isWelded = false
        if outline == 1 do
        (
            local rimT = d - (getSag c1 rayMax) - (getSag c2 rayMax)
            local inner = (getThicknessRange c1 c2 d 0.0 (rayMax * 0.995) 128)[1]
            local wantedRim = if isEdge then thicknessValue else thicknessValue - (getSag c1 rayMax) - (getSag c2 rayMax)
            if wantedRim < 2.0 * gap and inner > rimT + gap do
            (
                d -= rimT
                t -= rimT
                isWelded = true
            )
        )
        if isWelded then
        (
            if wallOn or (isEdge and thicknessValue > gap) do append notes "edge thickness 0 -> knife edge, no side wall"
            wallOn = false
        )
        else if isEdge then
        (
            if t - thicknessValue > 2.0 * gap do
                append notes ("thickness -> edge " + (formattedPrint t format:".4g") + " (surfaces would cross)")
        )
        else if (abs (d - thicknessValue)) > 2.0 * gap do
            append notes ("thickness -> centre " + (formattedPrint d format:".4g") + " (surfaces would cross)")

        -- where the surfaces cross the axis: front z = frontApex - sag1(r), back z = backApex + sag2(r)
        local frontApex = if isEdge then t / 2.0 + (getRimSag c1 rayMin rayMax) else d / 2.0
        local backApex = frontApex - d

        if not (frontOn or backOn or wallOn) do
        (
            append notes "no part is on -> front surface on"
            frontOn = true
        )
        local rimRange = getThicknessRange c1 c2 d rayMin rayMax 32

        -- edge band (chamfer / round) on the front and / or back rim; it eats into the outline and the wall
        local edgeSize = getPositive input.chamferRadius 0.0 "chamfer radius" notes
        -- counted like the Chamfer modifier: 0 = one flat segment, n = n + 1 rows
        local edgeSegsValue = getUsableNumber input.chamferSegs 3 "chamfer segments" notes
        local chamferSegs = 1 + (amin 99 (amax 0 ((floor (edgeSegsValue + 0.5)) as integer)))
        if chamferSegs - 1 != edgeSegsValue do append notes ("chamfer segments -> " + ((chamferSegs - 1) as string))
        local chamferFront = input.chamferFront == true and edgeSize > 0
        local chamferBack = input.chamferBack == true and edgeSize > 0
        if (chamferFront or chamferBack) and isWelded do
        (
            append notes "knife edge -> no edge chamfer"
            chamferFront = chamferBack = false
        )
        if chamferFront or chamferBack do
        (
            local edgeCount = (if chamferFront then 1 else 0) + (if chamferBack then 1 else 0)
            local shapeLimit = case outline of
            (
                1: 0.9 * halfX
                2: 0.9 * (amin halfX halfY) * (amin halfX halfY) / (amax halfX halfY)
                default: if rc > 0 then amin rc (0.9 * rayMin) else 0.45 * rayMin
            )
            local thicknessLimit = (rimRange[1] - gap) / edgeCount
            local limit = amin shapeLimit thicknessLimit
            if edgeSize > limit do
            (
                edgeSize = amax 0.0 limit
                append notes ("chamfer radius -> " + (formattedPrint edgeSize format:".4g") +
                    (if shapeLimit <= thicknessLimit then (if outline == 3 and rc > 0 then " (corner radius)" else " (outline)") else " (edge thickness)"))
            )
            if edgeSize < minEdge do chamferFront = chamferBack = false
        )
        local frontEdge = if chamferFront then edgeSize else 0.0
        local backEdge = if chamferBack then edgeSize else 0.0
        local wallHeight = rimRange[1] - frontEdge - backEdge
        if wallOn and wallHeight / rowCount < minEdge do
        (
            rowCount = amax 1 ((wallHeight / minEdge) as integer)
            append notes ("height segments -> " + (rowCount as string) + " (rows too thin)")
        )

        -- support loops: a ring on the surface next to each hard rim, and a ring on the wall next to it
        local frontLoop = 0.0
        local backLoop = 0.0
        local wallLoopFront = 0.0
        local wallLoopBack = 0.0
        if input.supportLoops == true do
        (
            local loopValue = abs (getUsableNumber input.loopInset 0.0 "loop inset" notes)
            -- a rim is a hard edge when the surface meets the wall, a chamfer or (knife edge) the other surface
            local frontHard = frontOn and (wallOn or frontEdge > 0 or (isWelded and backOn))
            local backHard = backOn and (wallOn or backEdge > 0 or (isWelded and frontOn))
            if not (frontHard or backHard) then append notes "no hard rim -> no support loops"
            else if loopValue < minEdge then append notes "loop inset too small -> no support loops"
            else
            (
                local edgeSize = amax frontEdge backEdge
                local surfaceRoom = 0.25 * (rayMin - edgeSize)
                if outline == 3 and rc > 0 do surfaceRoom = amin surfaceRoom (0.9 * rc - edgeSize)
                local surfaceLoop = amin loopValue (amax 0.0 surfaceRoom)
                if surfaceLoop < loopValue do
                    append notes ("loop inset on the surface -> " + (formattedPrint surfaceLoop format:".4g") + " (no room)")
                if surfaceLoop < minEdge do surfaceLoop = 0.0
                if frontHard do frontLoop = surfaceLoop
                if backHard do backLoop = surfaceLoop
                if wallOn and not isWelded do
                (
                    local wallEnds = (if frontOn then 1 else 0) + (if backOn then 1 else 0)
                    local wallRoom = if wallEnds > 0 then 0.25 * wallHeight / wallEnds else 0.0
                    local wallLoop = amin loopValue wallRoom
                    if wallLoop < loopValue and wallEnds > 0 do
                        append notes ("loop inset on the wall -> " + (formattedPrint wallLoop format:".4g") + " (no room)")
                    if wallLoop >= minEdge do
                    (
                        if frontOn do wallLoopFront = wallLoop
                        if backOn do wallLoopBack = wallLoop
                    )
                )
            )
        )
        local pivotValue = getUsableNumber input.pivotMode 4 "pivotMode" notes
        local pivotMode = (floor (pivotValue + 0.5)) as integer
        if pivotMode < 1 or pivotMode > 4 do (append notes ("pivotMode " + (pivotMode as string) + " -> 4 (lens centre)"); pivotMode = 4)

        local resolved = YT_QuadLensParams outline:outline halfX:halfX halfY:halfY cornerRadius:rc \
            rayMin:rayMin rayMax:rayMax sides:sideCount heightSegs:rowCount frontOn:frontOn backOn:backOn \
            wallOn:wallOn frontCurv:c1 backCurv:c2 centreThickness:d frontApex:frontApex backApex:backApex isWelded:isWelded \
            frontEdge:frontEdge backEdge:backEdge chamferSegs:chamferSegs smooth:smooth \
            frontLoop:frontLoop backLoop:backLoop wallLoopFront:wallLoopFront wallLoopBack:wallLoopBack pivotMode:pivotMode

        -- info for the panel
        fn getRadiusText c = if c == 0 then "flat" else
            ((formattedPrint (1.0 / abs c) format:".5g") + (if c > 0 then " convex" else " concave"))
        local totalPower = getPower c1 c2 d iorValue
        local focalText = if (abs totalPower) < 1e-12 then "none (no power)" else
            ((formattedPrint (1.0 / totalPower) format:".5g") + "  (" + (formattedPrint (totalPower * getUnitsPerMeter()) format:".4g") + " D)")
        local info = #(
            "Front R: " + (getRadiusText c1),
            "Back R: " + (getRadiusText c2),
            "Depth: " + (formattedPrint (getSag c1 rayMax) format:".4g") + " / " + (formattedPrint (getSag c2 rayMax) format:".4g"),
            "Centre: " + (formattedPrint d format:".5g"),
            "Edge: " + (if isWelded then "0 (knife)" else (formattedPrint rimRange[1] format:".4g") +
                (if rimRange[2] - rimRange[1] > gap then " .. " + (formattedPrint rimRange[2] format:".4g") else "")),
            "Focal: " + focalText + " IOR " + (formattedPrint iorValue format:".4g"))
        #(resolved, notes, info)
    ),

    -- math ------------------------------------------------------------------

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
        local hi = 1.0 / (amax 1e-30 biggestSide)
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

    -- state: #(vertexOfId, points, quadIndices, cornerUVs, uvKeys, faceIslands, faceSmoothing, faceMaterials);
    -- keys already in order, smoothing = group bits
    fn addQuad layout state keys uvs seamSide island smoothing material =
    (
        local vertexOfId = state[1]
        local points = state[2]
        for c = 1 to 4 do
        (
            local id = layout.getKeyId keys[c]
            local vertexIndex
            if hasDictValue vertexOfId id then vertexIndex = vertexOfId[id]
            else (append points (layout.getKeyPoint keys[c]); vertexIndex = points.count; vertexOfId[id] = vertexIndex)
            append state[3] vertexIndex
            append state[4] uvs[c]
            append state[5] (((vertexIndex * 6 + island) * 2) + seamSide[c])
        )
        append state[6] island
        append state[7] smoothing
        append state[8] material
    ),

    fn getWallBits layout a isSharp =
        if isSharp and (mod ((layout.wrapAngle (a + layout.half)) / (2 * layout.half)) 2) == 1 then 8 else 4,

    -- islands: 1 wall, 2 front (+ its edge band), 3 back (+ its edge band).
    -- smoothing bits: 1 front, 2 back, 4 wall, 8 wall (other sides of a sharp rectangle), 16 / 32 flat chamfer
    -- front / back; a rounded edge band shares the bits of its surface and of the wall (soft on both sides).
    -- material parts (PRINCIPLES.md section 14): 1 front (top), 2 back (bottom), 3 wall, 5 chamfer.
    -- returns #(points, quadIndices, cornerUVs, uvKeys, faceIslands, faceSmoothing, faceMaterials)
    fn buildLensData p =
    (
        local sides = p.sides
        local n = sides / 4
        local half = sides / 8
        local cosTable = for k = 0 to n collect (cos (90.0 * k / n))
        cosTable[1] = 1.0
        cosTable[n + 1] = 0.0
        local sinTable = for k = 0 to n collect cosTable[n - k + 1]
        local tanLattice = for k = 0 to half collect (tan (45.0 * k / half))
        tanLattice[1] = 0.0
        tanLattice[half + 1] = 1.0
        local rowCount = p.heightSegs + (if p.wallLoopFront > 0 then 1 else 0) + (if p.wallLoopBack > 0 then 1 else 0)
        local side = n + 1
        local hemiBase = (rowCount + 1) * sides
        local cornerWeight = if p.outline == 3 then 0.5 * (amin 1.0 (p.cornerRadius / (amin p.halfX p.halfY))) else 0.0
        local layout = YT_QuadLensLayout outline:p.outline sides:sides half:half n:n rowCount:rowCount \
            topLevel:(if p.isWelded then 0 else rowCount) tanLattice:tanLattice cosTable:cosTable sinTable:sinTable \
            hemiBase:hemiBase edgeBase:(hemiBase + 2 * side * side * half) \
            halfX:p.halfX halfY:p.halfY cornerRadius:p.cornerRadius cornerWeight:cornerWeight \
            frontCurv:p.frontCurv backCurv:p.backCurv frontApex:p.frontApex backApex:p.backApex \
            frontEdge:p.frontEdge backEdge:p.backEdge chamferSegs:p.chamferSegs planCache:(Dictionary #integer) \
            frontLoop:p.frontLoop backLoop:p.backLoop wallLoopFront:p.wallLoopFront wallLoopBack:p.wallLoopBack
        local state = #(Dictionary #integer, #(), #(), #(), #(), #(), #(), #())
        local noSeam = #(0, 0, 0, 0)
        local isSharp = p.outline == 3 and p.cornerRadius == 0

        -- front and back: QuadSphere hemisphere lattice spread over the outline (inset by the edge band)
        local octantQuads = buildOctantQuads half
        for isFront in #(true, false) where (if isFront then p.frontOn else p.backOn) do
        (
            local island = if isFront then 2 else 3
            local surfaceBits = if isFront then 1 else 2
            for signY in #(1, -1) do for signX in #(1, -1) do for quad in octantQuads do
            (
                local lattice = for corner in quad collect #(corner[1] * signX, corner[2] * signY, corner[3])
                local unitPoints = for l in lattice collect layout.getUnitPoint l[1] l[2] l[3]
                local faceNormal = cross (unitPoints[3] - unitPoints[1]) (unitPoints[4] - unitPoints[2])
                local isOutward = (dot faceNormal (unitPoints[1] + unitPoints[2] + unitPoints[3] + unitPoints[4])) > 0
                local order = if isOutward == isFront then #(1, 2, 3, 4) else #(1, 4, 3, 2)
                local keys = for c in order collect layout.getLatticeKey lattice[c][1] lattice[c][2] lattice[c][3] isFront
                local uvs = for key in keys collect layout.getSurfaceUV key isFront
                addQuad layout state keys uvs noSeam island surfaceBits (if isFront then 1 else 2)
            )

            -- edge band: rows from the surface rim out to the top (bottom) of the wall
            if (layout.getBandRows isFront) > 0 do
            (
                local segs = layout.getBandRows isFront
                local loopRows = if (layout.getLoopInset isFront) > 0 then 1 else 0
                local chamferRows = segs - loopRows
                local order = if isFront then #(1, 4, 3, 2) else #(1, 2, 3, 4)
                local wallLevel = layout.getEquatorLevel isFront
                for r = 0 to segs - 1 do for a = 0 to sides - 1 do
                (
                    local uvKeys = #(layout.getEdgeKey isFront r a, layout.getEdgeKey isFront r (a + 1),
                        layout.getEdgeKey isFront (r + 1) (a + 1), layout.getEdgeKey isFront (r + 1) a)
                    local keys = for key in uvKeys collect
                        (if key[3] == segs then layout.getWallKey wallLevel key[4] else key)
                    -- the support loop row lies on the surface; the chamfer rows are the chamfer
                    local isLoopRow = r < loopRows
                    local bits = if isLoopRow then surfaceBits
                        else if chamferRows == 1 then (if isFront then 16 else 32) else surfaceBits + getWallBits layout a isSharp
                    local material = if isLoopRow then (if isFront then 1 else 2) else 5
                    local orderedKeys = #()
                    local orderedUVs = #()
                    for c in order do
                    (
                        append orderedKeys keys[c]
                        append orderedUVs (layout.getSurfaceUV uvKeys[c] isFront)
                    )
                    addQuad layout state orderedKeys orderedUVs noSeam island bits material
                )
            )
        )

        -- side wall, seam at +Y; u = length along the outline, v = z
        if p.wallOn do
        (
            local uAlong = #(0.0)
            local previous = layout.getBoundaryAtIndex n 0.0
            for s = 1 to sides do
            (
                local current = layout.getBoundaryAtIndex (n + s) 0.0
                append uAlong (uAlong[s] + distance previous current)
                previous = current
            )
            for i = 0 to rowCount - 1 do for a = 0 to sides - 1 do
            (
                local s = layout.wrapAngle (a - n)
                local keys = #(layout.getWallKey i a, layout.getWallKey i (a + 1), layout.getWallKey (i + 1) (a + 1), layout.getWallKey (i + 1) a)
                local us = #(uAlong[s + 1], uAlong[s + 2], uAlong[s + 2], uAlong[s + 1])
                local uvs = for c = 1 to 4 collect [us[c], (layout.getKeyPoint keys[c]).z]
                local farSide = if s == sides - 1 then 1 else 0
                addQuad layout state keys uvs #(0, farSide, farSide, 0) 1 (getWallBits layout a isSharp) 3
            )
        )

        packIslandsUV state[4] state[6]
        #(state[2], state[3], state[4], state[5], state[6], state[7], state[8])
    ),

    -- mesh ------------------------------------------------------------------

    fn buildTriMesh p =
    (
        local lensData = buildLensData p
        local points = lensData[1]
        local quadIndices = lensData[2]
        local cornerUVs = lensData[3]
        local uvKeys = lensData[4]
        local faceIslands = lensData[5]
        local faceSmoothing = lensData[6]
        local faceMaterials = lensData[7]
        local quadCount = faceIslands.count

        -- pivot: 1 bottom, 2 centre, 3 top (of the built mesh), 4 lens centre (as built)
        if p.pivotMode != 4 and points.count > 0 do
        (
            local zMin = 1e30
            local zMax = -1e30
            for point in points do (zMin = amin zMin point.z; zMax = amax zMax point.z)
            local zShift = if p.pivotMode == 1 then zMin else if p.pivotMode == 2 then 0.5 * (zMin + zMax) else zMax
            for i = 1 to points.count do points[i] = points[i] - [0, 0, zShift]
        )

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
        local lensMesh = trimesh()
        setMesh lensMesh vertices:points faces:triangles
        setNumTVerts lensMesh uvVertices.count
        for i = 1 to uvVertices.count do setTVert lensMesh i [uvVertices[i].x, uvVertices[i].y, 0.0]
        buildTVFaces lensMesh
        for f = 1 to triangles.count do
        (
            -- the quad diagonal is edge 3 of the first triangle and edge 1 of the second: hidden
            local quadIndex = (f + 1) / 2
            local isFirstHalf = (mod f 2) == 1
            setTVFace lensMesh f uvTriangles[f]
            setFaceSmoothGroup lensMesh f (if p.smooth then faceSmoothing[quadIndex] else 0)
            setFaceMatID lensMesh f p.matIdTable[faceMaterials[quadIndex]]
            setEdgeVis lensMesh f 1 isFirstHalf
            setEdgeVis lensMesh f 2 true
            setEdgeVis lensMesh f 3 (not isFirstHalf)
        )
        lensMesh
    ),

    fn getCacheKey p =
    (
        local text = ""
        for value in #(p.outline, p.halfX, p.halfY, p.cornerRadius, p.rayMin, p.rayMax, p.sides, p.heightSegs,
            p.frontOn, p.backOn, p.wallOn, p.frontCurv, p.backCurv, p.centreThickness, p.frontApex, p.backApex, p.isWelded, p.frontEdge, p.backEdge, p.chamferSegs, p.smooth,
            p.frontLoop, p.backLoop, p.wallLoopFront, p.wallLoopBack, p.pivotMode, p.matIdTable as string) do
            text += (if isKindOf value Float then formattedPrint value format:".17g" else value as string) + "|"
        text
    ),

    fn getCachedMesh p =
    (
        if meshCache == undefined or meshCache.count >= maxCachedMeshes do meshCache = Dictionary #string
        local cacheKey = getCacheKey p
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

    -- plugin entry: YT_QuadLensInput with any values -> #(mesh copy, notes, info lines)
    fn buildLensMesh input =
    (
        local resolved = resolveParams input
        resolved[1].matIdTable = getMatIdTable input.matIdTable resolved[2]
        lastParams = resolved[1]
        lastNotes = resolved[2]
        lastInfo = resolved[3]
        #(copy (getCachedMesh resolved[1]), resolved[2], resolved[3])
    )
)

YT_QuadLensCore = YT_QuadLensTool()

-- reloading the script while the Modify panel is open can leave the rollouts drawn with a stale layout
-- (clipped spinners): the panel is closed while the plugin is redefined and opened again at the end of the file
global YT_QuadPrimitivesReopenModify = try (getCommandPanelTaskMode() == #modify) catch false
if YT_QuadPrimitivesReopenModify do try (max create mode) catch ()

plugin simpleObject YT_QuadLens
    name:"QuadLens"
    classID:#(0x4c8d27e1, 0x2a6b93f5)
    category:"YT_Tools"
    version:2
(
    local isFixingSides = false
    local adjustNotes = #()
    local infoLines = #()
    local quadCount = 0

    parameters main rollout:params
    (
        outline type:#integer default:1 ui:ddlOutline
        radius type:#worldUnits default:10.0 ui:spnRadius
        width type:#worldUnits default:20.0 ui:spnWidth
        height type:#worldUnits default:14.0 ui:spnHeight
        cornerRadius type:#worldUnits default:3.0 ui:spnCorner
        sides type:#integer default:32 ui:spnSides
        thicknessAt type:#integer default:2 ui:ddlThicknessAt
        thickness type:#worldUnits default:1.5 ui:spnThickness

        on sides set value do
        (
            if not isFixingSides do
            (
                local snappedSides = YT_QuadLensCore.getSnappedSides value
                if snappedSides != value do (isFixingSides = true; sides = snappedSides; isFixingSides = false)
            )
        )
    )

    parameters curvatureBlock rollout:rltCurvature
    (
        curveMode type:#integer default:1 ui:ddlCurveMode
        frontType type:#integer default:1 ui:ddlFrontType
        frontRadius type:#worldUnits default:30.0 ui:spnFrontRadius
        frontDepth type:#worldUnits default:1.7 ui:spnFrontDepth
        backType type:#integer default:2 ui:ddlBackType
        backRadius type:#worldUnits default:30.0 ui:spnBackRadius
        backDepth type:#worldUnits default:1.7 ui:spnBackDepth
        focalLength type:#worldUnits default:30.0 ui:spnFocal
        diopters type:#float default:4.0 ui:spnDiopters
        ior type:#float default:1.5 ui:spnIor
        bend type:#float default:1.0 ui:spnBend
    )

    parameters partsBlock rollout:rltParts
    (
        frontOn type:#boolean default:true ui:chkFront
        backOn type:#boolean default:true ui:chkBack
        wallOn type:#boolean default:true ui:chkWall
        heightSegs type:#integer default:1 ui:spnWallSegs
    )

    parameters chamferBlock rollout:rltChamfer
    (
        chamferFront type:#boolean default:true ui:chkEdgeFront
        chamferBack type:#boolean default:true ui:chkEdgeBack
        chamferRadius type:#worldUnits default:0.0 ui:spnEdgeRadius
        chamferSegs type:#integer default:3 ui:spnEdgeSegs
    )

    parameters loopsBlock rollout:rltLoops
    (
        supportLoops type:#boolean default:false ui:chkSupportLoops
        loopInset type:#worldUnits default:0.05 ui:spnLoopInset
    )

    parameters pivotBlock rollout:rltPivot
    (
        pivotMode type:#integer default:4 ui:rdoPivot
    )

    parameters surfaceBlock rollout:rltSurface
    (
        smooth type:#boolean default:true ui:chkSmooth
    )

    parameters idsBlock rollout:rltIds
    (
        matIds type:#boolean default:true ui:chkMatIds
        matIdTop type:#integer default:1 ui:spnIdTop
        matIdBottom type:#integer default:2 ui:spnIdBottom
        matIdWall type:#integer default:3 ui:spnIdWall
        matIdChamfer type:#integer default:5 ui:spnIdChamfer
    )

    rollout params "QuadLens v1.4.0"
    (
        group "Outline"
        (
            dropdownlist ddlOutline "" items:#("Circle", "Ellipse", "Rectangle")
            spinner spnRadius "Radius:" type:#worldunits range:[0, 1e9, 10.0]
            spinner spnWidth "Width:" type:#worldunits range:[0, 1e9, 20.0]
            spinner spnHeight "Height:" type:#worldunits range:[0, 1e9, 14.0]
            spinner spnCorner "Corner radius:" type:#worldunits range:[0, 1e9, 3.0]
            spinner spnSides "Sides:" type:#integer range:[8, 256, 32] scale:8
            label lblSides "multiple of 8" align:#right
        )
        group "Thickness"
        (
            dropdownlist ddlThicknessAt "" items:#("At centre (axis fixed)", "At edge (wall fixed)")
            spinner spnThickness "Thickness:" type:#worldunits range:[0, 1e9, 1.5]
        )
        label lblQuadCount "" align:#left
        hyperLink lnkAuthor "by YT" address:"https://github.com/YegorTsyba/3dsMax-Scripts" across:3 align:#left offset:[0,6] color:(color 150 150 150) hoverColor:(color 210 210 210) visitedColor:(color 150 150 150)
        hyperLink lnkArtStation "ArtStation" address:"https://www.artstation.com/yegortsyba" align:#center offset:[-8,6] color:(color 90 170 255) hoverColor:(color 150 205 255) visitedColor:(color 90 170 255)
        hyperLink lnkDonate "♥ Donate" address:"https://github.com/YegorTsyba/3dsMax-Scripts/blob/main/DONATE.md" align:#right offset:[0,6] color:(color 255 105 135) hoverColor:(color 255 160 180) visitedColor:(color 255 105 135)

        fn refresh =
        (
            spnRadius.enabled = outline == 1
            spnWidth.enabled = spnHeight.enabled = outline > 1
            spnCorner.enabled = outline == 3
            lblQuadCount.text = "Quads: " + (quadCount as string)
        )
        on params open do try (refresh()) catch ()
        on ddlOutline selected index do try (refresh()) catch ()
    )

    rollout rltCurvature "Curvature"
    (
        dropdownlist ddlCurveMode "Set by:" items:#("Radius of curvature", "Depth (sag)", "Focal length", "Optical power (D)")
        label lblFront "Front surface (+Z)" align:#left
        dropdownlist ddlFrontType "" items:#("Convex", "Flat", "Concave")
        spinner spnFrontRadius "Radius:" type:#worldunits range:[0, 1e9, 30.0]
        spinner spnFrontDepth "Depth:" type:#worldunits range:[0, 1e9, 1.7]
        label lblBack "Back surface (-Z)" align:#left
        dropdownlist ddlBackType "" items:#("Convex", "Flat", "Concave")
        spinner spnBackRadius "Radius:" type:#worldunits range:[0, 1e9, 30.0]
        spinner spnBackDepth "Depth:" type:#worldunits range:[0, 1e9, 1.7]
        group "Optics"
        (
            spinner spnFocal "Focal length:" type:#worldunits range:[-1e9, 1e9, 30.0]
            label lblFocal "- = diverging, 0 = flat" align:#right
            spinner spnDiopters "Power (D):" range:[-1000, 1000, 4.0] scale:0.25
            spinner spnIor "IOR:" range:[1.01, 4, 1.5] scale:0.01
            spinner spnBend "Bend:" range:[-10, 10, 1] scale:0.05
            label lblBend "-1 flat front, 1 flat back" align:#right
        )
        edittext edtInfo "" height:84 readOnly:true labelOnTop:true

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

        -- only the controls that matter for the chosen curvature mode are enabled
        fn refresh =
        (
            local mode = curveMode
            ddlFrontType.enabled = ddlBackType.enabled = mode <= 2
            spnFrontRadius.enabled = mode == 1 and frontType != 2
            spnBackRadius.enabled = mode == 1 and backType != 2
            spnFrontDepth.enabled = mode == 2 and frontType != 2
            spnBackDepth.enabled = mode == 2 and backType != 2
            spnFocal.enabled = mode == 3
            spnDiopters.enabled = mode == 4
            spnBend.enabled = mode >= 3
            local text = ""
            for line in infoLines do
                for wrapped in (getWrappedLines line 26) do text += wrapped + "\r\n"
            edtInfo.text = text
        )
        on rltCurvature open do try (refresh()) catch ()
        on ddlCurveMode selected index do try (refresh()) catch ()
        on ddlFrontType selected index do try (refresh()) catch ()
        on ddlBackType selected index do try (refresh()) catch ()
    )

    rollout rltParts "Parts"
    (
        checkbox chkFront "Front surface (+Z)"
        checkbox chkBack "Back surface (-Z)"
        checkbox chkWall "Side wall"
        spinner spnWallSegs "Wall segs:" type:#integer range:[1, 1000, 1]

        fn refresh = (spnWallSegs.enabled = wallOn)
        on rltParts open do try (refresh()) catch ()
        on chkWall changed state do try (refresh()) catch ()
    )

    rollout rltChamfer "Chamfer"
    (
        checkbox chkEdgeFront "Front" across:2
        checkbox chkEdgeBack "Back"
        spinner spnEdgeRadius "Radius:" type:#worldunits range:[0, 1e9, 0.0]
        spinner spnEdgeSegs "Segments:" type:#integer range:[0, 99, 3]
        label lblEdgeHint1 "radius 0 = sharp rim" align:#right
        label lblEdgeHint2 "segs 0 = flat" align:#right

        fn refresh =
        (
            chkEdgeFront.enabled = frontOn
            chkEdgeBack.enabled = backOn
            local isOn = (chamferFront and frontOn) or (chamferBack and backOn)
            spnEdgeRadius.enabled = isOn
            spnEdgeSegs.enabled = isOn and chamferRadius > 0
        )
        on rltChamfer open do try (refresh()) catch ()
    )

    rollout rltLoops "Support loops" rolledUp:true
    (
        checkbox chkSupportLoops "Support loops (subdivision)"
        spinner spnLoopInset "Loop inset:" type:#worldunits range:[0, 1e9, 0.05]
        label lblLoopsHint "at the hard rims" align:#right

        fn refresh =
        (
            local hasRim = (frontOn or backOn) and (wallOn or chamferRadius > 0 or (frontOn and backOn))
            chkSupportLoops.enabled = hasRim
            spnLoopInset.enabled = hasRim and supportLoops
        )
        on rltLoops open do try (refresh()) catch ()
        on chkSupportLoops changed value do try (refresh()) catch ()
    )

    rollout rltPivot "Pivot" rolledUp:true
    (
        radiobuttons rdoPivot "" labels:#("Bottom", "Centre", "Top", "Lens centre") columns:2 align:#left
    )

    rollout rltSurface "Surface" rolledUp:true
    (
        checkbox chkSmooth "Smooth"
    )

    rollout rltIds "Material IDs" rolledUp:true
    (
        checkbox chkMatIds "Material IDs by part"
        spinner spnIdTop "Front (top):" type:#integer range:[1, 65535, 1]
        spinner spnIdBottom "Back (bottom):" type:#integer range:[1, 65535, 2]
        spinner spnIdWall "Wall:" type:#integer range:[1, 65535, 3]
        spinner spnIdChamfer "Chamfer:" type:#integer range:[1, 65535, 5]
        label lblIdsOff "off: all faces ID 1" align:#right
        button btnResetIds "Reset" width:100

        -- a spinner is enabled only when its part is built
        fn refresh =
        (
            spnIdTop.enabled = matIds and frontOn
            spnIdBottom.enabled = matIds and backOn
            spnIdWall.enabled = matIds and wallOn
            spnIdChamfer.enabled = matIds and chamferRadius > 0 and ((chamferFront and frontOn) or (chamferBack and backOn))
            btnResetIds.enabled = matIds
        )
        on rltIds open do try (refresh()) catch ()
        on chkMatIds changed value do try (refresh()) catch ()
        on btnResetIds pressed do
        (
            undo "Reset material IDs" on
            (
                local ids = YT_QuadLensCore.defaultMatIds
                matIdTop = ids[1]
                matIdBottom = ids[2]
                matIdWall = ids[3]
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

    -- keeps every open rollout in step with the parameters (disabled states, info, notes)
    fn refreshPanel =
    (
        try (if params.open do params.refresh()) catch ()
        try (if rltCurvature.open do rltCurvature.refresh()) catch ()
        try (if rltParts.open do rltParts.refresh()) catch ()
        try (if rltChamfer.open do rltChamfer.refresh()) catch ()
        try (if rltLoops.open do rltLoops.refresh()) catch ()
        try (if rltIds.open do rltIds.refresh()) catch ()
        try (if rltNotes.open do rltNotes.showNotes()) catch ()
    )

    on buildMesh do
    (
        local idTable = if matIds then #(matIdTop, matIdBottom, matIdWall, 4, matIdChamfer, 6) else undefined
        local input = YT_QuadLensInput outline:outline radius:radius width:width height:height cornerRadius:cornerRadius \
            sides:sides heightSegs:heightSegs thicknessAt:thicknessAt thickness:thickness curveMode:curveMode \
            frontOn:frontOn frontType:frontType frontRadius:frontRadius frontDepth:frontDepth \
            backOn:backOn backType:backType backRadius:backRadius backDepth:backDepth \
            focalLength:focalLength diopters:diopters ior:ior bend:bend wallOn:wallOn \
            chamferRadius:chamferRadius chamferSegs:chamferSegs chamferFront:chamferFront chamferBack:chamferBack smooth:smooth \
            supportLoops:supportLoops loopInset:loopInset pivotMode:pivotMode matIdTable:idTable
        local result = try (YT_QuadLensCore.buildLensMesh input) \
            catch (YT_QuadLensCore.lastError = getCurrentException(); #(trimesh(), #("Unexpected error: " + YT_QuadLensCore.lastError), #()))
        adjustNotes = result[2]
        infoLines = result[3]
        mesh = result[1]
        quadCount = mesh.numfaces / 2
        refreshPanel()
    )

    -- click the centre, drag the size; thickness and curvature follow the size
    tool create
    (
        on mousePoint click do case click of
        (
            1: nodeTM.translation = gridPoint
            2: #stop
        )
        on mouseMove click do if click == 2 do
        (
            local size
            if outline == 1 then (radius = amax 1e-4 (length [gridDist.x, gridDist.y]); size = radius)
            else
            (
                width = amax 2e-4 (2.0 * abs gridDist.x)
                height = amax 2e-4 (2.0 * abs gridDist.y)
                cornerRadius = 0.25 * (amin width height) / 2.0
                size = (amax width height) / 2.0
            )
            thickness = (if thicknessAt == 1 then 0.45 else 0.15) * size
            frontRadius = backRadius = 3.0 * size
            frontDepth = backDepth = 0.17 * size
            focalLength = 3.0 * size
        )
    )
)

if YT_QuadPrimitivesReopenModify do (YT_QuadPrimitivesReopenModify = false; try (max modify mode) catch ())
