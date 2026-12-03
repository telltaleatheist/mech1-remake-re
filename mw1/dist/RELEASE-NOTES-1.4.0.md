## MechWarrior 1 Remake 1.4.0 (2026-12-03)

- **A gamepad's d-pad and triggers bind like buttons** (issue #14). They used to work only as the free look and the
  throttle, so a pad couldn't reach enough commands. In KEY BINDINGS' joystick column they now bind like any button,
  shown as D-pad Up, D-pad Right, D-pad Down, D-pad Left, Left Trigger and Right Trigger (a trigger counts as pressed
  halfway down). A d-pad direction bound to a command stops moving the view, and a trigger bound to one stops moving
  the throttle; the ones you leave unbound work as before.
- **Joystick buttons up to 63 bind.** Buttons past 15 couldn't be bound, and a HOTAS has more. Now every button up to
  63 binds, and the controls file keeps it.
- **A stick or HOTAS your computer sees as a gamepad has all its buttons.** Only the buttons its gamepad mapping names
  used to count, so the rest did nothing. They are now buttons 17 and up. An ordinary pad's buttons bind as before.
- **SETTINGS > CONTROLS has PRECISE MOUSE and RUMBLE.** PRECISE MOUSE (off to start) moves the aim exactly as far as
  you move the mouse; RUMBLE (on to start) turns the pad's rumble off or on. Each takes effect at once and is saved
  under the same setting MechWarrior 3 and Pirate's Moon use, so a choice means the same in all three games.
- **A mission with lancemates no longer pauses as it starts.** The start waited a moment while the map of the ground
  your lancemates find their way by was made around you. It is now made as it is first needed, over the first moments
  of play. They walk the same.
- **Windows: a program the Remake starts holds none of its open files.** A download and the setup no longer keep the
  Remake's log or a file being written in use while they run.

Your saves and settings are kept.
