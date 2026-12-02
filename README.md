# 3ds Max Scripts by Yegor Tsyba

Free MAXScript tools for **Autodesk 3ds Max**. I make them for my own production work
(20 years of 3D, thousands of published models) and share them here.

Pure MAXScript: no plugins, no DLLs, no .NET. Drag the script into a viewport and it runs.

**Made for people and AI agents.** Every tool is designed to be used both by an artist in the panel and by an
AI agent that drives 3ds Max through MAXScript. The goal is to give agents reliable, predictable building
blocks: clear parameter names, declared types and units, the same name meaning the same thing in every tool,
and no way to break the scene with bad input. Read the [design principles](PRINCIPLES.md).

🎨 **Portfolio:** [artstation.com/yegortsyba](https://www.artstation.com/yegortsyba)

♥ **[Support the project](DONATE.md).** An independent project: the tools are free, and donations are
gratefully accepted and help its development.

---

## Tools

| Tool | What it does | Version | 3ds Max | Agent skill |
|---|---|---|---|---|
| **[Quad Primitives](QuadPrimitives/)** | `QuadSphere`, `QuadCylinder`, `QuadCapsule`, `QuadBox`, `QuadLens`: all quads, ready UVs, chamfers, support loops, material IDs by part | 1.4.1 · [zip](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/QuadPrimitives-v1.4.1/QuadPrimitives_v1.4.1.zip) | 2024+ | [yt-quad-primitives](skills/yt-quad-primitives/SKILL.md) |
| **[Randomize Wire Color 3](RandomizeWireColor/)** | Random wire colors spread evenly: 10 palettes + custom range, one color per object / instance / group / layer / material, one-button object-color viewport, Quick command for a hotkey | 3.0.0 · [mzp](https://github.com/YegorTsyba/3dsMax-Scripts/releases/download/RandomizeWireColor-v3.0.0/YT_RandomizeWireColor_v3.0.0.mzp) | 2018+ | [yt-randomize-wire-color](skills/yt-randomize-wire-color/SKILL.md) |

[![Quad Primitives: QuadSphere, QuadCapsule, QuadCylinder, QuadBox and QuadLens, all quads](QuadPrimitives/images/hero_all.png)](QuadPrimitives/)

[![Randomize Wire Color 3: 10 palettes on an industrial robot model](RandomizeWireColor/images/palettes.png)](RandomizeWireColor/)

---

## How to install any script

1. Download the tool's zip (the **zip** link in the table above or in the tool's README),
   or open the tool's folder and download the `.ms` file with the **Download raw file** button.
2. Drag the `.ms` file into a 3ds Max viewport, or use **Scripting › Run Script**.
3. Each tool's README says where to find it afterwards (a dialog, a toolbar category, or Create › Geometry › *YT_Tools*).

Each action of a tool is one undo step (Ctrl+Z). Still, **save your scene before trying a new script.**

## For AI agents

Each tool has a skill in [`skills/`](skills/): a `SKILL.md` in the open Agent Skills format (Claude Code and
other agents that read `SKILL.md`). It tells the agent when to use the tool, how to load it, every parameter
with type, unit, range and default, and how to check the result.

To install, copy the skill folder (for example `skills/yt-quad-primitives`) into your agent's skills folder,
for Claude Code `~/.claude/skills/`. The agent also needs a way to run MAXScript in 3ds Max, such as an MCP bridge
or `3dsmaxbatch.exe`.

## Found a bug or have an idea?

Open an [issue](../../issues). Please include your 3ds Max version, what you did,
and the text from the MAXScript Listener (F11) if there was an error.

## License

Free for personal and commercial use. Please don't re-upload the scripts; share a link to this page instead.
Provided "as is", without warranty. Full text: [LICENSE.md](LICENSE.md).
