# Pirate's Moon Rebuild 1.8.0 (2026-12-09)

The mouse's aim can be eased as one vector, the mech lab's armor numbers can
be dragged, and a lancemate with no 'Mech no longer opens a page for one.

## New

- **A MOUSE VECTOR option** (issue #24), off by default. The aim eases toward
  where you point on each axis on its own, so a small diagonal stroke snapped
  one axis and left the other still easing, and the aim leaned toward the long
  axis. With MOUSE VECTOR on, the two axes ease as one, so the aim keeps your
  stroke's direction all the way. It is the Upgrades page's MOUSE VECTOR row,
  or `mousevector=1` in `mw3.cfg`, or `--mouse-vector` for one run.
- **A LAB DRAG option** (issue #24), off by default. In the mech lab's armor
  page, press a number and drag sideways to step it, one step for each four
  pixels, and the mouse wheel over it steps it too. Every step is the arrow's
  own, so the limits hold. It is the Upgrades page's LAB DRAG row, or
  `labdrag=1` in `mw3.cfg`, or `--lab-drag` for one run.

## Fixed

- **The mech lab no longer opens the criticals or weapon groups page for a
  lancemate with no 'Mech** (issue #26). From one of those pages, pressing
  another slot's button showed the same page for a lancemate who has no
  'Mech, whose own criticals and weapon groups tabs are off. The chassis
  page, where that slot is given a 'Mech, now takes its place.
- **Windows: a crash says where it happened.** The log now names the module
  and the offset that crashed, whether it was a read or a write and at what
  address, and a stack of up to 32 frames, so a report can be traced.

## Versions

- Pirate's Moon: 1.8.0. Your pilots, saves, settings, mods and game files are
  kept.
