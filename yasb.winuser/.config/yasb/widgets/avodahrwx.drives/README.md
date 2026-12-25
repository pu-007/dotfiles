# Drives

Drives is a widget for the [YASB](https://github.com/amnweb/yasb) 3 status bar on Windows. It shows how full your drives are and how healthy each disk is.

The bar shows how full C: is, or the drive you choose. Its popup lists every physical disk with its health, and every volume on it with a usage bar. With LibreHardwareMonitor running, each disk also shows its temperature, life left, spare area, hours on and data written. The icon turns to a warning when a disk is too hot, wearing out or reported unhealthy by Windows, or when a volume is nearly full.

![The Drives popup open below its spot on the bar, with readings from LibreHardwareMonitor: three disks marked Healthy, an NVMe SSD, a SATA SSD and a hard drive, each with its temperature, life left or time powered on, and a usage bar for its volume](.github/media/drives.png)

## Requirements

- YASB 3.0 or later, on Windows 10 or 11.
- Windows PowerShell, which comes with Windows.
- Optional: [Prefs](https://github.com/avodahrwx/yasb-addons-prefs), to change the settings from a panel.
- Optional: [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor), for temperatures and wear.

## Install

Open **YASB Addons** from YASB's tray menu, find **Drives**, and click **Install**. Or run:

```powershell
yasbc addons install avodahrwx.drives
```

Then list `avodahrwx.drives` under a slot of a bar in `config.yaml`:

```yaml
bars:
  yasb-bar:
    widgets:
      right:
        - avodahrwx.drives
        - Clock
```

## Use

- **Left click** opens the popup. Click a volume there to open it.
- **Right click** opens the bar's volume.

A volume opens in File Explorer, or in the file manager you've made Windows' default for folders, such as Directory
Opus or Files.

The widget reads the drives every 60 seconds, and every 5 seconds while its popup is open. Removable drives such as USB sticks and SD cards aren't listed.

## Temperatures and wear

Run LibreHardwareMonitor as administrator and turn on **Options > Remote Web Server > Run**. The widget reads its web server on port 8085 (Prefs can change the port) and finds each drive on its own, so there are no sensor IDs to set. Without LibreHardwareMonitor you still get space and Windows' health status.

## Warnings

The icon and the disk's card turn to the warning or critical color at these levels, which you can change in Prefs:

| Check | Warning | Critical |
| --- | --- | --- |
| Windows' health status | Warning | Unhealthy |
| NVMe temperature | At or above the drive's own warning temperature, or 70 °C | At or above the drive's own critical temperature, or 80 °C |
| SATA SSD temperature | At or above 60 °C | At or above 70 °C |
| Hard drive temperature | At or above 50 °C | At or above 55 °C |
| Life left | Below 20% | Below 10% |
| NVMe spare area | Less than 10 points above the drive's threshold | At or below it |
| Volume used | At or above 90% | At or above 95% |

Hours on and data written are shown but never warn, since age alone doesn't mean a drive is failing.

## Change the options

With [Prefs](https://github.com/avodahrwx/yasb-addons-prefs) on your bar, its panel has a Drives section: the drive the bar shows, the levels in the table above, whether to read LibreHardwareMonitor and on which port, and how often the readings refresh. Prefs keeps your choices in its own data folder, so updates never touch them, and Drives uses them on a bar without Prefs too.

## How it works

`drives.ps1` reads the physical disks, their health status and the lettered volumes from Windows. The widget runs it with Windows PowerShell, with `-ExecutionPolicy Bypass` for that one run. It needs no admin rights. The only network request is to LibreHardwareMonitor's web server on your own PC.

## More for YASB

- [YASB](https://github.com/amnweb/yasb): the status bar for Windows that these addons run on.
- [yasb-addons](https://github.com/amnweb/yasb-addons): the official collection of YASB addons.

### My other YASB projects

- [Catelier](https://github.com/avodahrwx/catelier): a Catppuccin bar for YASB 3, with its Purrlescence theme, Taboret layout and widgets for komorebi and GlazeWM. It comes with Prefs, Displays, Drives and Tasks.
- [Prefs](https://github.com/avodahrwx/yasb-addons-prefs): one settings panel for your theme, layout and widgets, kept in a file that updates never touch.
- [Displays](https://github.com/avodahrwx/yasb-addons-displays): switch between Extended, Mirrored and one monitor alone, and set each monitor's brightness and contrast.
- [Tasks](https://github.com/avodahrwx/yasb-addons-tasks): your TickTick or Todoist tasks on the bar.
- [yasb-uxlint](https://github.com/avodahrwx/yasb-uxlint): renders an addon in other themes, in light and dark mode, on every bar edge and at every display scale, and flags what its users would run into, such as faint text or a popup off the screen.

My other projects are on [my GitHub profile](https://github.com/avodahrwx).

## License

MIT
