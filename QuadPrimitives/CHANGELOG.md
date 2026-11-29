# Changelog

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
