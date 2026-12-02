# Randomize Wire Color 3 for 3ds Max

One click gives objects random wire colors that are spread evenly, so neighbouring parts never get almost the
same color. 10 palettes and your own range, one color per object, instance, group, layer or material.
Pure MAXScript: no plugins, no DLLs.

![Randomize Wire Color 3 on an industrial robot model](images/hero.png)

| | |
|---|---|
| **Version** | 3.0.0 (2026-12-02) |
| **Download** | **[YT_RandomizeWireColor_v3.0.0.mzp](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/RandomizeWireColor-v3.0.0/YT_RandomizeWireColor_v3.0.0.mzp)** (installer) |
| **3ds Max** | 2018 and newer (tested in 2027) |
| **Where** | Customize User Interface, category **YT Tools** |
| **License** | free for personal and commercial use |

## Why

Picking wire colors by hand is slow, and the native random colors often give two neighbours almost the same tone.
Here the hue (or the brightness for Black & White) is cut into equal steps with one random offset and shuffled:
the result is random, and the colors stay far apart.

![Before: every part the same. After: 196 parts, Pastel palette](images/before_after.png)

## Palettes

**Pastel** (the look of version 2), **Vivid**, **Muted**, **Deep**, **Warm**, **Ocean**, **Forest**, **Earth**,
**Candy**, **Black & White** - and **Custom**: your own hue / saturation / value
range. Edit any range and the palette becomes Custom. The strip in the window shows a sample; click it for another one.

![10 palettes on the same model with the same seed](images/palettes.png)

## The window

<img src="images/panel.png" width="250" align="right" alt="Randomize Wire Color window">

- **Palette** with a preview strip and the Custom ranges (Hue does nothing for Black & White and is greyed out).
- **Objects:** Geometry, Shapes, Lights / cameras / helpers. Nothing selected - the whole scene (option).
- **One color per** Object, Instance, Group, Layer or Material.
- **Randomize** - new colors on every press, one undo step.
- **Show object colors** - sets the viewport Display Color, shaded and wireframe, to the object color, so you
  see the wire colors even on objects with materials. Release it and your previous settings come back.
- Settings are saved to `<3ds Max plugcfg>\YT_RandomizeWireColor.ini`.

<br clear="right">

## Install

1. [Download the .mzp](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/RandomizeWireColor-v3.0.0/YT_RandomizeWireColor_v3.0.0.mzp)
   and drag it into a 3ds Max viewport. It installs into `<user scripts>\YegorTsyba\YT_RandomizeWireColor\`.
2. Customize > Customize User Interface (3ds Max 2025+: Customize > Menu Editor / Hotkey Editor),
   category **YT Tools**:
   - **Randomize Wire Color** opens the window;
   - **Randomize Wire Color (Quick)** colors the selection right away with the last settings, no window.
     Made for a hotkey.

**One-off run without installing:** drag `YT_RandomizeWireColor.ms` into a viewport.

The viewport shows the wire color on objects without a material, or everywhere with **Show object colors** pressed.

## From MAXScript

```maxscript
global YT_TestMode = true          -- load without opening the window
fileIn @"<path>\YT_RandomizeWireColor.ms"
YT_RandomizeWireColor.randomizeColors()                                        -- selection, saved settings
YT_RandomizeWireColor.randomizeColors nodes:(geometry as array) palette:"Pastel" colorBy:#instance seed:42
YT_RandomizeWireColor.showObjectColors true                                    -- false restores the settings
```

The result is `#(ok, messageText)`. `seed:` makes a result repeatable; `YT_RandomizeWireColor.lastSeed` is the seed
of the last run.
Every run is one undo step. Full reference for agents: [agent skill](../skills/yt-randomize-wire-color/SKILL.md).

## Tests

Headless tests (`tests\run_max_tests.ps1 tests\YT_RandomizeWireColor_tests.ms`): color math against 3ds Max
`color.h/.s/.v`, every palette stays in its range, even spread, object filters, grouping by instance / group /
layer / material, seed repeatability, bad input, undo, Show object colors, .ini round trip. `YT_RandomizeWireColor_macro_tests.ms`
installs like the .mzp and runs both macros.

## Author

**Yegor Tsyba**. More free tools: **[artstation.com/yegortsyba](https://www.artstation.com/yegortsyba)**.
Please share this link rather than re-uploading the script. [Donations ♥](../DONATE.md) are gratefully accepted.

Free for personal and commercial use, provided "as is"; save your scene before use. Full text in the script header.
