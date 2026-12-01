# AudioRouter

## Basic Description

**AudioRouter** is a Lua Script for the Ardour DAW (v9+) (as well as Harrison Mixbus v12+) that allows you to quickly create audio connections (whether direct or via Aux Sends) to or from a selection of one or more tracks and/or buses.

![Aux_Send_Router_Opening_Window](https://github.com/GhostsonAcid/AudioRouter/blob/main/Images/AudioRouter(v1%2C0)_First_Window.png)

This tool can be quite helpful for large projects with complicated and/or numerous routing requirements, esp. if predominately routing using _Aux Sends_ (like me), effectively replacing the more tedious approach of adding one Aux Send at a time.  However, for applying numerous _direct connections,_ you may find that Ardour's built-in _"Routing Grid" windows_ are superior!

> [!NOTE]
> Anyone interested in why anyone would/should prefer using ***Aux Sends*** in Ardour/Mixbus instead of direct connections, you can start here with this Ardour forum post by Robin Gareus (x42): [On Delay Compensation & Recommendations for Routing](https://discourse.ardour.org/t/on-delay-compensation-recommendations-for-routing/104016).  In a nutshell, Aux Sends offer more reliable _Plugin Delay Compensation (PDC),_ as well as give you specific gain/level control, placement (e.g. in a plugin chain), and the ability to mute/disable them (-among a few other things).

### Features:

- Supports audio *and* midi tracks/buses.
- Select from all available *existing* tracks and/or buses in the session.
- Route *from* the selected track(s)/bus(es) to a new or existing bus.
- Route *to* the selected bus(es) from a new or existing track/bus.
- Conveniently set the send level (in dB) you want to use for any new Aux Sends created (-default is 0dB).
- Automatically saves the session just before making connections or creating new routes (i.e. tracks/buses), just in case something goes wrong.
- Change "default_as_aux_send = true" (-near the top of the script) to _false_ if you prefer having _direct connections_ be the default setting instead.

--------------------------------------------------

## Examples (of Aux Send use):

### "Option 1 - Route the current selection to a bus...":

![Aux_Send_Router_Opening_Window](https://github.com/GhostsonAcid/AudioRouter/blob/main/Images/AudioRouter_Aux_Sends_Example_1_(Direction_Option_1).gif)

### "Option 2 - Route from a track/bus to the current selection...":

![Aux_Send_Router_Opening_Window](https://github.com/GhostsonAcid/AudioRouter/blob/main/Images/AudioRouter_Aux_Sends_Example_2_(Direction_Option_2).gif)

--------------------------------------------------

## Installation

Simply [click here to download the AudioRouter.lua (v1.1) file](https://github.com/GhostsonAcid/AudioRouter/releases/download/v1.1/AudioRouter.lua), and then do the following based on your OS:

### GNU/Linux:

1. Navigate to the $HOME/.config/ardour9(or)mixbus12/scripts folder.
2. Place AudioRouter.lua in that scripts folder.
3. _(continues below...)_

### macOS/Mac OS X:

1. Open a Finder window, press cmd-shift-G, and type-in: ~/Library/Preferences/Ardour9(or)Mixbus12/scripts/
2. Place AudioRouter.lua in that scripts folder.
3. _(continues below...)_

### Windows:

1. Navigate to the %localappdata%\ardour9(or)mixbus12\scripts folder. 
2. Place AudioRouter.lua in that scripts folder.
3. _(continues below...)_

### _Continued steps for all systems:_

3. Open Ardour and go to _Edit → Lua Scripts → Script Manager._
4. Select an "Action" (e.g. "Action 1", etc.) that is "Unset", then click "Add/Set" at the bottom-left.
5. Click "Refresh", and then find and select **AudioRouter** in the "Shortcut" drop-down menu.
6. Click "Add" and then close the Script Manager window.
7. **AudioRouter** now exists as an easy-access button in the top-right of the DAW (-look for the unique 'routing' icon!).

> [!TIP]
> You can always just click any empty shortcut button in the top-right, hit "Refresh", and then find and set **AudioRouter** from the dropdown menu!  Also, to remove a shortcut from a button, hold shift and then right-click it.

--------------------------------------------------

## Additional notes:

**AudioRouter** is partially based on (and motivated by) the modest ["Send Tracks to Bus" Lua script](https://github.com/Ardour/ardour/blob/master/share/scripts/send_to_bus.lua) by Robin Gareus that is included with Ardour 9. *~Thanks, Robin!*

If you're interested in getting into Lua scripting for Ardour, [this trove of examples](https://github.com/Ardour/ardour/tree/master/share/scripts) is absolutely essential(!), as well as the [Lua Bindings Class Reference](https://manual.ardour.org/lua-scripting/class_reference/) list.

--------------------------------------------------

_~Enjoy!_

J. K. Lookinland
