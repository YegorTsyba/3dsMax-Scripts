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
| `chamferSegs` | integer | counted like the Chamfer modifier: 0 = one flat segment, n = n + 1 rounded segments |
| `chamferFront`, `chamferBack` | boolean | chamfer / fillet the front (+Z) / back (-Z) rim of a lens-like object |
| `cornerRadius` | worldUnits | rounding of the corners of a rectangular outline; 0 = sharp |
| `cornerSegs` | integer | segments of one rounded corner (even) |
| `cube` | boolean | width, length, height (and their segments) stay equal |
| `supportLoops` | boolean | add support edge loops for subdivision next to every hard edge (section 12) |
| `loopInset` | worldUnits | distance of a support loop from its hard edge |
| `matIds` | boolean | assign material IDs by part; off = every face gets ID 1 (section 14) |
| `matIdTop`, `matIdBottom`, `matIdWall`, `matIdSlice`, `matIdChamfer`, `matIdCorner` | integer 1..65535 | material ID of that part (section 14) |
| `thickness` | worldUnits | wall or body thickness, measured where the tool says |
| `pivotMode` | integer | where the pivot sits: 1 bottom, 2 centre, 3 top, 4+ per tool (section 13; the node property `pivot` is taken by 3ds Max) |
| `hemisphere` | boolean | keep only the upper half (z >= 0) |
| `semi` | boolean | keep only the front half (y <= 0) and close it with a flat face |
| `smooth` | boolean | apply smoothing groups |
| `uvBalance` | float 0..1 | 0 = straight UV grid lines, 1 = even texel density |
| `seed` | integer | random seed; same seed = same result |

## 6. Geometry conventions

- **Z is up.** Objects are built in local space and placed by their pivot.
- **The pivot is chosen with `pivotMode`** (section 13). Default: centre for symmetric objects (sphere),
  bottom centre for objects that stand on the ground (cylinder, box, capsule).
- **UVs** are generated on map channel 1, inside 0..1, with no overlaps unless stated.
- **Material IDs** follow one shared pattern in every tool (section 14).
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

## 11. Panel layout

The Modify panel must stay short. Parameters are grouped into **rollouts**, in this order, and every tool uses
the same rollout names for the same things:

| Rollout | Open by default | Holds |
|---|---|---|
| `<Tool> v<version>` | yes | size, segments, shape switches; author links at the bottom |
| `Parts` / `Caps` | yes | which parts exist (caps, halves, surfaces) |
| `Chamfer` | yes | `chamferRadius`, `chamferSegs`, on / off per edge |
| `Support loops` | no | `supportLoops`, `loopInset` |
| `Pivot` | no | `pivotMode` |
| `Surface` | no | UV and smoothing options |
| `Material IDs` | no | section 14 |
| `Notes` | no, always last | the auto-adjusted list (below) |

A tool leaves out the rollouts it has nothing for. Rare or advanced options go into a closed rollout,
never at the end of a long open one.

Each rollout has its own parameter block. **Moving a parameter to another block resets its value in scenes saved
with the old version** (3ds Max matches saved values by block). So a parameter changes block only together with a
plugin `version:` bump and a line in the CHANGELOG.

**Controls that do nothing in the current state are disabled (greyed out), not hidden.** Examples: the chamfer
controls of a full QuadSphere; `chamferSegs` while `chamferRadius` is 0; `loopInset` while `supportLoops` is off;
the material ID spinners while `matIds` is off; the ID spinner of a part that is not built. The state updates
as soon as a parameter changes.

**The Notes rollout** is closed by default and always the last one. It shows `Auto-adjusted: <count>` and the
list of values that were adjusted (section 2), wrapped to the panel width. The same list is available to scripts
as `<Tool>Core.lastNotes` (for example `YT_QuadBoxCore.lastNotes`).

## 12. Support loops

Tools with hard edges offer support loops, the way the Chamfer modifier does for subdivision:

- `supportLoops` (boolean, default off) and `loopInset` (worldUnits): one extra edge loop on **each side of every
  hard edge**, `loopInset` away from it: the rim of a cap, both borders of a chamfer, the border of a flat slice
  face, both sides of the place where a rounded corner meets a straight wall.
- Loops are real geometry rings, so the mesh stays all quads and TurboSmooth / OpenSubdiv keeps the shape.
- An inset that does not fit is reduced (or the loop is left out where there is no room) and listed in Notes.
- A tool without hard edges (a full QuadSphere) has no support loops; the controls are disabled. A part of a tool
  that adds hard edges (the flat cap of a hemisphere, the slice face of a half capsule) gets them.

## 13. Pivot

Every tool whose object has a height has `pivotMode` in the closed `Pivot` rollout. The pivot always lies on the
object's local Z axis; the values mean the same in every tool:

| `pivotMode` | Pivot |
|---|---|
| 1 | bottom: the lowest point of the object |
| 2 | centre: halfway between the lowest and the highest point |
| 3 | top: the highest point |
| 4, 5, ... | tool-specific places, documented by the tool (QuadSphere: sphere centre; QuadCapsule: dome centres; QuadLens: lens centre) |

The default is documented per tool (section 6).

## 14. Material IDs

Every tool assigns material IDs by part, with **one shared default pattern**, so the same part has the same ID
whatever primitive it comes from. Scripts, modifiers (Edit Poly > Select by ID, Material by Element) and agents
can rely on it:

| ID | Part | Parameter | Examples |
|---|---|---|---|
| 1 | top | `matIdTop` | top cap, top hemisphere, front surface of a lens |
| 2 | bottom | `matIdBottom` | bottom cap, bottom hemisphere, flat cap of a hemisphere, back surface of a lens |
| 3 | wall | `matIdWall` | side wall of a cylinder / box / capsule / lens, the sides of a box |
| 4 | slice | `matIdSlice` | flat cut face of a semi-cylinder or a half capsule |
| 5 | chamfer | `matIdChamfer` | chamfer / fillet strips along the edges |
| 6 | chamfer corner | `matIdCorner` | corner patches where three chamfers meet (box) |

- `matIds` (boolean, default on): off = every face gets ID 1.
- Each tool has a closed `Material IDs` rollout: the `matIds` switch, one spinner per part the tool can build
  (parts that are not built right now are disabled) and a **Reset** button that restores the default pattern.
- A tool with a part that is not in the table adds a new row here first, with the next free ID.
