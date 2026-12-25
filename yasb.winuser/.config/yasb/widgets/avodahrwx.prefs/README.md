# Prefs

Prefs is a widget for the [YASB](https://github.com/amnweb/yasb) 3 status bar on Windows. It adds a button to your bar
that opens one short panel for the settings of your whole config: your theme's colors, your bar's border, your
widgets' options. You change them in one place, without editing files or knowing which addon a setting belongs to.

> [!NOTE]
> Prefs needs other addons to work with. It shows only the settings of addons that support it, such as those listed
> under [Addons that support Prefs](#addons-that-support-prefs). On its own, the panel opens and says **No settings
> to show**.

> [!TIP]
> Do you make themes, layouts, widgets or configs? [Prefs for developers](DEVELOPERS.md) shows how to put your
> addon's settings in the panel, and the [Prefs skill](DEVELOPERS.md#using-an-ai-coding-agent) teaches your AI
> coding agent to do it.

![The Prefs panel open from its button at the right end of the bar, titled Catelier: a theme's Colors section with a flavor dropdown, dark flavor buttons, accent color swatches and translucency buttons, a Bar section with a corners slider, density and border buttons, and closed sections for Tasks and Displays, above Reset to defaults and Apply](.github/media/prefs-preview.png)

## What Prefs does

Each addon on your bar that supports Prefs adds its settings to the panel, in a section you open and close by
clicking its heading. Add such an addon to your bar and its settings show up there, with nothing to set up.

Each setting is a dropdown, a row of buttons, a set of color swatches, a switch or a slider. One you've changed but
not applied shows in bold, with a mark in the accent color beside it. **Apply** saves your changes and the bar
updates without a restart. If you close the panel first, it asks whether to apply or discard them.

Your settings are kept in a folder of their own, so installing or updating an addon never touches them.

## Install Prefs

You need YASB 3 or later, and at least one addon that supports Prefs.

1. Install Prefs in either of these ways:

   - Open **YASB Addons** from YASB's tray menu, find **Prefs** in **Browse**, and install it.
   - Or run the following command:

     ```powershell
     yasbc addons install avodahrwx.prefs
     ```

2. In `config.yaml`, in your config folder, add `avodahrwx.prefs` to the widgets of **every** bar. For example, at
   the end of the right side of a bar named `yasb-bar`:

   ```yaml
   bars:
     yasb-bar:
       widgets:
         right:
           - avodahrwx.prefs
   ```

   Addons get their settings through Prefs, so on a bar without it they use their defaults.

3. To load the changes, run the following command:

   ```powershell
   yasbc reload
   ```

Confirm that it works:

1. Find the button with three vertical dots on the bar.
2. Click it. The panel opens with the settings of the addons on your bars.
3. Change a setting and click **Apply**. The bar changes at once.

## Addons that support Prefs

- [Purrlescence](https://github.com/avodahrwx/catelier): a Catppuccin theme, part of the Catelier config, which comes
  with Prefs already set up.
- [Displays](https://github.com/avodahrwx/yasb-addons-displays): switch between Extended, Mirrored and one monitor
  alone, and set each monitor's brightness and contrast.
- [Drives](https://github.com/avodahrwx/yasb-addons-drives): how full your drives are and how healthy each disk is.
- [Tasks](https://github.com/avodahrwx/yasb-addons-tasks): your TickTick or Todoist tasks on the bar.

An addon's own page says whether it supports Prefs.

## Troubleshooting

**The panel says "No settings to show".**
None of the addons on your bars supports Prefs. Add one, or ask its author to support Prefs.

**A bar ignores your settings.**
Make sure `avodahrwx.prefs` is in that bar's widgets in `config.yaml`, then run `yasbc reload`.

**The panel says "Some changes show after a reload".**
Some addons take their settings only when they load. Click **Reload YASB**.

**The panel says "Couldn't save" after you click Apply.**
Another program has your settings file open. Close it there, then click **Apply** again.

**The panel greys out the settings and says to fix or delete the file.**
Your settings file was edited and is no longer valid. It's in `%LOCALAPPDATA%\YASB\data\avodahrwx.prefs`. Delete it
to go back to all the defaults, or see [The settings file](DEVELOPERS.md#the-settings-file) to fix it.

## Privacy

Prefs reads your config folder's `manifest.json`, and reads and writes only its own settings files. It runs
`yasbc reload` only when you click **Reload YASB**. It sends nothing over the network.

## More for YASB

- [YASB](https://github.com/amnweb/yasb): the status bar for Windows that these addons run on.
- [yasb-addons](https://github.com/amnweb/yasb-addons): the official collection of YASB addons.

### My other YASB projects

- [Catelier](https://github.com/avodahrwx/catelier): a Catppuccin bar for YASB 3, with its Purrlescence theme, Taboret
  layout and widgets for komorebi and GlazeWM. It comes with Prefs, Displays, Drives and Tasks.
- [Displays](https://github.com/avodahrwx/yasb-addons-displays): switch between Extended, Mirrored and one monitor
  alone, and set each monitor's brightness and contrast.
- [Drives](https://github.com/avodahrwx/yasb-addons-drives): how full your drives are and how healthy each disk is.
- [Tasks](https://github.com/avodahrwx/yasb-addons-tasks): your TickTick or Todoist tasks on the bar.
- [yasb-uxlint](https://github.com/avodahrwx/yasb-uxlint): renders an addon in other themes, in light and dark mode, on
  every bar edge and at every display scale, and flags what its users would run into, such as faint text or a popup off
  the screen.

My other projects are on [my GitHub profile](https://github.com/avodahrwx).

## License

MIT. See [LICENSE](LICENSE).
