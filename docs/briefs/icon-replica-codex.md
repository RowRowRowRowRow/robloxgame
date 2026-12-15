# Codex: replicate the ForgeGUI icon style (5 test icons)

Rowan likes the four ForgeGUI icons in art/ui/icons/src/ (core, swing, parry, blink; preview: art/ui/icons/preview.jpg, attached). ForgeGUI is out of credits. Make 5 NEW icons in the same style, without ForgeGUI, so we can see whether we can produce the rest of the set ourselves. Claude is doing the same 5 in parallel, separately; this is a comparison.

Icons (same list for both):
1. dash - two thick forward chevrons (>>) slanted italic, three speed lines trailing; warm white chevrons, electric blue lines.
2. lock - chunky closed padlock, keyhole, thick shackle; warm white body, steel shackle.
3. coin - thick gold coin slightly tilted, embossed hexagon energy-core emblem, rim highlight. No letters.
4. goal - round segmented gold energy ring seen front-on with a radial burst inside, bold electric-blue downward chevron above it.
5. win - chunky two-handled gold trophy with a small hexagon emblem, short stepped gunmetal base.

Style to match (study the reference PNGs closely):
- Thick deep-navy outline (#151B25) around the whole silhouette, plus inner navy lines between parts.
- Flat cel shading: each surface has a base colour, a darker shade on the lower-right and a lighter band/highlight on the upper-left; one glossy white highlight blob on round/glassy parts. Light from top-left.
- Chunky, slightly oversized, bevelled shapes (chamfered edges, bolts), playful Roblox feel. No text.
- Palette: warm white #F2EBDD, electric blue #38C8FF, energy orange #FF7138, core gold #FFD23F, acid green #B7FF43, violet #A77BFF, gunmetal #252C38, steel #414B5B, navy #151B25.
- Transparent background, subject centred with even padding, must read at 40 px.

Output: art/ui/icons/replica/codex/<name>.png, 512x512 RGBA, plus any source you used (SVG, script) in the same folder, and art/ui/icons/replica/codex/preview.png showing all 5 at 256, 64 and 40 px on a #252C38 background. Use whatever local method gives the best result (hand-written SVG rasterised by a script, Python/PIL drawing, your own image generation tool if you have one). Do not use ForgeGUI or any paid/online service, and do not touch any file outside art/ui/icons/replica/codex/. Do not commit.
Finish with a short report: method, files, and which icons you think fall short.
