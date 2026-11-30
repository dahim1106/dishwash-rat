# 설거'쥐' (Godot 4)

First-person 3D arcade: a white rat inside a huge white plank house shoots dirty dishes through rat holes. Humans outside place cheese & sticky traps.

**Engine:** Godot **4.7.2**

## Run (desktop)

```bash
# From repo root — uses bundled binary if present:
/agent/tools/godot --path /agent/dishwash-rat-godot

# Or with Godot on PATH:
godot4 --path /agent/dishwash-rat-godot
```

Editor:

```bash
/agent/tools/godot --editor --path /agent/dishwash-rat-godot
```

## Controls

- WASD — move
- Mouse — look (click to capture)
- Click / Space — water blaster
- M — mute
- Esc — release mouse

## Notes

- The older Three.js build under `/agent/dishwash-rat` is **deprecated** (kept for reference only).
- HTML5 export needs Godot export templates installed (`Editor → Manage Export Templates` or download matching 4.7.2 templates).
