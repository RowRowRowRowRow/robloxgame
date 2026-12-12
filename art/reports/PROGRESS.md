# Art sprint progress (resume here)

Blender: 5.3.1 headless at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (run `blender.exe -b -P scripts/X.py -- args`). Cycles CPU renders ~20s each at 960x720/64spp. Blender MCP tools exist (deferred) but headless CLI is what I use.
Python 3.11 + PIL available for contact sheets. Refs viewed via art/refs/contact_0/1.jpg (23 jpgs in Downloads\bombrush refrences).

## Facts (source of truth)
Arena 160x130 studs, walls 12 high, goal ring r=4 at 9 from end wall (x=+-71), bomb d=2.6 (Core Gold #FFD23F, brass band), hammer shaft 5.6, head face -Z in Roblox (+Y in Blender), HoldFromEnd 1.6. Centre ring d=24. Team colours orange/blue, red = danger only. 1 Blender unit = 1 stud; FBX export Y-up -Z fwd.

## Done
- scripts/brlib.py (palette, material library, bmesh primitives, studio/render/export helpers) - works.
- scripts/bomb.py: v1 built+rendered (renders/iterations/bomb_v1_stable.png), 8000 tris (too many; target <=6k), states stable/warning/critical/off via `-- state`. Blender file art/blender/bomb.blend saved. Needs: revision (core more visible, shell reads as cage), export FBX, 4-state renders.
- scripts/hammer.py: builds (5.9k tris), render of orange NOT yet inspected (run `-- orange`; outputs renders/iterations/hammer_v1_orange*.png, hammer_v1_equipped.png).

## TODO (in order)
1. Inspect hammer renders, revise. 2. goal.py (reactor hoop behind ring pad, team variants, idle/scored). 3. foundry.py (art layer around 160x130 pitch; landmark = suspended Crucible Core gantry over centre; separate Gameplay vs Decor collections). 4. showcase.blend + hero/gameplay/overview/lineup/wireframe renders. 5. exports (art/exports/*, FBX) 6. review scoring + 1 revision each. 7. docs/ART_DIRECTION.md (incl. reference manifest), docs/ASSET_SPECIFICATIONS.md, docs/ART_SPRINT_REPORT.md. Commit art/ + docs only; never BombRush.rbxl; commit msg ends "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>".
Design decisions: bomb = warm-white/gunmetal shell + gold core (distinct from team colours); hammer body team-painted barrel head + rubber bumper; goal = vertical containment hoop behind the pad (5 studs gap to wall), team-colour accents; foundry landmark = suspended reactor sphere over centre.
