# Quad Primitives for 3ds Max

Five parametric primitives made of quads only: **QuadSphere**, **QuadCylinder**, **QuadCapsule**, **QuadBox**,
**QuadLens**. UVs are ready, chamfers are built in, and nothing you type breaks the mesh.
Pure MAXScript: no plugins, no DLLs.

![QuadSphere, QuadCapsule, QuadCylinder, QuadBox, QuadLens](images/hero_all.png)

| | |
|---|---|
| **Version** | 1.4.1 (2026-12-02) |
| **Download** | **[QuadPrimitives_v1.4.1.zip](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/QuadPrimitives-v1.4.1/QuadPrimitives_v1.4.1.zip)** (all five scripts) |
| **3ds Max** | 2024 and newer |
| **Where** | Create > Geometry > **YT_Tools** |
| **License** | free for personal and commercial use |

## Why

The native Capsule has poles full of triangles; ChamferBox puts poles and triangles on every corner.
Quad Primitives are all quads, so TurboSmooth, edge loops and UVs behave.

![Native Capsule and ChamferBox (cream) next to QuadCapsule and QuadBox (blue)](images/compare.png)

*Cream: native 3ds Max Capsule and ChamferBox. Blue: QuadCapsule and QuadBox.*

## The primitives

| Primitive | What it builds |
|---|---|
| **QuadSphere** | sphere from a spherified cube; hemisphere, open or with a flat cap and a rim chamfer |
| **QuadCylinder** | quad-grid caps (no fans), chamfer or fillet top / bottom, semi-cylinder, open tube |
| **QuadCapsule** | capsule as a kit: each dome, the middle, the front and back half on / off |
| **QuadBox** | box or cube with chamfered or rounded edges; or a rounded rectangle extruded |
| **QuadLens** | lens: each side convex, flat or concave; set by radius, depth, focal length or diopters; circle, ellipse or rectangle |

![Capped hemisphere, semi-cylinder, tube, half capsule, rounded box, concave and meniscus lens](images/variants.png)

## Same in every tool

- **UVs** on channel 1, packed into 0..1 with even texel density. No unwrapping.
- **Material IDs** by part: 1 top, 2 bottom, 3 wall, 4 slice, 5 chamfer, 6 chamfer corner. Each one can be changed.
- **Support loops** next to every hard edge, for TurboSmooth (off by default).
- **Pivot:** 1 bottom, 2 centre, 3 top; 4+ per tool (sphere centre, dome centre, lens centre).
- **Chamfer segments** count like the Chamfer modifier: 0 = one flat segment, n = n + 1 rounded.
- **Nothing breaks it.** Values that do not fit are adjusted and listed in the **Notes** rollout.

![The five primitives with a UV checker](images/uv_checker.png)

## Install

1. [Download the zip](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/QuadPrimitives-v1.4.1/QuadPrimitives_v1.4.1.zip),
   or single `.ms` files from this folder.
2. Drag the `.ms` files into a 3ds Max viewport (or **Scripting > Run Script**). Each file works on its own.
3. **Create > Geometry > YT_Tools**.

To load them on every start, copy the files to `%LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\`.
Scenes with these objects need the scripts loaded, like any scripted plugin.

## Parameters

Size and segments sit in the first rollout. Then **Caps** / **Parts**, **Chamfer**, and the rollouts
**Support loops**, **Pivot**, **Surface**, **Material IDs**, **Notes** (closed by default, open below).

| QuadSphere | QuadCylinder | QuadCapsule | QuadBox | QuadLens |
|:---:|:---:|:---:|:---:|:---:|
| <img src="images/panel_quadsphere.png" width="170" alt="QuadSphere Modify panel"> | <img src="images/panel_quadcylinder.png" width="170" alt="QuadCylinder Modify panel"> | <img src="images/panel_quadcapsule.png" width="170" alt="QuadCapsule Modify panel"> | <img src="images/panel_quadbox.png" width="170" alt="QuadBox Modify panel"> | <img src="images/panel_quadlens.png" width="170" alt="QuadLens Modify panel"> |

| Primitive | Main parameters |
|---|---|
| QuadSphere | `radius`, `segs` (even, 2..64), `hemisphere`, `capBottom`, `chamferRadius`, `chamferSegs`, `uvBalance` |
| QuadCylinder | `radius`, `height`, `sides` (multiple of 8), `heightSegs`, `semi`, `capTop`, `capBottom`, `capInset`, `chamferTop`, `chamferBottom`, `chamferRadius`, `chamferSegs` |
| QuadCapsule | `radius`, `height` (overall; `heightType` 2 = between dome centres), `sides`, `heightSegs`, `hemisphereTop`, `middle`, `hemisphereBottom`, `frontHalf`, `backHalf`, `capSlice` |
| QuadBox | `width`, `length`, `height`, `cube`, `widthSegs`, `lengthSegs`, `heightSegs`, `capTop`, `capBottom`, `chamferRadius`, `chamferSegs`, `cornerRadius`, `cornerSegs` |
| QuadLens | `outline` (circle, ellipse, rectangle), `radius` or `width` / `height` / `cornerRadius`, `thickness`, `thicknessAt`, `curveMode`, `frontType`, `backType`, `frontRadius`, `backRadius`, `focalLength`, `diopters`, `ior`, `bend`, `chamferRadius`, `chamferSegs` |

All tools also have `supportLoops`, `loopInset`, `pivotMode`, `matIds` and `matIdTop` ... `matIdCorner`.
Full reference with types, ranges and defaults: [agent skill](../skills/yt-quad-primitives/SKILL.md).

## From MAXScript

```maxscript
YT_QuadSphere radius:50 segs:8 hemisphere:true chamferRadius:2
YT_QuadCylinder radius:10 height:30 sides:32 chamferTop:true chamferRadius:1 chamferSegs:2 supportLoops:true
YT_QuadCapsule radius:10 height:50 sides:32 backHalf:false
YT_QuadBox width:20 length:10 height:5 chamferRadius:1 chamferSegs:3
YT_QuadLens outline:3 width:52 height:36 cornerRadius:10 curveMode:4 diopters:-2.5 thickness:1
```

Every change is one undo step.

## Tests

Headless tests for QuadSphere, QuadCylinder, QuadCapsule and QuadLens (`3dsmaxbatch.exe tests\YT_<Tool>_tests.ms`): parameter guards (NaN, infinity,
negative and huge values), quads only, UVs inside 0..1, closed meshes, instances, undo; for QuadLens also the optics.

## Author

**Yegor Tsyba**. More free tools: **[artstation.com/yegortsyba](https://www.artstation.com/yegortsyba)**.
Please share this link rather than re-uploading the scripts. [Donations ♥](../DONATE.md) are gratefully accepted.

Free for personal and commercial use, provided "as is"; save your scene before use. Full text in each script's header.
