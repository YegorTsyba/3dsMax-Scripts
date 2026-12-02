/*  ==========================================================================
    Randomize Wire Color - macroScripts  v3.0.0  (2026-12-02)

    Author  : Yegor Tsyba
    Web     : https://www.artstation.com/yegortsyba

    Description:
        Two menu / toolbar / hotkey commands for Randomize Wire Color,
        installed in  <user scripts>\YegorTsyba\YT_RandomizeWireColor\ :
          "Randomize Wire Color"         - opens the window.
          "Randomize Wire Color (Quick)" - colors the selection right away
                                           with the last settings, no window.

    How to use:
        Drag YT_RandomizeWireColor_v3.0.0.mzp into a 3ds Max viewport to
        install. Then Customize > Customize User Interface (2025+:
        Customize > Menu Editor / Hotkey Editor), category "YT Tools" -
        drag the actions into a menu or a toolbar, or assign hotkeys.

    Compatibility: 3ds Max 2018 and newer

    License and disclaimer:
        Copyright (c) 2023-2026 Yegor Tsyba. All rights reserved.
        Free for personal and commercial use.
        Do not sell, re-upload or redistribute this script, modified or not,
        without written permission of the author - share a link to the
        author's page instead.
        THIS SCRIPT IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
        OR IMPLIED. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY CLAIM,
        DAMAGES, DATA LOSS OR OTHER LIABILITY ARISING FROM THE USE OF THIS
        SCRIPT. USE AT YOUR OWN RISK AND SAVE YOUR SCENE BEFORE USING IT.
    ========================================================================== */

macroScript YT_RandomizeWireColor category:"YT Tools" buttonText:"Randomize Wire Color" toolTip:"Randomize Wire Color - Yegor Tsyba"
(
    on execute do
    (
        local toolPath = (getDir #userScripts) + "\\YegorTsyba\\YT_RandomizeWireColor\\YT_RandomizeWireColor.ms"
        if doesFileExist toolPath then fileIn toolPath
        else messageBox ("Randomize Wire Color is not found:\n" + toolPath + "\n\nInstall it again: drag the YT_RandomizeWireColor .mzp into a viewport.") title:"Randomize Wire Color"
    )
)

macroScript YT_RandomizeWireColorQuick category:"YT Tools" buttonText:"Randomize Wire Color (Quick)" toolTip:"Randomize Wire Color (Quick) - last settings, no window"
(
    on execute do
    (
        global YT_RandomizeWireColor
        global YT_RandomizeWireColor_NoDialog
        local toolPath = (getDir #userScripts) + "\\YegorTsyba\\YT_RandomizeWireColor\\YT_RandomizeWireColor.ms"
        if YT_RandomizeWireColor == undefined and doesFileExist toolPath do
        (
            YT_RandomizeWireColor_NoDialog = true
            try (fileIn toolPath) catch ()
            YT_RandomizeWireColor_NoDialog = false
        )
        if YT_RandomizeWireColor == undefined then
            messageBox ("Randomize Wire Color is not found:\n" + toolPath + "\n\nInstall it again: drag the YT_RandomizeWireColor .mzp into a viewport.") title:"Randomize Wire Color"
        else
        (
            YT_RandomizeWireColor.loadSettings()
            local outcome = try (YT_RandomizeWireColor.randomizeColors()) \
                            catch (#(false, "Unexpected error: " + getCurrentException()))
            displayTempPrompt ("Randomize Wire Color: " + outcome[2]) 3000
        )
    )
)
