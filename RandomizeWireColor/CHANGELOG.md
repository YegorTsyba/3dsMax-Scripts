# Changelog

## 3.0.0 - 2026-12-02
Rebuilt from the ShivaTools "Randomize Wire Color 2" (2023).
- 10 palettes: Pastel (the look of version 2), Vivid, Muted, Deep, Warm, Ocean, Forest, Earth, Candy,
  Black & White - and Custom with its own hue / saturation / value range.
- Hue ranges can wrap over red (Warm, Candy). Black & White spreads the brightness instead of the hue.
- Window with a live palette preview strip (click it for another sample).
- Randomize gives new colors on every press.
- Show object colors: one button sets the viewport Display Color (shaded and wireframe) to the object color;
  release it and the previous settings come back, also after a restart of 3ds Max.
- One color per Object, Instance, Group (outer group, nested groups included), Layer or Material.
- Object types: Geometry, Shapes, Lights / cameras / helpers; nothing selected - whole scene (option).
- Settings saved to `<plugcfg>\YT_RandomizeWireColor.ini`, including the window position.
- Script and macros are separate: `YT_RandomizeWireColor.ms` + `YT_RandomizeWireColor.mcr` with two
  macroScripts in category "YT Tools": the window and Quick (no window, last settings).
- Callable from MAXScript with keyword arguments (`seed:` makes a result repeatable), returns `#(ok, messageText)`.
- One undo step per run. Drag-and-drop `.mzp` installer.
- Removed: the hard-coded skip of objects named "V_Set*" and the brightness jump for scenes with 30+ objects.
- Fixed: hue math uses the 3ds Max circle (0..255), so the first and last colors no longer meet at red.
