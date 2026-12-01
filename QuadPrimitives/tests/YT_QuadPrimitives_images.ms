/*  Re-shoots the images of QuadPrimitives/images in the house style "Slate".
    Needs the 3dsmax-scripting skill (scripts/showcase). Run in 3ds Max or 3dsmaxbatch:
        fileIn @"<repo>\QuadPrimitives\tests\YT_QuadPrimitives_images.ms"
    If the skill lives elsewhere, set ytSkillShowcase or the YT_SHOWCASE_DIR
    environment variable first.
    Images: hero_all (the five primitives), compare (native 3ds Max primitives in cream vs Quad),
    variants (parts and shapes), uv_checker (the five primitives with a UV checker). */

global ytRepoDir = pathConfig.removePathLeaf (getFilenamePath (getThisScriptFilename()))
global ytSkillShowcase
if ytSkillShowcase == undefined do ytSkillShowcase = systemTools.getEnvVariable "YT_SHOWCASE_DIR"
if ytSkillShowcase == undefined do ytSkillShowcase = (systemTools.getEnvVariable "USERPROFILE") + @"\.claude\skills\3dsmax-scripting\scripts\showcase"
if not matchPattern ytSkillShowcase pattern:"*\\" do ytSkillShowcase += "\\"

fileIn (ytRepoDir + @"\YT_QuadSphere.ms")
fileIn (ytRepoDir + @"\YT_QuadCylinder.ms")
fileIn (ytRepoDir + @"\YT_QuadCapsule.ms")
fileIn (ytRepoDir + @"\YT_QuadBox.ms")
fileIn (ytRepoDir + @"\YT_QuadLens.ms")
fileIn (ytSkillShowcase + "YT_Showcase.ms")

global ytOutDir = ytRepoDir + @"\images\"
delete (for o in objects where matchPattern o.name pattern:"YT_Show*" collect o)

-- Objects are scaled up and the scale is baked into the meshes: small objects z-fight in the wire pass.
-- standard: indices of native 3ds Max primitives (rendered in pastel cream).
fn ytShoot fileName shapes w h mode:#surface standard:#() elevation:24.0 fov:30.0 enlarge:3.0 =
(
    for s in shapes do
    (
        s.name = uniqueName "YT_Show_Obj"
        s.transform = s.transform * (scaleMatrix [enlarge, enlarge, enlarge])
        resetXForm s
        convertToMesh s
    )
    local cam = YT_Showcase.makeCamera shapes w h elevation:elevation fov:fov margin:1.06
    YT_Showcase.renderShowcase shapes cam w h (ytOutDir + fileName) mode:mode standard:standard
    YT_Showcase.deleteNodes (shapes + #(cam))
    fileName
)

-- the five primitives; lenses are thick so the curvature reads
fn ytAllShapes =
(
    local shapes = #(
        YT_QuadSphere radius:24 segs:8 pos:[-132, 0, 24],
        YT_QuadCapsule radius:19 height:62 sides:32 heightSegs:3 pos:[-68, 0, 0],
        YT_QuadCylinder radius:22 height:50 sides:32 heightSegs:3 chamferTop:true chamferBottom:true chamferRadius:5 chamferSegs:2 pos:[-2, 0, 0],
        YT_QuadBox width:42 length:42 height:42 chamferRadius:6 chamferSegs:2,
        YT_QuadLens radius:25 thickness:6 frontRadius:36 backRadius:36
    )
    shapes[4].transform = (rotateZMatrix 30) * (transMatrix [66, 0, 0])
    shapes[5].transform = (rotateXMatrix 90) * (rotateZMatrix 38) * (transMatrix [136, 0, 26])
    shapes
)

global ytDone = #()

append ytDone (ytShoot "hero_all.png" (ytAllShapes()) 1466 460 elevation:20)
append ytDone (ytShoot "uv_checker.png" (ytAllShapes()) 1466 460 elevation:20 mode:#checker)

-- native Capsule and ChamferBox (cream) next to QuadCapsule and QuadBox: same sizes
(
    local shapes = #(
        Capsule radius:20 height:30 sides:24 heightsegs:3 smooth:on pos:[-96, 0, 0],
        YT_QuadCapsule radius:20 height:70 sides:24 heightSegs:3 pos:[-42, 0, 0],
        ChamferBox length:40 width:40 height:40 Fillet:7 Fillet_Segments:3 smooth:on,
        YT_QuadBox width:40 length:40 height:40 chamferRadius:7 chamferSegs:2
    )
    shapes[3].transform = (rotateZMatrix 35) * (transMatrix [28, 0, 0])
    shapes[4].transform = (rotateZMatrix 35) * (transMatrix [92, 0, 0])
    append ytDone (ytShoot "compare.png" shapes 1466 520 standard:#(1, 3) elevation:34)
)

-- parts and shapes: capped hemisphere, semi-cylinder, tube, half capsule, rounded box, concave and meniscus lens
(
    local shapes = #(
        YT_QuadSphere radius:22 segs:8 hemisphere:true capBottom:true chamferRadius:3 chamferSegs:2,
        YT_QuadCylinder radius:20 height:40 sides:32 heightSegs:3 semi:true chamferTop:true chamferRadius:4 chamferSegs:2,
        YT_QuadCylinder radius:20 height:40 sides:32 heightSegs:3 capTop:false capBottom:false,
        YT_QuadCapsule radius:18 height:56 sides:32 heightSegs:3 backHalf:false,
        YT_QuadBox width:46 length:30 height:16 cornerRadius:8 chamferRadius:3 chamferSegs:2,
        YT_QuadLens radius:22 thickness:6 frontType:3 frontRadius:30 backType:3 backRadius:30,
        YT_QuadLens outline:3 width:46 height:32 cornerRadius:9 thickness:5 frontRadius:40 backType:3 backRadius:60
    )
    local xs = #(-162, -108, -54, 0, 56, 112, 166)
    for i = 1 to 5 do shapes[i].transform = shapes[i].transform * (transMatrix [xs[i], 0, 0])
    shapes[4].transform = (rotateZMatrix 125) * (transMatrix [xs[4], 0, 0])
    shapes[5].transform = (rotateZMatrix 25) * (transMatrix [xs[5], 0, 0])
    shapes[6].transform = (rotateXMatrix 90) * (rotateZMatrix 38) * (transMatrix [xs[6], 0, 22])
    shapes[7].transform = (rotateXMatrix 90) * (rotateZMatrix 38) * (transMatrix [xs[7], 0, 16])
    append ytDone (ytShoot "variants.png" shapes 1466 440 elevation:22)
)
ytDone
