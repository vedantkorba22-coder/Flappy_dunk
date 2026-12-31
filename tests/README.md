# Gameplay regression playtest

```sh
godot --headless --path . --fixed-fps 60 --scene res://tests/playtest.tscn
```

To render the same playtest and save screenshots:

```sh
godot --path . --fixed-fps 60 --scene res://tests/playtest.tscn --resolution 540x960
```

Screenshots are saved to `/tmp/opencode/flappy-playing.png`,
`flappy-death.png`, and `flappy-playthrough.png`.

The runner loads the actual menu/game scenes and dispatches mouse, keyboard,
and touch events through Godot. It tests waiting for the first press, held keys,
pointer deduplication, death/pause, Retry/Main Menu, scoring, upward rejection,
actual rim collisions, visual-only spin, and the trailing-edge miss threshold.
It also checks the fixed horizontal ball lane, moving hoops stopping at side
contact and resuming after clearance, and scored rims becoming non-solid.
Contact regressions cover glancing top/underside impacts and initial penetration,
plus pausing other hoops and the spawn countdown while the contacted hoop and
player remain active, then resuming automatically after separation.
Isolated trajectory tests reposition the ball to exercise specific collisions.
The final three-basket round uses only flap inputs with the normal spawner,
gravity, and scrolling speed; it never moves the ball or hoops.

Use fixed FPS for repeatability: the test's tap planner takes CPU time, which
otherwise causes physics catch-up ticks between its input samples. This is a
test-run option, not a change to the project's speed or physics settings.

Failures return exit code 1. This is automated gameplay testing, not a substitute
for human difficulty/balance feedback.
