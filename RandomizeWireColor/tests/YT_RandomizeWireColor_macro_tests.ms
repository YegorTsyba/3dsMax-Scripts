/*  ==========================================================================
    Randomize Wire Color - macroScript install test  v3.0.0  (2026-12-02)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Does what the .mzp installer does (copies the tool into
        <user scripts>\YegorTsyba\YT_RandomizeWireColor and evaluates the
        .mcr), then runs the Quick macro on a new scene and checks the
        colors changed without opening the window.
        Run in 3ds Max or with 3dsmaxbatch.exe. Resets the scene.

    License and disclaimer:
        Copyright (c) 2026 Yegor Tsyba. All rights reserved.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND. IN NO
        EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DAMAGES ARISING FROM ITS USE.
    ========================================================================== */

global YT_RandomizeWireColor = undefined
global YT_RandomizeWireColor_Rollout
global YT_TestMode = undefined
global YT_TestLines = #()
global YT_TestFailures = 0

fn yt_check testName condition =
(
    local passed = (condition == true)
    if not passed do YT_TestFailures += 1
    append YT_TestLines ((if passed then "PASS  " else "FAIL  ") + testName)
)

(
    resetMaxFile #noPrompt
    local sourceDir = pathConfig.normalizePath ((getFilenamePath (getThisScriptFilename())) + "..\\")
    local installDir = (getDir #userScripts) + "\\YegorTsyba\\YT_RandomizeWireColor\\"
    makeDir installDir all:true
    for fileName in #("YT_RandomizeWireColor.ms", "YT_RandomizeWireColor.mcr") do
    (
        deleteFile (installDir + fileName)
        copyFile (sourceDir + fileName) (installDir + fileName)
    )
    yt_check "files copied to the install folder" (doesFileExist (installDir + "YT_RandomizeWireColor.ms"))

    local isDefined = try (fileIn (installDir + "YT_RandomizeWireColor.mcr"); true) catch (false)
    yt_check "macroScript definitions evaluate" isDefined

    local boxes = for i = 1 to 5 collect box pos:[i * 30, 0, 0] wirecolor:black
    select boxes
    local hasRun = try (macros.run "YT Tools" "YT_RandomizeWireColorQuick"; true) catch (false)
    yt_check "Quick macro runs" hasRun
    yt_check "Quick macro loaded the tool" (YT_RandomizeWireColor != undefined and YT_RandomizeWireColor.toolName == "Randomize Wire Color")
    yt_check "Quick macro kept the window closed" (YT_RandomizeWireColor_Rollout == undefined or not YT_RandomizeWireColor_Rollout.open)
    local coloredCount = 0
    for obj in boxes where obj.wirecolor != black do coloredCount += 1
    yt_check "Quick macro colored the selection" (coloredCount == 5)

    YT_TestMode = true
    hasRun = try (macros.run "YT Tools" "YT_RandomizeWireColor"; true) catch (false)
    yt_check "window macro runs" hasRun
    YT_TestMode = undefined
    resetMaxFile #noPrompt
)

(
    local resultPath = systemTools.getEnvVariable "YT_TEST_RESULT"
    if resultPath == undefined or resultPath == "" do resultPath = (getFilenamePath (getThisScriptFilename())) + "YT_RandomizeWireColor_macro_tests.result.txt"
    local resultFile = createFile resultPath
    for lineText in YT_TestLines do format "%\n" lineText to:resultFile
    format "RESULT passed=% failed=%\n" (YT_TestLines.count - YT_TestFailures) YT_TestFailures to:resultFile
    close resultFile
    for lineText in YT_TestLines do format "%\n" lineText
    format "RESULT passed=% failed=%\n" (YT_TestLines.count - YT_TestFailures) YT_TestFailures
)
