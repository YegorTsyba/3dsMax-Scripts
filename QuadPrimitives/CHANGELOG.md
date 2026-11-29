# Changelog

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
