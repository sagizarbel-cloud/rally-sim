# Monte Carlo: greener, fuller, closer to the real place

sagi drove 4561e55 with the new car on 2026-12-29. Their words: "i want astra to look again on google
maps, arial photos, street view maps, races videos etc.. and make the map more appealing- better
greenery, foliage that is not only trees, fill out bear regions, make the map less brown and more
green brown tones".

Finish and commit the notes-5 work first. This list is about looks only: road shape, grip, walls,
barriers and resets must not change.

## 1. Look before you build
For each section pick at least six points along the road: the start, the finish, the emptiest
stretch, a village or farm, a hairpin and a viewpoint. For each point look at:
- aerial photos (IGN Géoportail / BD ORTHO, Google Maps satellite)
- Street View at the same spot, facing both ways
- rally video of the same road. MC1-4: "Rallye Monte Carlo 2012 RZ14 Moulinet - La Bollène"
  (youtube.com/watch?v=s3yhw1X7ObE) and "WRC3 La Bollène Vésubie onboard"
  (youtube.com/watch?v=a6_XJEjMCwg). MC5-9: search for onboards of Sisteron - Thoard and
  Thoard - Sisteron.

Write `monte_carlo_brief/references.md`: section, km, what is really there on the left and right
(trees, shrubs, grass, field, rock, buildings, colours), the link, and what our map shows there now.
If a source won't open for you, say so there and use another. Don't describe a place you couldn't see.

Google pictures and video frames are for looking only. Don't copy them into textures. IGN's aerial
photos are open data and may be used, with the credit IGN asks for. Generated textures are fine.

## 2. What grows there
From local sources; correct it with what you see in the photos.
- **MC1-4, La Bollène - Turini - Moulinet:** the valley's private woods are two thirds broadleaf
  (hop hornbeam, sweet chestnut, downy oak) and a quarter conifer (Scots pine, fir, spruce, larch).
  Fir and spruce belong near the Turini, broadleaf and pine lower down. Old terraces are being
  taken over by oak and pine.
- **MC5-9, Sisteron - Fontbelle - Thoard:** downy oak scrub and loose oak woods with some Scots
  pine on the slopes, black pine plantations around the Col de Fontbelle, beech on shaded north
  slopes above. The Duyes valley floor has meadows, cereal fields, hedges, big old oaks along the
  road, lone fruit trees and poplars by the streams. Lavender rows and sheep pasture on the slopes.
  Earth is red and yellow marl with sandstone.

## 3. What to change
1. **Colour.** Replace the overall brown with green and brown together: green winter cereals and
   meadows, olive scrub, dark green pine, grey-green lavender, straw-coloured grass, russet oak
   leaves and bare earth in patches. Colour follows what grows there, height and which way the slope
   faces. Don't put one green tint over everything. Snow and frost stay where they are.
2. **Plants that are not trees.** Add bushes, evergreen and bare shrubs, brambles, dry grass tufts,
   ferns and dead leaves at the wood edge, ivy and moss on walls, hedges along fields and lavender
   rows. Put most of them within 15 m of the road, where the driver sees them.
3. **Fill the bare areas.** MC6 and MC7 first, then every place in your notes where the photo is
   covered and our map is empty. Break up hillsides with woods, scrub, field edges, hedges, terraces
   and tracks where the photos show them. Where the real place is open, keep it open and give it
   real ground cover.
4. **Wood edges.** Real woods thin out through tall shrubs into grass. Remove hard lines between
   trees and ground, including the straight cut at MC9 7.54.

## 4. Limits
- Less geometry, more detail: flat picture cards, strips and ground textures, with shade painted in,
  as in Colin McRae Rally 2 and Richard Burns Rally. Group plants per ground chunk.
- See-through cards that overlap are the main cost risk, because frame time here goes mostly per
  pixel. Use cut-out edges, not soft transparency, and keep cards tight around the picture.
- 14.2 ms at 2880x1800 in the slowest stretch of every section. No lower resolution, and no effect
  turned down to pass. Measure one section before and after adding plants, before doing the other eight.
- No plant on the road, inside a barrier or hiding the next corner. Bushes don't stop the car.
- Placement is seeded and doesn't depend on load order.

## 5. How to work
- Do MC6 completely first, with before and after pictures from the same cameras at your reference
  points and its frame time. Then the other eight. Commit after each section.
- At the end: drive all nine from start to finish, retime them, and list per section what still
  differs from the photos.
- Same folder and rules as notes-5.
