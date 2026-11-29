# Quad Primitives for 3ds Max

**QuadSphere** and **QuadCylinder**: two parametric primitives that are made of quads only and come with ready UVs.
They are plain MAXScript scripted objects, so there are no plugins to install and no DLLs. You create and edit
them like the standard Sphere and Cylinder.

![QuadSphere, hemisphere, QuadCylinder with fillets, semi-cylinder and open tube](images/hero_topology.png)

![The same objects with a UV checker: no unwrapping needed](images/hero_uv_checker.png)

| | |
|---|---|
| **Version** | 1.1.0 (2026-11-29) |
| **3ds Max** | 2024 and newer |
| **Language** | pure MAXScript, no .NET / C# / Python |
| **Where** | Create > Geometry > **YT_Tools** |
| **License** | free for personal and commercial use |

## Files

| File | What it is |
|---|---|
| [`YT_QuadSphere.ms`](YT_QuadSphere.ms) | QuadSphere primitive (sphere / hemisphere) |
| [`YT_QuadCylinder.ms`](YT_QuadCylinder.ms) | QuadCylinder primitive (cylinder / semi-cylinder / tube, chamfers, fillets) |
| [`tests/`](tests/) | headless tests for both scripts (3dsmaxbatch) |
| [`CHANGELOG.md`](CHANGELOG.md) | version history |

## Install

1. Drag `YT_QuadSphere.ms` and `YT_QuadCylinder.ms` into a 3ds Max viewport, or run them with **Scripting > Run Script**.
2. Open **Create > Geometry**, choose **YT_Tools** in the drop-down list and click **QuadSphere** or **QuadCylinder**.

To load them on every start, copy both files to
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

*Island colours: wall (dark), top cap (orange), bottom cap (blue), flat face (green).*

---

## From MAXScript

For AI agents there is a ready skill with all parameters, types, units and checks:
[`skills/yt-quad-primitives`](../skills/yt-quad-primitives/SKILL.md).

```maxscript
YT_QuadSphere radius:50 segs:8 hemisphere:true uvBalance:0.5
YT_QuadCylinder radius:10 height:30 sides:32 chamferTop:true chamferRadius:1 chamferSegs:3 semi:true
```

Creating an object and changing a parameter are each one undo step (Ctrl+Z). Instances share their parameters.

## Tests

Both scripts have automated tests that run in headless 3ds Max (`3dsmaxbatch.exe`). They cover the math, the
parameter guards (NaN, infinity, huge and negative values), conversion to Editable Poly (quads only, finite vertices,
UVs inside 0..1), instances, undo and the mesh cache.

```
3dsmaxbatch.exe tests\YT_QuadSphere_tests.ms
3dsmaxbatch.exe tests\YT_QuadCylinder_tests.ms
```

Each run writes a `.result.txt` file next to the test with `PASS` / `FAIL` lines and a `RESULT passed=N failed=N` summary.
Last run on 3ds Max 2027 (v1.1.0): QuadSphere 33/33, QuadCylinder 25/25.

## Author

**Yegor Tsyba**. More free tools: **[artstation.com/yegortsyba](https://www.artstation.com/yegortsyba)**.
Please share this link rather than re-uploading the scripts.

## Support

If these primitives save you time, you can [buy me a coffee in crypto ♥](../DONATE.md).

## License

Free for personal and commercial use. Provided "as is", without warranty of any kind, so save your scene before use.
The full text is in the header of each script.
