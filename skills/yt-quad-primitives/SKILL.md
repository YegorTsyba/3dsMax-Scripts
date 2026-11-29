---
name: yt-quad-primitives
description: Create all-quad spheres, hemispheres, cylinders, tubes, semi-cylinders, capsules, domes and optical lenses (convex / concave, set by radius, focal length or diopters, round or rectangular like glasses) with ready UVs, chamfers and fillets in Autodesk 3ds Max, using the free YT_QuadSphere, YT_QuadCylinder, YT_QuadCapsule and YT_QuadLens scripted primitives (MAXScript). Use when an agent drives 3ds Max (MCP bridge, MAXScript, 3dsmaxbatch) and needs a clean quad sphere, cylinder, capsule or lens for subdivision modeling, hard-surface base meshes, game assets or anything that will get TurboSmooth, instead of the standard primitives with triangle poles and fans.
---

# Quad Primitives (YT_QuadSphere, YT_QuadCylinder, YT_QuadCapsule, YT_QuadLens)

Four parametric objects for 3ds Max 2024+. Every face is a quad, UVs are generated (channel 1, inside 0..1),
and invalid parameters are adjusted instead of breaking the mesh. Source: https://github.com/YegorTsyba/3dsMax-Scripts

## 1. Load (once per 3ds Max session)

The scripts define scripted plugins. They must be loaded before creating objects and before opening a scene
that contains them.

```maxscript
fileIn @"<repo>\QuadPrimitives\YT_QuadSphere.ms"
fileIn @"<repo>\QuadPrimitives\YT_QuadCylinder.ms"
fileIn @"<repo>\QuadPrimitives\YT_QuadCapsule.ms"
fileIn @"<repo>\QuadPrimitives\YT_QuadLens.ms"
```

Each file works on its own; load only the ones you need.
Check: `YT_QuadSphere != undefined and YT_QuadCylinder != undefined` returns true (same for the others).
If the files sit in `...\scripts\startup\`, they are already loaded.

## 2. Create

All parameters are keyword arguments; omitted ones use the defaults below. Standard node arguments work too
(`pos:`, `name:`, `wirecolor:`).

```maxscript
s = YT_QuadSphere radius:50 segs:8 hemisphere:false uvBalance:0.5 pos:[0,0,0] name:"Ball"
c = YT_QuadCylinder radius:10 height:30 sides:32 heightSegs:4 chamferTop:true chamferRadius:1 chamferSegs:3
k = YT_QuadCapsule radius:10 height:30 sides:32 heightSegs:6 backHalf:false pivotMode:3
l = YT_QuadLens radius:20 frontRadius:60 backType:3 backRadius:90 thickness:3 chamferRadius:0.4
g = YT_QuadLens outline:3 width:52 height:36 cornerRadius:10 curveMode:4 diopters:-2.5 thickness:1
```

Lengths are in **current system units** (check `units.SystemType`), exactly like the native Sphere/Cylinder.
To edit later, set the property: `c.height = 40`. To get an Editable Poly: `convertToPoly c`.

## 3. Parameters

### YT_QuadSphere — pivot at the centre

| Name | Type | Unit | Range | Default | Meaning |
|---|---|---|---|---|---|
| `radius` | worldUnits | system units | >= 0 | 1.0 | sphere radius |
| `segs` | integer | count | 2..64, **even** | 8 | quads along one edge of the base cube; odd values snap to the next even value |
| `hemisphere` | boolean | | | false | keep only z >= 0, open at the equator |
| `uvBalance` | float | ratio | 0..1 | 0.5 | 0 = straight UV grid lines, 1 = even texel density |
| `smooth` | boolean | | | true | one smoothing group on all faces |

### YT_QuadCylinder — pivot at the bottom centre, height along +Z

| Name | Type | Unit | Range | Default | Meaning |
|---|---|---|---|---|---|
| `radius` | worldUnits | system units | >= 0 | 1.0 | cylinder radius |
| `height` | worldUnits | system units | any (negative builds down) | 2.0 | height |
| `sides` | integer | count | 8..1024, **multiple of 8** | 16 | segments around; other values snap to a multiple of 8 |
| `heightSegs` | integer | count | 1..1000 | 4 | rows on the straight part of the wall |
| `capTop`, `capBottom` | boolean | | | true | quad-grid caps; false = open end (tube) |
| `capInset` | worldUnits | system units | >= 0 | 0.2 | ring between the cap edge and the cap grid; 0 = none |
| `semi` | boolean | | | false | keep the front half (y <= 0), closed with a flat quad face |
| `chamferTop`, `chamferBottom` | boolean | | | false | chamfer / fillet the top / bottom edge |
| `chamferRadius` | worldUnits | system units | >= 0 | 0.1 | chamfer / fillet size |
| `chamferSegs` | integer | count | 1..64 | 3 | 1 = flat 45 degree chamfer, 2+ = rounded fillet |

Material IDs (cylinder): 1 = top cap, 2 = bottom cap, 3 = wall, 4 = flat face of the semi-cylinder.
Smoothing groups are set automatically: hard edges stay sharp, fillets are smooth.

### YT_QuadCapsule — pivot set by `pivotMode`, axis along +Z

| Name | Type | Unit | Range | Default | Meaning |
|---|---|---|---|---|---|
| `radius` | worldUnits | system units | >= 0 | 1.0 | radius of the hemispheres and the wall |
| `height` | worldUnits | system units | >= 0, at most 1000 x radius | 2.0 | length of the straight middle; 0 = sphere |
| `sides` | integer | count | 8..256, **multiple of 8** | 16 | segments around; each hemisphere is a QuadSphere with `segs = sides / 4` |
| `heightSegs` | integer | count | 1..1000 | 4 | rows on the middle wall |
| `hemisphereTop`, `middle`, `hemisphereBottom` | boolean | | | true | build the top dome, the middle wall, the bottom dome |
| `frontHalf`, `backHalf` | boolean | | | true | build y <= 0 / y >= 0 |
| `capSlice` | boolean | | | true | with one half only, close the cut at y = 0 with a flat quad face |
| `uvBalance` | float | ratio | 0..1 | 0.5 | hemisphere UVs as in QuadSphere |
| `smooth` | boolean | | | true | smoothing groups (round surface smooth, slice hard) |
| `pivotMode` | integer | choice | 1..5 | 5 | 1 top end, 2 top hemisphere centre, 3 centre, 4 bottom hemisphere centre, 5 bottom end |

Material IDs: 1 = top hemisphere, 2 = bottom hemisphere, 3 = middle wall, 4 = slice face.
The hemisphere centres are `height` apart; switching parts off never moves the remaining parts.

### YT_QuadLens — optical axis along Z, front surface faces +Z

| Name | Type | Unit | Range | Default | Meaning |
|---|---|---|---|---|---|
| `outline` | integer | choice | 1..3 | 1 | 1 circle, 2 ellipse, 3 rectangle |
| `radius` | worldUnits | system units | >= 0 | 10 | circle radius |
| `width`, `height` | worldUnits | system units | >= 0, at most 1000:1 | 20, 14 | ellipse / rectangle size along X, Y |
| `cornerRadius` | worldUnits | system units | 0..half the short side | 3 | rectangle corner rounding; 0 = sharp |
| `sides` | integer | count | 8..256, **multiple of 8** | 32 | segments around the rim |
| `thicknessAt` | integer | choice | 1..2 | 2 | 1 at the centre (axis fixed), 2 at the edge (wall fixed) |
| `thickness` | worldUnits | system units | >= 0 | 1.5 | thickness at that place |
| `curveMode` | integer | choice | 1..4 | 1 | 1 radius of curvature, 2 depth (sag), 3 focal length, 4 optical power (D) |
| `frontOn`, `backOn` | boolean | | | true | build the front (+Z) / back (-Z) surface |
| `frontType`, `backType` | integer | choice | 1..3 | 1 | 1 convex, 2 flat, 3 concave (modes 1, 2) |
| `frontRadius`, `backRadius` | worldUnits | system units | >= half size | 30 | radius of curvature (mode 1); smaller -> hemisphere |
| `frontDepth`, `backDepth` | worldUnits | system units | 0..half size | 1.7 | sag at the furthest rim point (mode 2) |
| `focalLength` | worldUnits | system units | any, 0 = no power | 30 | mode 3; negative = diverging |
| `diopters` | float | 1 / meter | any | 4 | mode 4; scene units are converted |
| `ior` | float | | 1.01..4 | 1.5 | index of refraction |
| `bend` | float | | -10..10 | 0 | modes 3, 4: -1 flat front, 0 equal, 1 flat back, > 1 meniscus |
| `wallOn` | boolean | | | true | build the side wall |
| `heightSegs` | integer | count | 1..1000 | 1 | rows on the side wall |
| `chamferRadius` | worldUnits | system units | >= 0 | 0 | rim chamfer / round size; 0 = sharp rim |
| `chamferSegs` | integer | count | 1..100 | 3 | 1 = flat chamfer, 2+ = round |
| `chamferFront`, `chamferBack` | boolean | | | true | which rims get the chamfer |
| `smooth` | boolean | | | true | smoothing groups |

"Half size" = distance from the axis to the furthest rim point. Pivot: with `thicknessAt:2` the middle of the side
wall (wall from `-t/2` to `+t/2`; each surface bulges out of the wall, a concave dip is limited by the thickness);
with `thicknessAt:1` the middle of the optical axis (surfaces cross it at `+d/2` and `-d/2`).
Material IDs: 1 = front, 2 = back, 3 = side wall, 4 = rim chamfer.
After a build, `YT_QuadLensCore.lastParams` holds the resolved curvatures (`frontCurv`, `backCurv`, signed,
+ = convex), `centreThickness`, `frontApex` / `backApex`, and `YT_QuadLensCore.lastNotes` lists the adjustments.

## 4. Verify after building

- **Read the parameters back.** QuadSphere and QuadCylinder adjust values that did not fit (odd segments, sides
  not a multiple of 8, a chamfer larger than the radius, an inset larger than the cap) and write them back.
  QuadCapsule and QuadLens snap `sides` the same way; other conflicts are resolved for the build and listed in
  the panel and in `YT_QuadCapsuleCore.lastNotes` / `YT_QuadLensCore.lastNotes`.
- QuadSphere face count: `6 * segs^2` quads (hemisphere: `3 * segs^2`).
  Check with `getNumFaces (convertToPoly (copy s))` and delete the copy.
- QuadCapsule (n = sides / 4, h = 1 for one half, 2 for both): each hemisphere `1.5 * n^2 * h`, middle wall
  `sides / 2 * heightSegs * h`. Default capsule: 160 quads.
- QuadLens (n = sides / 4): each surface `3 * n^2`, side wall `sides * heightSegs`, each chamfered rim
  `sides * chamferSegs`. Default lens: 416 quads, closed.
- Bounding box: sphere `[-r,-r,-r]..[r,r,r]` (hemisphere z from 0); cylinder z from 0 to `height`, xy within `radius`;
  lens xy exactly the outline.
- After `convertToPoly`, every polygon has 4 vertices: `polyop.getFaceDeg obj i == 4`.

## 5. Gotchas

- MAXScript names are case-insensitive: `heightSegs` and `heightsegs` are the same parameter.
- A saved scene with these objects needs the scripts loaded again when it is reopened (normal for scripted plugins).
- Creation and every parameter change are one undo step each.
- Version 1.1.0 renamed `segments` -> `segs` and `chamferR` -> `chamferRadius` (glossary names). Old names do not exist.
