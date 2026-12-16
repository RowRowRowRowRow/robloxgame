# Core Breaker · Day 7 exclusive

A hooked steel cage holds sixteen pieces of a fractured bomb shell around one gold core, with the widest cracks facing the striking plate. The open back gives the head a distinct profile at 60 pixels, and a raised white seven inside the face ring marks the week it took to earn.

## Paint map

| FBX mesh | ArtAssets role | Triangles |
|---|---|---:|
| BR_HammerCB_ShaftCore | Steel | 36 |
| BR_HammerCB_Grip | Rubber | 840 |
| BR_HammerCB_Pommel | Dark | 92 |
| BR_HammerCB_HeadGlow | glow | 228 |
| BR_HammerCB_Hardware | Brushed | 688 |
| BR_HammerCB_Core | Gold | 288 |
| BR_HammerCB_Shards | Dark | 864 |
| BR_HammerCB_HeadShell | Dark | 152 |
| BR_HammerCB_Cradle | Steel | 216 |
| BR_HammerCB_Cage | Dark | 552 |
| BR_HammerCB_Livery | paint | 360 |
| BR_HammerCB_Bumper | Rubber | 60 |
| BR_HammerCB_FaceGlow | glow | 192 |
| BR_HammerCB_Armour | WarmWhite | 412 |
| **14 meshes** | **8 roles** | **4,980** |

The FBX uses blue for team paint and both team lights. HeadGlow combines the rear latch, throat, shaft socket and pommel. FaceGlow is the front ring. Core stays gold on every team. The orange comparison uses the same geometry.

## Fit and checks

Head extents in studs from the shaft top, including the socket. The directions below use Roblox axes after the standard FBX conversion.

| Direction | Standard orange | Core Breaker | Relative |
|---|---:|---:|---:|
| Left and right, each (±X) | 0.9424 | 1.0300 | 109.3% |
| Up (+Y) | 1.2531 | 1.4234 | 113.6% |
| Down (−Y) | 1.3000 | 1.3345 | 102.7% |
| Face (−Z) | 1.5700 | 1.6250 | 103.5% |
| Back (+Z) | 1.4600 | 1.6750 | 114.7% |

The 5.6-stud shaft, ribbed grip, pommel, collars and attachment positions come from `hammer.build()`. ShaftCore is centred at the origin. Attach_Grip is at Y −1.2, Attach_Handle_Butt at −2.8 and Attach_Head_Impact at (0, 2.8, −1.8). HeadShell keeps the standard lower edge at Y 2.0424, giving the same upper and lower fist positions of 1.6924 and −2.1000.

Blender 5.3.1 measured 3,360 triangles on the standard hammer and 4,980 on Core Breaker, below the 5,040 limit. Checks passed for identity transforms, closed meshes, consistent winding, nonzero triangle areas and separation between shell pieces. FBX reimport preserved names, materials, triangle counts, bounds, pivots and all three attachments.

In the 16:9 Blender preview with the 70° vertical field of view and idle pose, the head starts at 69.6% of screen width. The gloves use their Blender grip openings and the game's wrist rolls. The preview omits sway and uses the Foundry scene for context.

## Integration pending

The server's current paint table needs the entries above for the new prefix. Keep ShaftCore, HeadShell and FaceGlow as the orientation references and preserve the team colours when dressing the skin. Upload, the day-seven-only grant, shop exclusion and Studio checks remain outside this art handoff.

Rebuild with `blender --background --factory-startup --python art/scripts/hammer_core_breaker.py`. The saved scene contains the prop, markers, camera and lights. The script adds the stadium backdrop and comparison models only for rendering.
