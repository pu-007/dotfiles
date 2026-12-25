# Changes

## Version 2, 2026-12-12

- The panel opens beside the bar when the bar is on the left or right edge of the screen. It used to open on top of it.
- A Collapse all button in the panel's heading closes every section. It shows while one is open.
- A number with many steps, such as a port, is a box to type in instead of a slider. A slider has a mark at each step
  only when it has 20 steps or fewer. It used to draw two marks for every step, which made a panel with a port in it
  very slow to open.
- A setting you've changed but not applied stays in the normal text color, in bold, with a small mark in the accent
  color beside it. The accent color alone was too faint to read in some themes.
- Keyboard: Tab scrolls the panel to the control it moves to, and the focus ring shows whole instead of being cut off
  at the edge of an open section. Color swatches can be reached with Tab and chosen with Enter or Space. On a slider,
  Shift with an arrow key or Page Up and Page Down moves ten steps, and Home and End go to the ends. In a number box,
  Up and Down move one step, and Shift or the page keys move ten.
- Screen readers read each switch, dropdown and slider by the name of its setting.
- DEVELOPERS.md has advice on which settings to offer in the panel, and a section on the yasb-prefs skill, which
  teaches AI coding agents how to add Prefs support to an addon.

## Version 1, 2026-12-09

First release.
