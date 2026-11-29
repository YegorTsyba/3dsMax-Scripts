# Quad Primitives for 3ds Max

**QuadSphere**, **QuadCylinder**, **QuadCapsule** and **QuadLens**: parametric primitives that are made of quads
only and come with ready UVs. They are plain MAXScript scripted objects, so there are no plugins to install and no
DLLs. You create and edit them like the standard Sphere and Cylinder.

![QuadSphere, hemisphere, QuadCylinder with fillets, semi-cylinder and open tube](images/hero_topology.png)

![The same objects with a UV checker: no unwrapping needed](images/hero_uv_checker.png)

| | |
|---|---|
| **Version** | 1.3.0 (2026-11-29) |
| **Download** | **[QuadPrimitives_v1.3.0.zip](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/QuadPrimitives-v1.3.0/QuadPrimitives_v1.3.0.zip)** (all four scripts) |
| **3ds Max** | 2024 and newer |
| **Language** | pure MAXScript, no .NET / C# / Python |
| **Where** | Create > Geometry > **YT_Tools** |
| **License** | free for personal and commercial use |

## Files

| File | What it is |
|---|---|
| [`YT_QuadSphere.ms`](YT_QuadSphere.ms) | QuadSphere primitive (sphere / hemisphere) |
| [`YT_QuadCylinder.ms`](YT_QuadCylinder.ms) | QuadCylinder primitive (cylinder / semi-cylinder / tube, chamfers, fillets) |
| [`YT_QuadCapsule.ms`](YT_QuadCapsule.ms) | QuadCapsule primitive (capsule kit: domes, tube, halves, slice face) |
| [`YT_QuadLens.ms`](YT_QuadLens.ms) | QuadLens primitive (optical lens kit: convex / concave sides, focal length, round or rectangular outline) |
| [`tests/`](tests/) | headless tests for every script (3dsmaxbatch) |
| [`CHANGELOG.md`](CHANGELOG.md) | version history |

## Install

1. [Download the zip](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/QuadPrimitives-v1.3.0/QuadPrimitives_v1.3.0.zip) and unzip it, or download single `.ms` files from this folder.
2. Drag the `.ms` files you need into a 3ds Max viewport, or run them with **Scripting > Run Script**.
   Each file works on its own.
3. Open **Create > Geometry**, choose **YT_Tools** in the drop-down list and click **QuadSphere**, **QuadCylinder**,
   **QuadCapsule** or **QuadLens**.

To load them on every start, copy the files to
`%LOCALAPPDATA%\Autodesk\3dsMax\<version> - 64bit\ENU\scripts\startup\`.

Scenes that contain these objects need the scripts loaded too, the same as any scripted plugin.

---

## QuadSphere

<table><tr>
<td width="74%"><img src="images/sphere_segments.png" alt="QuadSphere with 2, 4, 8 and 16 segments"></td>
<td><img src="images/panel_quadsphere.png" alt="QuadSphere panel"></td>
</tr></table>

A sphere built from a subdivided cube that is pushed out onto the sphere ("spherified cube").
There are no poles full of triangles: every face is a quad, and there are only 8 corners where three edges meet.

- **Create:** click the centre, drag the radius.
- **Hemisphere:** the top half with an open equator, 3 x n² quads.
- **UVs without unwrapping or relaxing.** Every UV is computed by a formula, so changing the radius is instant.
  **UV balance** 0 keeps the grid lines straight; 1 gives even texel density.
- **Convert to Editable Poly** gives clean quads that are ready for TurboSmooth.
- **Nothing breaks it:** odd segment counts jump to the next even value (2..64). A zero, negative or non-numeric
  radius still builds a valid mesh.

| Parameter | What it does |
|---|---|
| Radius | sphere radius; the pivot is in the centre |
| Segments | quads along one cube edge, even, 2..64; a full sphere has 6 x n² quads |
| Hemisphere | top half only (z >= 0) |
| UV balance | 0 = straight grid lines (angles), 1 = even texel density |
| Smooth | one smoothing group on / off |

![QuadSphere UV layout](images/uv_quadsphere.png)

---

## QuadCylinder

<table><tr>
<td width="74%"><img src="images/cylinder_options.png" alt="QuadCylinder: flat chamfer, fillet, cap inset ring, semi-cylinder with fillet"></td>
<td><img src="images/panel_quadcylinder.png" alt="QuadCylinder panel"></td>
</tr></table>

*Left to right: flat chamfer (1 segment), fillet (4 segments), cap inset ring, semi-cylinder with a top fillet.*

A cylinder with **quad-grid caps** instead of triangle fans, with chamfers and fillets built in.

- **Create** like the standard Cylinder: click the centre, drag the radius, click, move the mouse for the height, click.
- **Caps** are a clean quad grid with no pole. An optional **inset ring** sits between the cap edge and the grid.
  Each cap can be switched off to get an open tube.
- **Chamfer / fillet** on the top and bottom edge: 1 segment gives a flat 45 degree chamfer, 2 or more give a rounded fillet.
- **Semi-cylinder** with a quad flat face.
- **UVs without unwrapping.** The wall, the caps and the flat face are separate islands packed into 0..1 with even
  texel density.
- **Smoothing groups** keep hard edges sharp and fillets smooth.
  Material IDs: 1 = top cap, 2 = bottom cap, 3 = wall, 4 = flat face.
- **Nothing breaks it.** If the parameters do not fit together (a chamfer bigger than the radius, an inset bigger
  than the cap, negative sizes, NaN), they are adjusted for this object only, and the panel lists what was adjusted:

<p align="center"><img src="images/panel_quadcylinder_adjusted.png" alt="A 20 cm chamfer on a 10 cm cylinder is reduced to 9.5 cm, and the panel says so"></p>

| Parameter | What it does |
|---|---|
| Radius, Height | size; the pivot is at the bottom centre, height runs along +Z |
| Sides | segments around, a multiple of 8 (8..1024), so the X and Y axes always run along edges |
| Height segs | rows on the straight part of the wall |
| Semi-cylinder | front half (y <= 0) with a quad flat face |
| Top cap / Bottom cap | quad-grid caps; off = open end |
| Cap inset | width of the ring between the cap edge and the grid; 0 = grid right at the edge |
| Chamfer Top / Bottom, Radius, Segments | edge chamfer: 1 segment = flat, 2+ = fillet |

![QuadCylinder UV layout: wall, top cap, bottom cap and flat face islands](images/uv_quadcylinder.png)

*Island colours: wall (steel blue), top cap (light), bottom cap (cyan), flat face (blue).*

---

## QuadCapsule

<table><tr>
<td width="74%"><img src="images/capsule_options.png" alt="QuadCapsule: full capsule, dome on a tube, half capsule with slice face, two domes, sphere"></td>
<td><img src="images/panel_quadcapsule.png" alt="QuadCapsule panel"></td>
</tr></table>

*Left to right: full capsule, no bottom dome, front half with the slice face, no middle, height 0 (sphere).*

A capsule that works like a construction kit: the ends are QuadSphere hemispheres (no triangle poles), the middle
is a straight quad wall, and every part can be switched on or off.

- **Create:** click the centre, drag the radius, click, move the mouse for the height of the middle part, click.
- **Parts, each on / off:** top hemisphere, middle, bottom hemisphere, front half (y <= 0), back half (y >= 0).
  A dome, an open tube with one round end, two separate domes, a half capsule: all from one object.
- **Slice face:** with one half only, the cut is closed with a flat quad grid (can be switched off).
- **Height 0** joins the hemispheres into a closed QuadSphere. The equator matches the wall exactly, so the whole
  capsule is one welded quad mesh.
- **Pivot in 5 places:** top end, top hemisphere centre, centre, bottom hemisphere centre, bottom end.
  The hemisphere centres are fixed points: switching parts off never moves the remaining parts.
- **UVs without unwrapping:** wall, top, bottom and slice islands packed into 0..1 with even texel density.
  Material IDs: 1 = top hemisphere, 2 = bottom hemisphere, 3 = middle wall, 4 = slice face.

| Parameter | What it does |
|---|---|
| Radius, Height | radius of the domes and the wall; height = length of the straight middle (0 = sphere) |
| Sides, Height segs | segments around (multiple of 8), rows on the middle wall |
| Top hemisphere / Middle / Bottom hemisphere | build the top dome, the middle wall, the bottom dome |
| Front half / Back half | y <= 0 / y >= 0 |
| Close slice (one half) | close the cut of a half capsule with a flat quad face |
| UV balance | hemisphere UVs, as in QuadSphere |
| Pivot | 1 top end, 2 top hemisphere centre, 3 centre, 4 bottom hemisphere centre, 5 bottom end |

---

## QuadLens

![QuadLens: biconvex, meniscus, biconcave, glasses lens with a chamfer, ellipse, knife edge](images/lens_options.png)

*Left to right: biconvex, meniscus, biconcave, glasses lens (rounded rectangle) with a rim chamfer, ellipse,
knife-edge lens.*

An optical lens made of quads, built like a construction kit. Each face uses the hemisphere layout of QuadCapsule,
spread over the outline; the edge is a quad wall.

- **Create:** click the centre, drag the size. Thickness and curvature follow the size, so a new lens always looks
  like a lens.
- **Parts, each on / off:** front surface (+Z), back surface (-Z), side wall (often hidden inside a frame).
- **Each surface convex, flat or concave:** biconvex, biconcave, plano, meniscus, all from one object.
- **Four ways to set the curvature:** radius of curvature, depth (sag), focal length, or optical power in diopters
  (thick lens formula with IOR and bend; scene units are converted). The panel shows the resulting radii, depths,
  centre and edge thickness and the focal length.
- **The wall stays where it is.** By default the thickness is set at the edge: the side wall and the pivot do not
  move. A stronger convex side only bulges further out, a concave side dips into the glass, never deeper than the
  other surface. Changing one side never moves the wall or the other side.
  Thickness at the centre is available too, for optical work.

  ![Thickness at the edge: only the front gets stronger, the wall (highlighted) stays](images/lens_wall_fixed.png)

- **Outline:** circle, ellipse or rectangle with width, height and corner radius (glasses, cropped objective lenses).
  The surfaces stay true spheres, so the wall of a rectangular lens changes height along the rim, as on real glasses.
- **Rim chamfer:** flat chamfer or round on the front and / or back rim, with its own material ID.

  ![Rim chamfer (highlighted): round, flat on a biconcave lens, front only, flat on a sharp rectangle](images/lens_chamfer.png)

- **Knife edge:** a round lens with edge thickness 0 closes into one welded rim without a wall.
- **UVs without unwrapping:** front, back and wall islands packed into 0..1 with even texel density.
  Material IDs: 1 = front, 2 = back, 3 = side wall, 4 = rim chamfer.
- **Nothing breaks it:** surfaces that would cross, a radius smaller than the lens, a chamfer bigger than the edge,
  NaN, everything switched off and so on are adjusted, and the panel lists what was adjusted.

<table><tr>
<td align="center"><img src="images/panel_quadlens.png" alt="QuadLens panel: default lens with radii, depths, thickness and focal length in the info box"><br>
<em>Default lens: the info box shows radii, depths, centre and edge thickness, focal length and diopters.</em></td>
<td align="center"><img src="images/panel_quadlens_adjusted.png" alt="Two concave sides deeper than a 1 cm lens: both dips are limited and the panel says so"><br>
<em>Two concave sides (R 20) on a 1 cm glasses lens would cut through the glass: both dips are limited, and the
panel says so.</em></td>
</tr></table>

| Parameter | What it does |
|---|---|
| Outline: Circle / Ellipse / Rectangle | shape seen along the optical axis; Radius, or Width, Height and Corner radius |
| Sides | segments around the rim, a multiple of 8 |
| Thickness at: edge / centre | edge (default): the wall is fixed, pivot in its middle; centre: the axis is fixed |
| Thickness | lens thickness at that place |
| Set by | radius of curvature, depth (sag), focal length, optical power (D) |
| Front / Back surface | on / off, convex / flat / concave, radius or depth |
| Focal length, Power, IOR, Bend | focal modes; bend -1 = flat front, 0 = equal, 1 = flat back, > 1 = meniscus |
| Side wall, Segments | wall on / off and its rows |
| Rim chamfer: Radius, Segments, Front, Back | 0 = sharp rim; 1 segment = flat chamfer, 2+ = round |

---

## From MAXScript

For AI agents there is a ready skill with all parameters, types, units and checks:
[`skills/yt-quad-primitives`](../skills/yt-quad-primitives/SKILL.md).

```maxscript
YT_QuadSphere radius:50 segs:8 hemisphere:true uvBalance:0.5
YT_QuadCylinder radius:10 height:30 sides:32 chamferTop:true chamferRadius:1 chamferSegs:3 semi:true
YT_QuadCapsule radius:10 height:30 sides:32 heightSegs:6 backHalf:false hemisphereBottom:false pivotMode:3
YT_QuadLens radius:20 frontRadius:60 backType:3 backRadius:90 thickness:3
YT_QuadLens outline:3 width:52 height:36 cornerRadius:10 curveMode:4 diopters:-2.5 thickness:1 chamferRadius:0.3
```

Creating an object and changing a parameter are each one undo step (Ctrl+Z). Instances share their parameters.

## Tests

Every script has automated tests that run in headless 3ds Max (`3dsmaxbatch.exe`). They cover the math, the
parameter guards (NaN, infinity, huge and negative values), conversion to Editable Poly (quads only, finite vertices,
UVs inside 0..1), closed meshes and outward normals, instances, undo and the mesh cache. The QuadLens tests also
check the optics (thick lens focal length, diopters), analytic volumes and 243 shape combinations for folds.

```
3dsmaxbatch.exe tests\YT_QuadSphere_tests.ms
3dsmaxbatch.exe tests\YT_QuadCylinder_tests.ms
3dsmaxbatch.exe tests\YT_QuadCapsule_tests.ms
3dsmaxbatch.exe tests\YT_QuadLens_tests.ms
```

Each run writes a `.result.txt` file next to the test with `PASS` / `FAIL` lines and a `RESULT passed=N failed=N` summary.
Last run on 3ds Max 2027 (v1.3.0): QuadSphere 33/33, QuadCylinder 25/25, QuadCapsule 33/33, QuadLens 52/52.

## Author

**Yegor Tsyba**. More free tools: **[artstation.com/yegortsyba](https://www.artstation.com/yegortsyba)**.
Please share this link rather than re-uploading the scripts.

## Support

The primitives are free. If they are useful to you, [donations ♥](../DONATE.md) are gratefully accepted
and help the development of new tools.

## License

Free for personal and commercial use. Provided "as is", without warranty of any kind, so save your scene before use.
The full text is in the header of each script.
