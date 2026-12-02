---
name: yt-randomize-wire-color
description: Give objects in Autodesk 3ds Max random but evenly spread wire colors (10 palettes such as Pastel, Vivid, Ocean, Black & White, or a custom hue / saturation / value range; one color per object, instance, group, layer or material; repeatable with a seed; one call shows object colors in the viewport) using the free YT_RandomizeWireColor MAXScript tool. Use when an agent drives 3ds Max (MCP bridge, MAXScript, 3dsmaxbatch) and needs to color parts so they are easy to tell apart in the viewport or in a preview render, instead of setting random wirecolor values that often come out almost the same.
---

# Randomize Wire Color (YT_RandomizeWireColor)

A MAXScript tool for 3ds Max 2018+, version 3.0.0. Colors are random, yet spread evenly over the palette, so
neighbours never get almost the same tone. Every run is one undo step and has a seed.
Source: https://github.com/YegorTsyba/3dsMax-Scripts/tree/main/RandomizeWireColor

## 1. Load (once per session)

```maxscript
global YT_TestMode = true                      -- load without opening the window
fileIn @"<repo>\RandomizeWireColor\YT_RandomizeWireColor.ms"
```

Installed with the .mzp, the file is `(getDir #userScripts) + "\YegorTsyba\YT_RandomizeWireColor\YT_RandomizeWireColor.ms"`.
Check: `YT_RandomizeWireColor != undefined`. Loading reads the saved settings from
`(getDir #plugcfg) + "\YT_RandomizeWireColor.ini"`.

## 2. Use

```maxscript
YT_RandomizeWireColor.randomizeColors()                                   -- selection (or the scene), saved settings
YT_RandomizeWireColor.randomizeColors nodes:(geometry as array) palette:"Pastel" seed:42
YT_RandomizeWireColor.randomizeColors nodes:(selection as array) palette:"Black & White" colorBy:#layer
```

Returns `#(ok, messageText)`, for example `#(true, "Colored 196 object(s), 91 color(s): Pastel, seed 58.")`.
`ok` is false only when there is nothing to color. No message boxes; works in 3dsmaxbatch.

## 3. Parameters

Keyword arguments of `randomizeColors` (all optional):

| Name | Type | Range | Default | Meaning |
|---|---|---|---|---|
| `nodes` | array of nodes | any | `collectNodes()` | objects to color; deleted nodes are skipped |
| `palette` | string | palette name, case-insensitive | saved | `"Pastel"`, `"Vivid"`, `"Muted"`, `"Deep"`, `"Warm"`, `"Ocean"`, `"Forest"`, `"Earth"`, `"Candy"`, `"Black & White"`, `"Custom"`; `"Classic"` (version 2 name) = `"Pastel"`; unknown name = keep the current one |
| `colorBy` | name | `#object` `#instance` `#group` `#layer` `#material` | saved (`#object`) | one color per object / per base object (instances share) / per outer group / per layer / per material |
| `seed` | integer | 1 .. 999999 | new random seed | same seed + palette + nodes = same colors; anything else makes a new seed |

Properties of `YT_RandomizeWireColor` (used when `nodes` is not given, saved to the .ini by the window):

| Name | Type | Default | Meaning |
|---|---|---|---|
| `includeGeometry` | boolean | true | geometry (never target objects or group heads) |
| `includeShapes` | boolean | false | splines |
| `includeOther` | boolean | false | lights, cameras, helpers |
| `useAllIfEmpty` | boolean | true | nothing selected = all visible objects |
| `paletteIndex` | integer | 1 | 1-based index in `palettes` |
| `lastSeed` | integer | 0 | seed of the last run (read only) |

Custom range: `YT_RandomizeWireColor.palettes[YT_RandomizeWireColor.getCustomIndex()]` has `hueMin`, `hueMax`,
`satMin`, `satMax`, `valMin`, `valMax` (integers 0..255, like `color.h/.s/.v`; the hue circle is 0..255 and
`hueMin > hueMax` wraps over red) and `spread` (`#hue` or `#value`: which channel is cut into equal steps).

Viewport display color (the window's **Show object colors** button):

```maxscript
YT_RandomizeWireColor.showObjectColors true    -- shaded + wireframe Display Color = object color
YT_RandomizeWireColor.showObjectColors false   -- the previous settings come back
YT_RandomizeWireColor.isObjectColorShown()     -- true when both are #object
```

The previous settings are kept in the .ini, so `false` restores them also after a restart.

## 4. Verify after running

- `outcome[1] == true`, and `YT_RandomizeWireColor.lastSeed` is the seed to reproduce it.
- Read `obj.wirecolor`; with `colorBy:#instance` all instances have the same color.
- Number of colors = number of groups reported in the message (only when it differs from the object count).
- `max undo` once restores all colors of the run.

## 5. Gotchas

- The viewport shows wire colors only on objects without a material, unless `showObjectColors true`; renders use
  materials, so remove them temporarily for a wire-color render.
- `palette:` and `colorBy:` change the tool's current settings for the next calls too (not the .ini file).
- With many objects in a narrow palette (Ocean, Earth) neighbours in the palette are close by nature; use a wide
  palette or `colorBy:#instance` / `#group` to reduce the number of colors.
