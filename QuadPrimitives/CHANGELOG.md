# Changelog

## 1.4.1 - 2026-12-02

- **QuadSphere 1.2.1, QuadLens 1.4.1:** the Pivot options are listed in one column, so "Sphere centre" and
  "Lens centre" are no longer cut off in the panel.

## 1.4.0 - 2026-12-01

All primitives follow the new shared rules in [PRINCIPLES.md](../PRINCIPLES.md) (sections 11-14).

- **New: QuadBox** (v1.1.0). Box or cube, chamfered edges, or a rounded rectangle extruded with a rim chamfer;
  caps on / off, support loops, pivot, material IDs by part. A new box has sharp edges (`chamferRadius` 0).
- **Panel:** parameters are grouped into rollouts (size, Parts / Caps, Chamfer, then closed Support loops, Pivot,
  Surface, Material IDs, Notes). Controls that do nothing in the current state are disabled. The auto-adjusted
  list moved into the closed Notes rollout at the bottom.
- **Material IDs, one pattern for every tool:** 1 top, 2 bottom, 3 wall, 4 slice, 5 chamfer, 6 chamfer corner.
  `matIds` off = every face ID 1; a spinner per part and a Reset button.
- **Chamfer segments are counted like the Chamfer modifier:** `chamferSegs` 0 = one flat segment, n = n + 1
  rounded segments (QuadCylinder, QuadLens; before: 1 = flat).
- **Pivot:** `pivotMode` 1 bottom, 2 centre, 3 top in every tool, 4+ tool-specific.
- **QuadSphere 1.2.0:** a hemisphere can be closed with a flat all-quad cap (`capBottom`), with a rim chamfer /
  fillet and support loops; pivot bottom / centre / top / sphere centre (default); IDs 1 top half or dome,
  2 bottom half or cap, 5 chamfer.
- **QuadCylinder 1.2.0:** support loops at the cap rims and chamfer borders, and along the flat face of a
  semi-cylinder (also without caps); pivot bottom / centre / top, chamfer faces get ID 5.
  - Fixed: the cap topology jumped while changing `chamferRadius` (a small `capInset` was dropped or kept
    depending on the cap radius). An inset below 1% of `radius` is dropped, whatever the chamfer.
- **QuadCapsule 1.3.0:** pivot renumbered to the shared order: 1 bottom, 2 centre, 3 top, 4 top dome centre,
  5 bottom dome centre (before: 1 top end ... 5 bottom end).
  - `height` is now the **overall** height, domes included (`heightType` 1, default 4.0): height 100 gives an
    object 100 tall. `heightType` 2 keeps the old meaning (straight middle between the dome centres).
  - Support loops (`supportLoops`, `loopInset`) along the border of the closed slice of a half capsule, on the
    round side and on the slice face. A full capsule has no hard edges, so the controls are disabled there.
  - Fixed: creating a capsule with the mouse failed with "if-test requires BooleanClass".
- **QuadLens 1.4.0:** rim chamfer ID 4 -> 5, support loops at the hard rims (surface and wall), pivot bottom /
  centre / top / lens centre (default); curvature and optics in their own rollout.
  - A new lens is plano-convex: `backType` 2 (flat) and `bend` 1 by default (before: biconvex, bend 0).
    Lenses in saved scenes keep their values.

**Saved scenes:** parameters moved into new rollouts start from their defaults when a scene saved with an older
version is opened (for example `uvBalance` and `smooth` of QuadSphere, the chamfer and cap settings of
QuadCylinder, the parts, pivot and surface settings of QuadCapsule, the curvature and chamfer of QuadLens).
Size and segment parameters keep their values. Hemispheres saved with QuadSphere 1.1.0 stay open. Capsules saved
with an older version open with `heightType` 2, so they keep their shape.

## 1.3.0 - 2026-11-29

- **New: QuadLens.** An all-quad optical lens built like a construction kit:
  - front, back and side wall each on / off; each surface convex, flat or concave;
  - curvature set by radius, depth (sag), focal length or diopters (thick lens, IOR, bend);
  - circle, ellipse or rounded rectangle outline;
  - thickness at the edge (default: the wall and the pivot stay fixed, the surfaces bulge out of it) or at the centre;
  - optional rim chamfer or round (`chamferRadius`, `chamferSegs`, `chamferFront`, `chamferBack`);
  - knife edge, UV islands, material IDs 1..4.

## 1.2.0 - 2026-11-29

- **New: QuadCapsule.** QuadSphere hemispheres plus a straight quad wall; top, middle, bottom, front half and back
  half each on / off, flat slice face for a half capsule, height 0 = sphere, pivot in 5 places (`pivotMode`).

## 1.1.0 - 2026-11-29

Parameter names now follow the shared glossary in [PRINCIPLES.md](../PRINCIPLES.md), so they read the same way
for people, scripts and AI agents.

- **Renamed** `QuadSphere.segments` -> `segs` (the same name as the native Sphere).
- **Renamed** `QuadCylinder.chamferR` -> `chamferRadius`.
- New panel footer: by YT, ArtStation, Donate. The category is `YT_Tools`.
- Scenes saved with 1.0.0 objects: those two parameters come back at their defaults; set them again.

## 1.0.0 - 2026-11-24

First release of both primitives.

- **QuadSphere:** a spherified cube made of quads only, plus a hemisphere mode. UVs are computed by formula, with a UV balance slider. Segments run 2..64.
- **QuadCylinder:** quad-grid caps, a cap inset ring, flat chamfers and rounded fillets, a semi-cylinder and an open tube. UV islands are packed automatically, and smoothing groups and material IDs are set.
- Both appear under Create > Geometry > YT_Tools. Parameters are guarded against NaN, infinity and huge or negative values. The Modify panel lists any auto-adjusted parameters, and notes wrap to the panel width.
