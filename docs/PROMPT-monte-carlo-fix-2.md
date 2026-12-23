# Astra fix pass 2: Col de Turini (for the Codex chat that built the map)

```text
GOAL
Your last pass on MC2 COL DE TURINI worked. Measured independently: no road bump over 3 cm (it was 297
places), every drop over 2 m has a barrier, the driven line never grips worse than beside it, and the
frame went from 18.4 to 12.2 ms (54 to 82 fps). Keep all of that. This pass fixes what is still wrong
beside the road and in the look. Stay on MC2; do not start scenery on other sections. Stop when MC2 is
ready for me to drive.

START FROM
Branch monte-pass2-test (8caaf11), worktree /Users/sgyzrbl/rally-monte-test3. It is your 12d6e80 merged
with the current game: my Xbox pad, the map picker with live section switching, close fog on [F], and
the road reset. Make branch astra/monte-carlo-3 from it in a new worktree. Leave the existing worktrees
as they are, do not push, and do not change the pad, the map picker, close_fog.gd, road_reset.gd or the
pace notes. Follow CLAUDE.md. The earlier prompts still apply except where this one changes them.
Before and after pictures: /Users/sgyzrbl/rally-mc-diagnosis-2026-12-22/pass2/

WHAT IS STILL WRONG, in the order to fix it
1. GRIP BESIDE THE ROAD. The verge has a fixed grip of 0.80 in every weather. At weather 0.75 it beats
   the middle of the road on 88% of the stage and the cleaned tracks on 84%; at 1.0 on all of it. So
   cutting onto the snow is faster than driving the road. Done: the verge follows the weather like the
   road does, and at every weather setting it grips less than the road beside it. In the dry it stays
   about as it is now.

2. STEEP BANKS. 72% of the stage still has over 1 m of height change within 1 m, 4 to 8 m past the edge.
   Worst: km 1.325 (5.9 m), 1.528 R and 1.678 R (5.6 m), 0.930 L (3.7 m), and nearly all of km 1.28 to
   1.72. They passed because every slope over about 28% was given a rock texture and your checker skips
   rock. A texture does not make a cliff right.
   - Give the ground between the road and the hillside a believable shape: graded earth or snow banks
     wherever there is room, a real rock cut or a retaining wall only where the slope is truly steep
     (above about 45 degrees) and imagery or the survey supports it.
   - Between the stacked legs of km 1.28 to 1.72, use terraces and dry-stone walls, as on the real road.
   - Rock and wall faces are their own shaped meshes, not stretched ground triangles.
   - Change the checker: steep ground counts as covered only by a wall or rock MESH, never by a texture.
     It must fail on the current build before you fix it.

3. ROCK. The most visible flaw. One flat orange-tan texture on every bank, ending in saw-tooth triangle
   edges against the snow. Done: grey limestone with natural variation, layers and cracks, darker when
   wet, snow lying on ledges; the change from rock to snow, grass or scree follows a soft, broken edge
   made in the texture, never the triangle edges; no repeat visible from the driver's seat.

4. SNOW BESIDE THE ROAD. A dark brown strip of constant width runs along both edges and stays brown when
   the road is snowed over, and the snow beside the road ignores the weather setting. Done: verge and
   banks follow the same weather as the road, with a ploughed snow edge, dirt and grass showing through
   unevenly, and no strip of constant width.

5. SHADE. Trees, terrain and barriers cast no shadow, so everything looks flat and pasted on. Bring depth
   back cheaply: forest and terrain shade baked into the ground for the sun's position, soft contact
   shade under trees, walls, rails and houses, and simple stand-in shapes for the few live shadows close
   to the car. It must stay right when I change the time of day, or fade to neutral shade.
   Live shadows still cost 1.6 ms: find what is casting them and remove what cannot be seen.

6. DISTANCE. The far hills are grey, faceted and nearly treeless, and the view from km 4.0 is plainer
   than before. Done: the painted backdrop shows forest, rock, snow lines, valleys and haze from the
   real terrain, and the near hills carry forest in their picture. No facets, no visible seam.

7. MISSING SCENERY. 13 of 32 buildings and all spectators were removed. Put the buildings back where the
   data has them, on stepped bases that meet the slope; if one cannot be placed, say which and why. Put
   cut-out spectators in small groups at the col, the village and the hairpins, behind the barriers and
   never on the road.

8. SMALLER THINGS. Road cracks and patches repeat every 6 m. Some tree cards are thin slivers edge-on, and
   11 reach over the asphalt. Three building walls float (up to 0.76 m). At km 3.17 left the barrier let
   the car through in 2 of 80 ram tests. The driven line jumps sideways up to 1.37 m within 1 m at the col.

The rule for the look has not changed: less geometry, more detail, and the detail comes from pictures.

BUDGET
MC2 is now 12.2 ms at km 0.22 to 0.70, fullscreen 2880x1800. You may spend up to 2 ms more on the look
(14.2 ms at most), measured the same way, on a cool, plugged-in Mac with no other game open. Also measure
the col and km 1.28 to 1.72, which have not been measured yet. Report the cost of each item above.

PROVE IT
- Every check from the last pass still passes, plus the changed bank check and a new one comparing verge
  and road grip at weather 0, 0.25, 0.48, 0.75 and 1.
- Pictures from the same spots as in pass2/, at weather 0.48 and 0.75, and one in the evening. Look at
  each one critically, next to a real photo of the Turini, and fix what looks wrong before you stop.
- Drive the whole stage with the script: no false resets, no contact with scenery.

WHEN YOU STOP, GIVE ME
The command to play it, one table of checks, the before/after pictures, the cost of each item, and an
honest list of what still looks weak. Commit locally.
```
