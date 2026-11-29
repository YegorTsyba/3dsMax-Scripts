# Design principles

These tools are written for **two kinds of users at once: people and AI agents.**

A person clicks in the panel. An agent writes MAXScript through an MCP bridge or `3dsmaxbatch.exe`.
Both should get the same result, without guessing. The bigger idea is to give an agent a set of
**reliable, predictable building blocks for 3ds Max**: tools it can call, check and combine,
instead of improvising fragile geometry code from scratch.

Every tool in this repository follows the rules below.

---

## 1. Predictable

- The same parameters always give the same result. No randomness without a `seed` parameter, no hidden state,
  no dependence on the current selection unless the tool is about the selection.
- Defaults are documented and sensible: creating a tool with no parameters gives a valid, useful object.
- Every action is **one undo step**.

## 2. Impossible to break

- Wrong input (zero, negative, NaN, huge numbers, wrong object types, empty selection) never crashes the tool
  and never produces broken geometry.
- Values that do not fit together are **adjusted and reported**, not rejected silently. Example: a chamfer
  larger than the radius is reduced, and the panel says so.
- The adjusted value is written back to the parameter, so **reading a parameter always returns what was actually built.**

## 3. Self-explaining parameter names

- Full words in camelCase: `chamferRadius`, not `chamferR`, `cr` or `rad2`.
- **If 3ds Max has a native name for the same thing, use it**: `radius`, `height`, `sides`, `segs`,
  `heightSegs`, `smooth`, `hemisphere`. Agents and artists already know these from the standard primitives.
- Counts end in `Segs`: `segs`, `heightSegs`, `chamferSegs`.
- Booleans are named as a state that is on or off: `capTop`, `hemisphere`, `smooth`. Never `noCap` or `disableSmooth`.
- A pair of options for two ends uses `...Top` / `...Bottom` (or `...Start` / `...End`): `capTop`, `capBottom`.

## 4. Declared types and units

Every parameter has a declared type, unit, range and default, listed in a table in the tool's README and skill.

| Kind | MAXScript type | Unit | Example |
|---|---|---|---|
| length / size | `#worldUnits` (float) | current **system units** | `radius`, `height`, `chamferRadius` |
| count | `#integer` | pieces, >= 1 | `segs`, `sides`, `heightSegs` |
| switch | `#boolean` | true / false | `capTop`, `hemisphere` |
| ratio / weight | `#float` | 0.0 .. 1.0 | `uvBalance` |
| angle | `#float` | **degrees** | `sliceFrom`, `twist` |
| choice | `#integer` (1-based) or `#name` | listed values | `mode` |

Lengths never hide a unit conversion: `radius:10` means 10 system units, the same as the native Sphere.

## 5. One name, one meaning, in every tool

The same parameter name means exactly the same thing in every tool of this repository.
This is the shared glossary. New tools reuse these names before inventing new ones.

| Name | Type | Meaning |
|---|---|---|
| `radius` | worldUnits | main radius, measured from the pivot axis |
| `height` | worldUnits | size along local +Z; negative builds downwards |
| `width`, `length`, `depth` | worldUnits | sizes along local X, Y, Z for box-like objects |
| `sides` | integer | segments around the circumference |
| `segs` | integer | the main subdivision count of the object |
| `heightSegs` | integer | rows along the height (straight part only) |
| `capTop`, `capBottom` | boolean | close the top / bottom end; off = open |
| `capInset` | worldUnits | width of the ring between a cap edge and its inner grid |
| `chamferTop`, `chamferBottom` | boolean | chamfer / fillet the top / bottom edge |
| `chamferRadius` | worldUnits | size of the chamfer / fillet |
| `chamferSegs` | integer | 1 = flat chamfer, 2+ = rounded fillet |
| `chamferFront`, `chamferBack` | boolean | chamfer / fillet the front (+Z) / back (-Z) rim of a lens-like object |
| `cornerRadius` | worldUnits | rounding of the corners of a rectangular outline; 0 = sharp |
| `thickness` | worldUnits | wall or body thickness, measured where the tool says |
| `pivotMode` | integer | where the pivot sits (the node property `pivot` is taken by 3ds Max) |
| `hemisphere` | boolean | keep only the upper half (z >= 0) |
| `semi` | boolean | keep only the front half (y <= 0) and close it with a flat face |
| `smooth` | boolean | apply smoothing groups |
| `uvBalance` | float 0..1 | 0 = straight UV grid lines, 1 = even texel density |
| `seed` | integer | random seed; same seed = same result |

## 6. Geometry conventions

- **Z is up.** Objects are built in local space and placed by their pivot.
- **The pivot is documented for each tool:** centre for symmetric objects (sphere), bottom centre for objects
  that stand on the ground (cylinder, box).
- **UVs** are generated on map channel 1, inside 0..1, with no overlaps unless stated.
- **Material IDs** are fixed and documented (for example: 1 = top cap, 2 = bottom cap, 3 = wall).
- Meshes are clean: no degenerate faces, no NaN vertices, quads wherever the tool promises quads.

## 7. Scriptable first, headless-safe

- Everything you can do in the panel you can do from MAXScript with keyword arguments:
  `YT_QuadCylinder radius:10 height:30 sides:32`.
- No modal dialogs or message boxes in the working code path. Results and problems are returned as data
  (for example `#(ok, messageText)`) so an agent can read them.
- Tools run in `3dsmaxbatch.exe` (no UI) as well as in the interactive 3ds Max.

## 8. Verifiable

- Each tool documents numbers that an agent can check after building: face counts
  (QuadSphere: `6 x segs²` quads), bounding box, pivot position, material IDs.
- Each tool has automated tests that run headless.

## 9. Documented for agents

- Each tool ships an **agent skill** in [`skills/`](skills/): a `SKILL.md` file in the open Agent Skills format
  that tells an agent when to use the tool, how to load it, every parameter with type, unit and range,
  and how to verify the result.
- The README is for people, the skill is for agents. Both describe the same parameters.

## 10. Small and plain

- Pure MAXScript: no plugins, DLLs or .NET, so the tools work in any recent 3ds Max and an agent can read the source.
- One tool does one job well.
