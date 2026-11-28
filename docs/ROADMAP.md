# Roadmap

Tasks in order. Each task = one small, testable change, reviewed by Ashenfor, then one commit.
Technical notes are suggestions from the prototype phase, not orders: adapt if something better fits.

## Day 1 — Nov 26: set-up

- [x] **Git + GitHub**: `git init`, first commit of the prototype as-is ("Prototype: lake, reflection, Shift flip"), create the public repo with `gh repo create --public --source . --push` (Ashenfor logs in first with `gh auth login`). *Done as a private repo `Ashenfor/reflet`: make it public before submitting.*
- [x] **Fix the two GDScript warnings** in `main.gd`: local variables `basis` (in `_update_camera`) and `scale` (in `_build_decor`) shadow `Node3D` properties → rename them.
- [x] **In-game text in English**: title, controls hint, captions ("de l'autre côté du reflet" → e.g. "the other side of the reflection", "la surface" → "the surface"). Ashenfor validates the wording.

## Day 2 — Nov 27: flames, boat, scenery

- [x] **Stray lines in the scenery**: thin lines at the top edge of the silhouette quads. Likely cause: textures repeat, so linear filtering samples the opposite edge. Fix: `texture_repeat = false` on the silhouette materials (`_silhouette_mat` in `main.gd`); check mountains, treelines and reeds.
- [x] **Player flame (teal)**: replace the cloaked passenger (`Corps`, `Tete` nodes inside `boat.glb`) with a flame: small `GPUParticles3D` (upward, additive, short lifetime) + a glow quad + a teal `OmniLight3D`. Same flame in both worlds.
- [x] **Boat aura**: no oars. A soft pink energy glow around the hull (particles or an additive shell), stronger when the boat moves.
- [x] **Rynka's flame (pink, cyan sparks)**: on the boat, visible only in the reflection. On the surface, only her reflection shows in the water next to the boat (hint: a node visible only to the mirror camera via a render layer excluded from the main camera's `cull_mask`).
- [x] **Reeds that bend**: reeds no longer block the boat. Vertex shader pushing the top of each reed away from the boat (uniform `boat_pos` updated every frame), plus a gentle sway. Only a few dense reed beds stay as obstacles. A ripple when the boat goes through.
- [x] **Bigger lake**: room for 5 places (scenery rings further out, `BOAT_LIMIT` raised).
- [ ] **Visible zone limits (later)**: mark where the boat cannot go any further (today they are invisible walls), and have Rynka comment when the boat reaches a limit ("we cannot go further" — line written by Ashenfor).
- [ ] **Art direction pass (to discuss with Ashenfor)**: the boat looks too simple, and the scenery could be more stylised, in line with the new flame (clean shapes, flat colour bands, soft but not cartoonish).

## Day 3 — Nov 28: game loop, memories 1-3

- [x] **Data files**: `data/places.json` (position, fragment side, scene image, puzzle setup) and `data/dialogue.json` (keys + placeholder lines for Ashenfor).
- [x] **Dialogue box**: bottom of the screen, fades in/out, one line at a time, Rynka's lines only in the reflection.
- [x] **Fragments**: glowing object, picked up by proximity, carried across a Shift, dropped by proximity at its place.
- [x] **Spectral scene** (placeholder silhouettes until Ashenfor's images): when a fragment is dropped, the camera settles, a silhouette image appears with a "ghost" shader (shimmer, glowing edges, particles, silver, no colour) + its line. It stays at the place on the surface, and as still silhouettes in the reflection.
- [x] **One-side obstacles**: blockers that exist only on one side (dense reeds, a fallen bridge, a wall of fog) for the puzzles of memories 2 and 3. *Done as a river whose current reverses in the reflection, with a waterfall that only blocks on the surface; any LakeProp can also block on one side only.*
- [x] **Level design**: one big open lake. Memories open in order; after each one, Rynka's fox spirit leaps toward the next place. Memory 2 in a pitch-dark cave (its own area, the lake hidden), the music box laid on an islet. Memory 3: a great tree that rises from the lake, inside two rings of one-side obstacles.
- [x] **Memories 1, 2, 3** built from `DESIGN.md`, with placeholder images until Ashenfor's art is ready.

## Day 4 — Nov 29: fog, last day, endings

- [x] **Memory 4 (fog)**: Shift disabled (or the trail is lost), follow Rynka's reflection in the water. Then the reveal: every spectral scene gets its colours (teal + pink).
- [x] **Memory 5 (last day)**: alternating one-side passages with Rynka, the final question, two choices.
- [x] **Endings**: "Yes" → the flame leaves the boat, dawn palette, credits. "Not yet" → free roam continues.
- [ ] **The 3 spirits who refused**: placed on the lake, reflection only, one or two lines each.

## Day 5 — Nov 30: music, dialogue, polish

- [ ] **Music layers**: plug Ashenfor's stems into `music.gd` (one layer added per completed memory).
- [ ] **Dialogue**: Ashenfor's final lines in `data/dialogue.json`.
- [ ] **Title screen and credits**, final English title.
- [ ] **Performance pass**: lower volumetric fog / reflection resolution if needed.
- [ ] Full playthrough: the game must be finishable tonight.

## Day 6 — Dec 1: ship it (before 22:37 Paris time)

- [ ] Export Windows + Linux (and Web if the effects survive the Compatibility renderer).
- [ ] Upload to itch.io and **submit to the Game Off 2026 jam page** (pushing to GitHub alone does not submit).
- [ ] Final push to GitHub, README updated with the itch.io link.
