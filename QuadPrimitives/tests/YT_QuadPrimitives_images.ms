/*  Re-shoots every viewport and UV image of QuadPrimitives/images in the house style "Slate".
    Needs the 3dsmax-scripting skill (scripts/showcase). Run in 3ds Max or 3dsmaxbatch:
        fileIn @"<repo>\QuadPrimitives\tests\YT_QuadPrimitives_images.ms"
    If the skill lives elsewhere, set ytSkillShowcase or the YT_SHOWCASE_DIR
    environment variable first. Panel screenshots are not made here. */

global ytRepoDir = pathConfig.removePathLeaf (getFilenamePath (getThisScriptFilename()))
global ytSkillShowcase
if ytSkillShowcase == undefined do ytSkillShowcase = systemTools.getEnvVariable "YT_SHOWCASE_DIR"
if ytSkillShowcase == undefined do ytSkillShowcase = (systemTools.getEnvVariable "USERPROFILE") + @"\.claude\skills\3dsmax-scripting\scripts\showcase"
if not matchPattern ytSkillShowcase pattern:"*\\" do ytSkillShowcase += "\\"

fileIn (ytRepoDir + @"\YT_QuadSphere.ms")
fileIn (ytRepoDir + @"\YT_QuadCylinder.ms")
fileIn (ytRepoDir + @"\YT_QuadCapsule.ms")
fileIn (ytRepoDir + @"\YT_QuadLens.ms")
fileIn (ytSkillShowcase + "YT_Showcase.ms")
fileIn (ytSkillShowcase + "YT_ShowcaseUV.ms")

global ytOutDir = ytRepoDir + @"\images\"
delete (for o in objects where matchPattern o.name pattern:"YT_Show*" collect o)

fn ytCamAt camPos targetPos fov =
    Targetcamera name:"YT_Show_Cam" fov:fov pos:camPos target:(Targetobject name:"YT_Show_CamTarget" pos:targetPos)

-- enlarge: scale the whole shot (objects, positions, camera) and bake the scale into the meshes.
-- Small objects (lenses of 1-2 units) make the wire pass z-fight in Scanline; bigger ones render clean.
fn ytShoot fileName shapes cam w h mode:#surface highlightIds:#() enlarge:1.0 =
(
    for s in shapes do s.name = uniqueName "YT_Show_Obj"
    if enlarge != 1.0 do
    (
        for s in shapes do
        (
            s.transform = s.transform * (scaleMatrix [enlarge, enlarge, enlarge])
            resetXForm s
            convertToMesh s
        )
        cam.pos *= enlarge
        cam.target.pos *= enlarge
    )
    YT_Showcase.renderShowcase shapes cam w h (ytOutDir + fileName) mode:mode highlightIds:highlightIds
    YT_Showcase.deleteNodes (shapes + #(cam))
    fileName
)

fn ytHeroShapes =
#(
    YT_QuadSphere radius:25 segs:8 pos:[-150, 0, 25],
    YT_QuadSphere radius:25 segs:8 hemisphere:true pos:[-75, 0, 0],
    YT_QuadCylinder radius:22 height:50 sides:32 heightSegs:4 chamferTop:true chamferBottom:true chamferRadius:5 chamferSegs:3 pos:[0, 0, 0],
    YT_QuadCylinder radius:22 height:50 sides:32 heightSegs:4 semi:true chamferTop:true chamferRadius:4 chamferSegs:3 pos:[75, 0, 0],
    YT_QuadCylinder radius:22 height:50 sides:32 heightSegs:3 capTop:false capBottom:false pos:[150, 0, 0]
)

global ytDone = #()

-- hero: topology and UV checker
append ytDone (ytShoot "hero_topology.png" (ytHeroShapes()) (ytCamAt [0, -640, 270] [0, 0, 22] 30) 1466 524)
append ytDone (ytShoot "hero_uv_checker.png" (ytHeroShapes()) (ytCamAt [0, -640, 270] [0, 0, 22] 30) 1466 524 mode:#checker)

-- all four primitives (front page of the repo)
(
    local shapes = #(
        YT_QuadSphere radius:25 segs:8 pos:[-160, 0, 25],
        YT_QuadCapsule radius:19 height:34 sides:32 heightSegs:4 pivotMode:5 pos:[-82, 0, 0],
        YT_QuadCylinder radius:22 height:50 sides:32 heightSegs:4 chamferTop:true chamferBottom:true chamferRadius:5 chamferSegs:3 pos:[0, 0, 0],
        YT_QuadLens radius:24 thickness:5 frontRadius:60 backRadius:60 chamferRadius:1.2 chamferSegs:3,
        YT_QuadLens outline:3 width:56 height:36 cornerRadius:10 frontRadius:110 backType:3 backRadius:90 thickness:4 chamferRadius:1.2 chamferSegs:3
    )
    shapes[4].transform = (rotateXMatrix 62) * (rotateZMatrix -25) * (transMatrix [84, 0, 24])
    shapes[5].transform = (rotateXMatrix 62) * (rotateZMatrix -25) * (transMatrix [168, 0, 17])
    append ytDone (ytShoot "hero_all.png" shapes (ytCamAt [4, -800, 290] [4, 0, 24] 30) 1466 524)
)

-- QuadSphere: 2, 4, 8, 16 segments
(
    local shapes = for i = 1 to 4 collect YT_QuadSphere radius:25 segs:(#(2, 4, 8, 16)[i]) pos:[-117 + (i - 1) * 78, 0, 25]
    append ytDone (ytShoot "sphere_segments.png" shapes (YT_Showcase.makeCamera shapes 1446 450 elevation:18) 1446 450)
)

-- QuadCylinder options: flat chamfer, fillet, cap inset ring, semi-cylinder with fillet
(
    local shapes = #(
        YT_QuadCylinder radius:22 height:40 sides:32 heightSegs:3 chamferTop:true chamferRadius:5 chamferSegs:1 pos:[-117, 0, 0],
        YT_QuadCylinder radius:22 height:40 sides:32 heightSegs:3 chamferTop:true chamferBottom:true chamferRadius:6 chamferSegs:4 pos:[-39, 0, 0],
        YT_QuadCylinder radius:22 height:40 sides:32 heightSegs:3 capInset:6 pos:[39, 0, 0],
        YT_QuadCylinder radius:22 height:40 sides:32 heightSegs:3 semi:true chamferTop:true chamferRadius:5 chamferSegs:3 pos:[117, 0, 0]
    )
    append ytDone (ytShoot "cylinder_options.png" shapes (YT_Showcase.makeCamera shapes 1472 571 elevation:28) 1472 571)
)

-- QuadCapsule options (setup from the QuadCapsule images)
(
    local shapes = #(
        YT_QuadCapsule radius:10 height:20 sides:32 heightSegs:4 pivotMode:3 pos:[-76,0,0],
        YT_QuadCapsule radius:10 height:20 sides:32 heightSegs:4 hemisphereBottom:false pivotMode:3 pos:[-38,0,0],
        YT_QuadCapsule radius:10 height:20 sides:32 heightSegs:4 backHalf:false pivotMode:3 pos:[0,0,0],
        YT_QuadCapsule radius:10 height:20 sides:32 middle:false pivotMode:3 pos:[38,0,0],
        YT_QuadCapsule radius:10 height:0 sides:32 pivotMode:3 pos:[76,0,0]
    )
    shapes[3].rotation = eulerAngles 0 0 145
    append ytDone (ytShoot "capsule_options.png" shapes (ytCamAt [0,-205,85] [0,0,0] 52) 1472 571 enlarge:3.0)
)

-- QuadLens options
(
    local shapes = #(
        YT_QuadLens radius:10 thickness:2,
        YT_QuadLens radius:10 frontRadius:13 backType:3 backRadius:22 thickness:1.5,
        YT_QuadLens radius:10 frontType:3 backType:3 frontRadius:25 backRadius:25 thickness:5,
        YT_QuadLens outline:3 width:28 height:18 cornerRadius:6 frontRadius:60 backType:3 backRadius:45 thickness:2.5 chamferRadius:0.8 chamferSegs:3,
        YT_QuadLens outline:2 width:26 height:16 frontRadius:30 backRadius:30 thickness:2,
        YT_QuadLens radius:10 frontRadius:14 backRadius:14 thickness:0
    )
    local xs = #(-90, -55, -20, 18, 56, 90)
    for i = 1 to shapes.count do shapes[i].transform = (rotateXMatrix 40) * (transMatrix [xs[i], 0, 0])
    append ytDone (ytShoot "lens_options.png" shapes (ytCamAt [0,-200,90] [0,0,0] 58) 1472 330 enlarge:4.0)
)

-- QuadLens: the wall stays (ID 3 highlighted)
(
    local shapes = #(
        YT_QuadLens radius:10 thickness:2 frontRadius:40 backType:2 pos:[-76,0,0],
        YT_QuadLens radius:10 thickness:2 frontRadius:20 backType:2 pos:[-38,0,0],
        YT_QuadLens radius:10 thickness:2 frontRadius:13 backType:2 pos:[0,0,0],
        YT_QuadLens radius:10 thickness:2 frontRadius:10 backType:2 pos:[38,0,0],
        YT_QuadLens radius:10 thickness:2 frontType:3 frontRadius:20 backType:2 pos:[76,0,0]
    )
    append ytDone (ytShoot "lens_wall_fixed.png" shapes (ytCamAt [0,-215,30] [0,0,3] 50) 1472 270 highlightIds:#(3) enlarge:4.0)
)

-- QuadLens: rim chamfer (ID 4 highlighted)
(
    local shapes = #(
        YT_QuadLens radius:10 thickness:5 chamferRadius:1.2 chamferSegs:4,
        YT_QuadLens radius:10 thickness:4 frontType:3 backType:3 frontRadius:40 backRadius:40 chamferRadius:0.8 chamferSegs:1,
        YT_QuadLens radius:10 thickness:3 frontRadius:16 backType:3 backRadius:30 chamferRadius:1.0 chamferSegs:3 chamferBack:false,
        YT_QuadLens outline:3 width:24 height:16 cornerRadius:0 frontRadius:40 backType:2 thickness:2.5 chamferRadius:0.8 chamferSegs:1
    )
    local xs = #(-66, -22, 22, 66)
    for i = 1 to shapes.count do shapes[i].transform = (rotateXMatrix 35) * (transMatrix [xs[i], 0, 0])
    append ytDone (ytShoot "lens_chamfer.png" shapes (ytCamAt [0,-145,62] [0,0,0] 58) 1472 400 highlightIds:#(4) enlarge:4.0)
)

(
    local s1 = YT_QuadSphere name:"YT_Show_UV1" radius:25 segs:8
    local s2 = YT_QuadSphere name:"YT_Show_UV2" radius:25 segs:8 hemisphere:true
    YT_ShowcaseUV.renderUVSheet #(#(s1, "Full sphere, 8 segments"), #(s2, "Hemisphere, 8 segments")) (ytOutDir + "uv_quadsphere.png")
    local c1 = YT_QuadCylinder name:"YT_Show_UV3" radius:22 height:50 sides:32 heightSegs:4 chamferTop:true chamferBottom:true chamferRadius:5 chamferSegs:3
    local c2 = YT_QuadCylinder name:"YT_Show_UV4" radius:22 height:50 sides:16 heightSegs:4 semi:true chamferTop:true chamferRadius:4 chamferSegs:3
    YT_ShowcaseUV.renderUVSheet #(#(c1, "Cylinder with fillets"), #(c2, "Semi-cylinder")) (ytOutDir + "uv_quadcylinder.png")
    delete #(s1, s2, c1, c2)
)
ytDone
