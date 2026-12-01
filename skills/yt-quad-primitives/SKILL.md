---
name: yt-quad-primitives
description: Create all-quad spheres, hemispheres, cylinders, tubes, semi-cylinders, capsules, boxes, cubes, rounded boxes and optical lenses (convex / concave, set by radius, focal length or diopters, round or rectangular) with ready UVs, chamfers, fillets, support loops and material IDs in Autodesk 3ds Max, using the free YT_QuadSphere, YT_QuadCylinder, YT_QuadCapsule, YT_QuadBox and YT_QuadLens scripted primitives (MAXScript). Use when an agent drives 3ds Max (MCP bridge, MAXScript, 3dsmaxbatch) and needs a clean quad base mesh for subdivision, hard-surface or game assets, instead of the native Sphere, Capsule or ChamferBox with poles and triangles.
---

# Quad Primitives (YT_QuadSphere, YT_QuadCylinder, YT_QuadCapsule, YT_QuadBox, YT_QuadLens)

Five scripted objects for 3ds Max 2024+, version 1.4.1. Every face is a quad, UVs are on channel 1 inside 0..1,
and values that do not fit are adjusted instead of breaking the mesh.
Source: https://github.com/YegorTsyba/3dsMax-Scripts/tree/main/QuadPrimitives

## 1. Load (once per session)

```maxscript
fileIn @"<repo>\QuadPrimitives\YT_QuadSphere.ms"   -- same for YT_QuadCylinder, YT_QuadCapsule, YT_QuadBox, YT_QuadLens
```

Each file works on its own. Check: `YT_QuadBox != undefined`. Files in `...\scripts\startup\` are already loaded.
A scene with these objects needs the scripts loaded before it is opened.

## 2. Create

```maxscript
s = YT_QuadSphere radius:50 segs:8 hemisphere:true chamferRadius:2 pos:[0,0,0] name:"Dome"
c = YT_QuadCylinder radius:10 height:30 sides:32 chamferTop:true chamferRadius:1 chamferSegs:2
k = YT_QuadCapsule radius:10 height:50 sides:32 backHalf:false
b = YT_QuadBox width:20 length:10 height:5 chamferRadius:1 chamferSegs:3 supportLoops:true loopInset:0.2
r = YT_QuadBox width:30 length:20 height:4 cornerRadius:5 chamferRadius:1
l = YT_QuadLens outline:3 width:52 height:36 cornerRadius:10 curveMode:4 diopters:-2.5 thickness:1
```

Lengths are in system units (`units.SystemType`). Edit later by setting the property (`c.height = 40`);
`convertToPoly obj` gives an Editable Poly. Every creation and change is one undo step.

## 3. Shared parameters (all five tools)

| Name | Type | Default | Meaning |
|---|---|---|---|
| `chamferRadius` | worldUnits | tool | 0 = sharp edge |
| `chamferSegs` | integer | 3 | like the Chamfer modifier: **0 = one flat segment, n = n + 1 rounded** |
| `supportLoops` | boolean | false | one extra edge loop on each side of every hard edge (for TurboSmooth) |
| `loopInset` | worldUnits | 0.02 (lens 0.05) | distance of a support loop from its edge; reduced if it does not fit |
| `pivotMode` | integer | tool | 1 bottom, 2 centre, 3 top, 4+ per tool (below) |
| `matIds` | boolean | true | false = every face ID 1 |
| `matIdTop`, `matIdBottom`, `matIdWall`, `matIdSlice`, `matIdChamfer`, `matIdCorner` | integer 1..65535 | 1, 2, 3, 4, 5, 6 | ID per part; each tool has only the parts it builds |

Material ID pattern: **1 top, 2 bottom, 3 wall, 4 slice, 5 chamfer, 6 chamfer corner** (top = top cap, top dome,
front surface of a lens; bottom = bottom cap, bottom dome, flat cap of a hemisphere, back surface of a lens).

## 4. Tool parameters

### YT_QuadSphere — default pivot 4 (sphere centre)

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `radius` | worldUnits | >= 0 | 1.0 | |
| `segs` | integer | 2..64, **even** | 8 | quads along one cube edge; odd snaps up. Full sphere `6 * segs^2` quads |
| `hemisphere` | boolean | | false | keep z >= 0 |
| `capBottom` | boolean | | true | hemisphere only: close it with a flat quad cap (false = open equator) |
| `chamferRadius`, `chamferSegs` | | | 0.0, 3 | rim chamfer of a capped hemisphere |
| `uvBalance` | float | 0..1 | 0.5 | 0 = straight UV lines, 1 = even texel density |
| `smooth` | boolean | | true | |
| `pivotMode` | integer | 1..4 | 4 | 4 = sphere centre |

IDs: top half / dome `matIdTop`, bottom half / flat cap `matIdBottom`, chamfer `matIdChamfer`.

### YT_QuadCylinder — default pivot 1 (bottom), height along +Z

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `radius`, `height` | worldUnits | height may be negative | 1.0, 2.0 | |
| `sides` | integer | 8..1024, **multiple of 8** | 16 | other values snap to a multiple of 8 |
| `heightSegs` | integer | 1..1000 | 4 | rows on the straight wall |
| `semi` | boolean | | false | front half (y <= 0) closed with a flat quad face (slice) |
| `capTop`, `capBottom` | boolean | | true | quad-grid caps; false = open (tube) |
| `capInset` | worldUnits | >= 0 | 0.2 | ring between cap edge and grid; below 1% of radius it is dropped |
| `chamferTop`, `chamferBottom` | boolean | | false | |
| `chamferRadius`, `chamferSegs` | | 0..63 segs | 0.1, 3 | |
| `pivotMode` | integer | 1..3 | 1 | |

### YT_QuadCapsule — default pivot 1 (bottom), axis along +Z

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `radius` | worldUnits | >= 0 | 1.0 | domes and wall |
| `height` | worldUnits | >= 0 | 4.0 | **overall height, domes included** (`heightType` 1) |
| `heightType` | integer | 1..2 | 1 | 2 = `height` is the straight middle between the dome centres |
| `sides` | integer | 8..256, multiple of 8 | 16 | each dome is a QuadSphere half with `segs = sides / 4` |
| `heightSegs` | integer | 1..1000 | 4 | rows on the middle wall |
| `hemisphereTop`, `middle`, `hemisphereBottom` | boolean | | true | parts on / off |
| `frontHalf`, `backHalf` | boolean | | true | y <= 0 / y >= 0 |
| `capSlice` | boolean | | true | one half only: close the cut with a flat quad face |
| `uvBalance`, `smooth` | | | 0.5, true | as QuadSphere |
| `pivotMode` | integer | 1..5 | 1 | 4 top dome centre, 5 bottom dome centre |

No chamfer. Support loops only along the slice border of a half capsule.

### YT_QuadBox — default pivot 1 (bottom)

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `width`, `length`, `height` | worldUnits | height may be negative | 1.0 | X, Y, Z |
| `cube` | boolean | | false | length, height and their segments follow width |
| `widthSegs`, `lengthSegs`, `heightSegs` | integer | 1..1000 | 1 | |
| `capTop`, `capBottom` | boolean | | true | false = open |
| `chamferRadius`, `chamferSegs` | | 0..64 segs | 0.0, 3 | every edge; corners are quad patches. A flat chamfer (0 segs) has one line along its middle: the corners need it to stay all quads |
| `cornerRadius` | worldUnits | 0..half of width / length | 0.0 | **> chamferRadius: rounded rectangle extruded**, with a rim chamfer on top / bottom |
| `cornerSegs` | integer | 2..512, **even** | 8 | segments of one rounded corner; odd is built as the next even value (listed in notes) |
| `pivotMode` | integer | 1..3 | 1 | |

IDs: top 1, bottom 2, all sides 3, chamfer 5, chamfer corner patches 6 (box shape only).

### YT_QuadLens — default pivot 4 (lens centre), front faces +Z

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `outline` | integer | 1..3 | 1 | 1 circle, 2 ellipse, 3 rectangle |
| `radius` | worldUnits | | 10 | circle |
| `width`, `height`, `cornerRadius` | worldUnits | | 20, 14, 3 | ellipse / rectangle along X, Y |
| `sides` | integer | 8..256, multiple of 8 | 32 | around the rim |
| `thicknessAt` | integer | 1..2 | 2 | 1 at the centre (axis fixed), 2 at the edge (wall fixed) |
| `thickness` | worldUnits | >= 0 | 1.5 | at that place; 0 at the edge = knife edge |
| `curveMode` | integer | 1..4 | 1 | 1 radius, 2 depth (sag), 3 focal length, 4 diopters |
| `frontType`, `backType` | integer | 1..3 | 1, 2 | 1 convex, 2 flat, 3 concave (modes 1, 2); a new lens is plano-convex |
| `frontRadius`, `backRadius` | worldUnits | | 30 | mode 1 |
| `frontDepth`, `backDepth` | worldUnits | | 1.7 | mode 2 |
| `focalLength` | worldUnits | any, negative = diverging | 30 | mode 3 |
| `diopters` | float | -1000..1000 | 4 | mode 4, 1/m; scene units converted |
| `ior`, `bend` | float | 1.01..4, -10..10 | 1.5, 1 | modes 3, 4; bend -1 flat front, 0 equal, 1 flat back, > 1 meniscus |
| `frontOn`, `backOn`, `wallOn` | boolean | | true | parts |
| `heightSegs` | integer | 1..1000 | 1 | rows on the side wall |
| `chamferFront`, `chamferBack` | boolean | | true | rims that get the chamfer |
| `chamferRadius`, `chamferSegs` | | 0..99 segs | 0.0, 3 | |
| `smooth` | boolean | | true | |
| `pivotMode` | integer | 1..4 | 4 | |

IDs: front 1, back 2, side wall 3, rim chamfer 5. After a build, `YT_QuadLensCore.lastParams` holds `frontCurv`,
`backCurv` (signed, + = convex), `centreThickness`, `frontApex`, `backApex`.

## 5. Verify

- **Read parameters back.** `segs` (sphere) and `sides` (cylinder, capsule, lens) are snapped and written back to the object.
  Other adjustments are listed in `YT_Quad<Tool>Core.lastNotes` (for example `YT_QuadBoxCore.lastNotes`) and in
  the Notes rollout. Empty array = nothing adjusted.
- **Quads only:** `p = convertToPoly (copy obj)`; every `polyop.getFaceDeg p i == 4`; delete `p`.
- **Size:** `obj.max - obj.min` (box: width x length x height; capsule with `heightType` 1: height overall).

## 6. Gotchas

- 1.4.0 changed meanings: `chamferSegs` 0 is now the flat chamfer (before: 1); QuadCapsule `height` is now overall
  and its `pivotMode` order is 1 bottom ... 5 bottom dome centre; QuadLens chamfer ID is 5 (before 4).
- Parameters moved into new rollouts start from their defaults when a scene saved with an older version is opened.
- MAXScript names are case-insensitive (`heightSegs` = `heightsegs`).
