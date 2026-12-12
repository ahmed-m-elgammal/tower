# Screens of the vertical slice

Rendered from the running project, not drawn: every file is a frame captured from
Godot at 1080x2340 with `--shot` (see `src/main.gd`), from one fixed save so the
pairs compare like for like.

The save is reproducible:

    godot --headless --path . --script res://tools/shot_state.gd -- --seed 2026 --year 1972 --days 3 --build workshop
    xvfb-run -a godot --path . --resolution 1080x2340 -- --shot --out /tmp/tower.png

| File | State |
|---|---|
| `tower-screen.png` | Day 4, 1972: nine floors, seven let, two live problems, the build tray |
| `tenant-card.png` | A tenant card laid over the building |
| `event-card.png` | A problem with two priced choices |
| `archive.png` | The register: who is here, and what became of them |
| `tower-screen-rtl.png` | The same screen forced right to left (`--rtl`), proof the layout mirrors |
| `before/*.png` | The same save on the flat pre-pass UI, for comparison |

Art is flat and coded: sky gradient, room interiors, plants, furniture and
portraits are drawn in `src/ui/`, so painted art can replace them through the
theme without touching layout.
