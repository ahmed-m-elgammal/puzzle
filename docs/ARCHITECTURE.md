# Architecture
Godot 4.3, GDScript, 1920x1080 landscape, canvas_items stretch, gl_compatibility.
- src/core: pure rules, no scene tree. content, puzzle (PuzzleRuntime, PuzzleSolver, LevelGenerator), merge, economy (Inventory, RewardService, NeedDrops), world, progression, save (atomic write with .bak), adaptive (Frustration, TouchTolerance).
- src/services (autoloads): Game (owns the profile, wires the cores), Loc (JSON strings, Arabic font, RTL), Sfx (synthesized tones).
- src/ui: kit (UI, DButton, DPanel, PipBubble, ItemIcon), art (Doodle strokes and paper, ItemArt shapes), puzzle, workbench, world, screens.
- src/app/main.gd: router, left rail, overlays.
Rule: UI never decides outcomes. PuzzleRuntime validates every move; Game applies rewards once.
