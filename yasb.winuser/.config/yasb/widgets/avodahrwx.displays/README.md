# Displays

Displays is a widget for the [YASB](https://github.com/amnweb/yasb) 3 status bar on Windows. It switches your monitor layout the way Win+P does, and sets each monitor's brightness, resolution and more, right from the bar.

Its icon shows the display layout in use. A left click opens a popup where you switch between Extended, Mirrored and one monitor alone, and set each monitor's brightness, contrast, resolution, refresh rate, HDR and orientation. A right click swaps between two layouts you pick, such as your everyday Extended layout and one monitor for gaming.

![The Displays popup open below its icon on the bar: layout buttons for Extended, Mirrored and each of two monitors alone, with Extended selected, then a card for each monitor, the main display's settings open to show its resolution, refresh rate, HDR and orientation](.github/media/displays.png)

## Requirements

- YASB 3.0 or later, on Windows 10 or 11.
- Windows PowerShell, which comes with Windows.
- For brightness and contrast: monitors that support DDC/CI, or a laptop screen. Monitors without it still get the layout tiles.

## Install

Open **YASB Addons** from YASB's tray menu, find **Displays**, and click **Install**. Or run:

```powershell
yasbc addons install avodahrwx.displays
```

Then list `avodahrwx.displays` under a slot of a bar in `config.yaml`:

```yaml
bars:
  yasb-bar:
    widgets:
      right:
        - avodahrwx.displays
        - Clock
```

## Use

- **Left click** opens the popup.
  - **Layout** has a tile for Extended, Mirrored, and each monitor alone. The lit tile is the layout in use. Click a tile to switch.
  - **Monitors** has a card for each connected monitor, with brightness and contrast sliders when the monitor supports them, and its Display settings (see below). With three or more monitors, each card also has a switch, so you can turn on any combination of monitors.
- **Right click** swaps between two layouts. In the popup, a small swap mark shows which two. The tooltip says where the next right click goes. If the layout in use is neither of the two, the right click goes to the first one.
- **Enter** or **Space** opens and closes the popup when the widget has keyboard focus.

With a single monitor there are no layout tiles and the right click does nothing. You can't switch off the last monitor still on.

## Monitor order and names

Monitors are numbered from the left, as you've arranged them in Windows' Display settings, so the tile for monitor 1
lights the left screen in its drawing. Windows' own numbers in Settings can differ: Windows doesn't let other
programs read them. While only one monitor is on, Displays keeps the order it last saw with two or more on.

A tile has room only for the number, such as **1 only**; hover over it for the monitor's name. Two monitors of the
same model show as, say, **DELL S2725QS (1)** and **DELL S2725QS (2)**, left to right.

To give a monitor your own name, such as **Desk** or **Games**, right-click its tile or its name in the popup, type a
name of up to 20 characters and press Enter. From the keyboard, Tab to the monitor's name and press Enter, or press
Shift+F10 on its tile. Your name shows in place of Windows' name everywhere, tiles and Prefs included. **Use Windows'
name** puts the original back.

## Pick the right click's layouts

With [Prefs](https://github.com/avodahrwx/yasb-addons-prefs) on your bar, its panel lists two Displays settings: **Right click switches between** and **and**. Each offers Extended, Mirrored, Main display only, and each connected monitor alone. **Main display only** follows whichever monitor is the main display.

Until you pick a pair in Prefs, the right click swaps between Extended and the main display alone. A pair you picked stays, even if you later take Prefs off your bar. If a monitor you picked isn't connected, the right click uses that pair too, and the tooltip says so.

## Display settings

Each monitor that's on has a **Display settings** section in its card. Click its title to open it; the popup remembers which are open until YASB restarts.

- **Resolution** lists the monitor's resolutions, largest first. The monitor's own is marked recommended.
- **Refresh rate** lists the rates the monitor offers at its resolution. A new resolution keeps your rate when it offers it, and otherwise takes the highest.
- **HDR** turns HDR on or off. It shows only on monitors that support HDR.
- **Orientation** offers Landscape, Portrait, Landscape (flipped) and Portrait (flipped).
- **Make main display** shows on every monitor that isn't the main display. YASB picks the bar for the main display only when it starts, so the widget reloads YASB after the change.

After a change to the resolution, refresh rate or orientation, the card asks **Keep these display settings?** Click **Keep** to save that monitor's resolution, refresh rate and orientation, exactly as shown, in Windows' own display configuration, as Settings does. Click **Revert**, or wait 15 seconds, to put back what the monitor had before the change, unsaved. If that fails, the script falls back to the configuration Windows has saved, but only when that monitor is still connected and on. HDR and the main display change at once.

YASB restarts when the screens change, so the popup may freeze or disappear for a few seconds. It then opens again, once per change, on the bar of your main display, when that bar has the Displays widget, with the seconds left. While a change waits, the widget reads the state every second.

The 15-second timer runs in its own process, so it puts the old settings back even if YASB doesn't come back. Closing the popup with Esc or the bar icon doesn't stop it.

While a change is running or waiting for Keep, the other display settings, the layout tiles and the right click are disabled, and the popup stays open when it loses focus. The script itself also refuses another change, a layout switch, HDR and Make main display until you answer. The brightness and contrast sliders stay enabled. If a screen stays dark after a change, wait 15 seconds, or press Win+P and choose Extend, which usually puts back the saved settings too.

In Mirrored, the monitors share one picture, so a resolution or refresh rate change on one card changes them all.

## What happens when you switch

- Screens go dark for a moment while Windows changes the layout, as with Win+P.
- If every screen stays dark, for example after picking a monitor that's turned off, press Win+P to open Windows' display switcher, use the arrow keys to reach Extend, and press Enter. You can do this without seeing the screen, and it works without YASB.
- komorebi and GlazeWM notice the change themselves. komorebi keeps the workspaces of a monitor that turns off and restores them when it comes back; set `display_index_preferences` in `komorebi.json`, as komorebi recommends, so monitor numbers stay the same. Windows from a monitor that turns off wait on the remaining screen until it comes back.
- Sound through a monitor's speakers moves to another output when that monitor turns off.
- Windows moves windows off a monitor that turns off. To have them go back when it returns, turn on **Remember window locations based on monitor connection** in Settings > System > Display > Multiple displays.
- Mirrored with monitors of different resolutions uses a resolution both can show, so the sharper one looks softer.
- YASB closes the bar on a monitor that turns off and brings it back when the monitor returns.

## How it works

`displays.ps1` reads and switches the layout through Windows' display configuration API, the one Win+P and Settings use. It also changes a monitor's resolution, refresh rate and orientation through Windows' display settings call, HDR and the main display through the display configuration API. The main display changes in one step that Windows applies whole. After Make main display, the widget runs `yasbc reload` from YASB's folder. A resolution, refresh rate or orientation change isn't saved until you keep it. It writes a small file, `pending.json` in its data folder, `%LOCALAPPDATA%\YASB\data\avodahrwx.displays`, and starts a hidden `powershell.exe` with `Start-Process`. That process waits up to 15 seconds, longer only if the file is locked, and puts the old settings back unless you keep them. Keep, Revert or the timer deletes the file, and the process ends. If a timer didn't run, for example across a sign-out, the next read of the state puts the change back. The timer and the stale check write what they put back, and any errors, to `displays.log` in the same folder, which keeps its last 50 lines. A damaged pending file is moved aside to `pending.json.bad` after a minute. The widget runs `displays.ps1` with Windows PowerShell, with `-ExecutionPolicy Bypass` for that one run, when YASB starts, when screens change, when the popup opens, when you switch, when you change a setting, and each second while a change waits for Keep. It makes no network calls and needs no admin rights. Brightness and contrast come from YASB itself, and the script reports each monitor's Windows display handle so the popup can put each monitor's sliders on its own card.

The order is kept in `order.json` in the same data folder, and the names you give your monitors in `aliases.json`. Each monitor is known by the maker and model code in its EDID and by its serial number, so a pick in Prefs survives moving the monitor to another port. A monitor that reports no serial number is known by its maker, model code and an id from the port it's connected to.

## More for YASB

- [YASB](https://github.com/amnweb/yasb): the status bar for Windows that these addons run on.
- [yasb-addons](https://github.com/amnweb/yasb-addons): the official collection of YASB addons.

### My other YASB projects

- [Catelier](https://github.com/avodahrwx/catelier): a Catppuccin bar for YASB 3, with its Purrlescence theme, Taboret layout and widgets for komorebi and GlazeWM. It comes with Prefs, Displays, Drives and Tasks.
- [Prefs](https://github.com/avodahrwx/yasb-addons-prefs): one settings panel for your theme, layout and widgets, kept in a file that updates never touch.
- [Drives](https://github.com/avodahrwx/yasb-addons-drives): how full your drives are and how healthy each disk is.
- [Tasks](https://github.com/avodahrwx/yasb-addons-tasks): your TickTick or Todoist tasks on the bar.
- [yasb-uxlint](https://github.com/avodahrwx/yasb-uxlint): renders an addon in other themes, in light and dark mode, on every bar edge and at every display scale, and flags what its users would run into, such as faint text or a popup off the screen.

My other projects are on [my GitHub profile](https://github.com/avodahrwx).

## License

MIT
