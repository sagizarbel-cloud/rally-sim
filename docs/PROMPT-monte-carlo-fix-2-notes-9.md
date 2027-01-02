# Monte Carlo: open views back, greener grass

From an independent test of 842d1df on 2026-12-30. L/R = side of the road in driving direction,
numbers = km.

## Where you may work

Work only in your rally project folders: your worktree `rally-monte-carlo-3` and the `rally-sim`
repository it belongs to, plus your own temporary files in /tmp. Do not list, read or search the home
folder or any other project folder, and never ask for access to one.

## What is good now, keep it

- No falls at the old gaps: 52 of 65 cars held (16 before), none fell more than 1 m.
- The extra barrier costs no measurable speed. No speed work in this round.
- No wall over 2.5 m, darker and more natural bushes, moss on the MC3 walls.

## 1. Grass color: halfway back to green

This one is on my list, not your work: notes 8 asked for too much brown. The grass went from lime green
to mustard, worst on MC6 4.20 and 1.62 and MC5 1.95 and 7.12, also on MC7 and MC9. The user wants green
brown tones with less brown. Aim halfway between a6154d8 and 842d1df: muted olive green as the main
color, straw only in patches. Compare the same views of all three versions side by side. The moss at MC3 0.90 R is a
little too bright.

## 2. Barriers that close open views

Barrier grew from 47.6 to 55.4 km of road edge. Most of the new part stands on MC5, MC6, MC7 and MC9
where the ground falls 4 to 8 m within 30 m. Meadow roads that had a free view now have a rail with a
wire fence above it along one side, for example MC6 3.76 and 4.20, MC7 1.05, 5.90 and 6.80, MC5 1.95,
MC9 6.75 and 7.10. That changes the character of these roads.

1. Take the wire fence off the rail on these slopes first. It blocks the view and holds no car.
2. Where the test cars stay safe, replace full rail with something low and open that fits the place in
   your photos: marker posts, low stones, a low wall. Start with the longest pieces:
   MC7 5.81-6.18 L, MC6 4.14-4.40 R, MC7 6.74-6.97 R, MC6 4.96-5.20 R, MC7 1.00-1.21 R,
   MC5 2.37-2.54 R, MC6 2.73-2.87 R, MC5 1.30-1.44 R, MC5 1.91-2.04 L, MC9 7.92-8.06 R.
3. Remove barrier where the ground falls less than 2 m within 30 m, unless a wall, a house or a known
   accident spot needs it. That is about 3 km in all. Longest pieces: MC3 0.87-0.97 L,
   MC4 1.39-1.47 L and 1.73-1.79 R, MC3 4.97-5.02 L, MC8 0.70-0.74 L. Keep MC9 4.04-4.10 R.
4. MC4 2.27 now has rail on both sides. Open one side if it is safe.

**Safety comes first.** A slope that looks gentle can still be deadly: at MC6 4.55 R cars fell 9.5 m
without the rail. Fire cars at every piece you change, before and after. Goal: no fall over 1 m. If a
low version fails, put the rail back, without the wire fence.

## 3. Smaller points

- MC4 1.42 L: tall bare stone, and the plants on its ledge disappeared. Bring them back, add moss.
- Your barrier test holds fewer cars than before on MC4 (68 of 80, was 78) and MC9 (63, was 73). They
  mostly bounce off and leave on the other side without falling. The launch points moved with the
  barrier, so check first whether anything really got worse, and only then fix it.

## 4. Added after the last tests of 842d1df

- Check these spots for falls. One car of five fell at each: MC2 3.21 R (30 m/s at 45 degrees, 2.4 m
  down), MC8 1.49 R (30 m/s at 45 degrees, 2.1 m down), MC8 0.17 R (40 m/s at 30 degrees, about 2 m
  down after a bounce, and all five cars get out there).
- Five plants still stand on the road side of a barrier, all on MC3 (3.06, 3.07, 4.96).
- Plants still block the view 25 m ahead at 8 points: 7 on MC7, 1 on MC5.

## When you finish

Commit after each fix. Resolution, effects, car physics and road grip stay unchanged. End with
"notes 9 finished", the barrier length per section, the crash results for every changed piece, and the
same views before and after.
