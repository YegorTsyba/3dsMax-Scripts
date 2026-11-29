---
name: yt-quad-primitives
description: Create all-quad spheres, hemispheres, cylinders, tubes and semi-cylinders with ready UVs, chamfers and fillets in Autodesk 3ds Max, using the free YT_QuadSphere and YT_QuadCylinder scripted primitives (MAXScript). Use when an agent drives 3ds Max (MCP bridge, MAXScript, 3dsmaxbatch) and needs a clean quad sphere or cylinder for subdivision modeling, hard-surface base meshes, game assets or anything that will get TurboSmooth, instead of the standard Sphere/Cylinder with triangle poles and fans.
---

# Quad Primitives (YT_QuadSphere, YT_QuadCylinder)

Two parametric objects for 3ds Max 2024+. Every face is a quad, UVs are generated (channel 1, inside 0..1),
and invalid parameters are adjusted instead of breaking the mesh. Source: https://github.com/YegorTsyba/3dsMax-Scripts

## 1. Load (once per 3ds Max session)

The scripts define scripted plugins. They must be loaded before creating objects and before opening a scene
that contains them.

```maxscript
fileIn @"<repo>\QuadPrimitives\YT_QuadSphere.ms"
fileIn @"<repo>\QuadPrimitives\YT_QuadCylinder.ms"
```

Check: `YT_QuadSphere != undefined and YT_QuadCylinder != undefined` returns true.
If the files sit in `...\scripts\startup\`, they are already loaded.

## 2. Create

All parameters are keyword arguments; omitted ones use the defaults below. Standard node arguments work too
(`pos:`, `name:`, `wirecolor:`).

```maxscript
s = YT_QuadSphere radius:50 segs:8 hemisphere:false uvBalance:0.5 pos:[0,0,0] name:"Ball"
c = YT_QuadCylinder radius:10 height:30 sides:32 heightSegs:4 chamferTop:true chamferRadius:1 chamferSegs:3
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

## 4. Verify after building

- **Read the parameters back.** Values that did not fit (odd segments, sides not a multiple of 8, a chamfer
  larger than the radius, an inset larger than the cap) are adjusted and written back.
  The adjusted value is what was built.
- QuadSphere face count: `6 * segs^2` quads (hemisphere: `3 * segs^2`).
  Check with `getNumFaces (convertToPoly (copy s))` and delete the copy.
- Bounding box: sphere `[-r,-r,-r]..[r,r,r]` (hemisphere z from 0); cylinder z from 0 to `height`, xy within `radius`.
- After `convertToPoly`, every polygon has 4 vertices: `polyop.getFaceDeg obj i == 4`.

## 5. Gotchas

- MAXScript names are case-insensitive: `heightSegs` and `heightsegs` are the same parameter.
- A saved scene with these objects needs the scripts loaded again when it is reopened (normal for scripted plugins).
- Creation and every parameter change are one undo step each.
- Version 1.1.0 renamed `segments` -> `segs` and `chamferR` -> `chamferRadius` (glossary names). Old names do not exist.
