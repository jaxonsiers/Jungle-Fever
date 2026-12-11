# Jungle Fever Level 1 – Lion’s Den Design Draft

Lion’s Den is a 3D adventure level. The guardian starts with a feeding bucket and ends up defending the den with a gun that shoots living vines. The first fight introduces the two areas of the den. Then five poachers arrive as backup and start the first round of Endless Defense. Beat them to uncover the Underwater Cave lead or stay at the den and see how many rounds you can survive.

## Story opening

| Beat | What the player does |
| --- | --- |
| Feed the lions | Feed three lions in the front clearing. Give each lion a recognizable appearance or response to the guardian. One poops after feeding, so the guardian goes to the back for a cleanup bag. |
| Look through the peephole | Picking up a bag triggers footsteps on the far side of the wall. The camera switches to the guardian’s view through the peephole, where the player sees three poachers arrive. One kills a lion in a brief silhouette, takes it, and drives away. A torn scrap of paper falls by the outer gate as the vehicle leaves. The other two poachers stay and turn toward the surviving lions. |
| Recover the rusty vine gun | Search the back room and find the gun in the supply cupboard. A short memory shows the guardian putting it there after a poacher dropped it on an earlier hunt. Press **Check** to see a vine uncoil and confirm that the gun works. |
| Protect the surviving lions | Return to the front, fight the two remaining poachers, and close the shelter gate. One of the poachers calls for help over a radio during the fight. |
| Fight the backup | Headlights sweep across the feeding bowls. All five backup poachers arrive at the gate together. Two enter the clearing first and the other three follow. One heads for the shelter latch, giving the player a reason to move and interrupt them. This is **Round 1**. |
| Follow the clue or keep defending | After Round 1, the player can pick up the torn top of the note. It gives little away on its own. Tracks lead toward the den wall, where three carved waves match the Underwater Cave symbol on the world map. Record the route and return to the map, or start the next defense round. |

## The front and back of the den

Use a third-person camera slightly above the guardian’s shoulder. Bring it closer in the back room and pull it in when a wall or low roof would block the view. The peephole uses a fixed first-person camera in the same 3D scene, then returns control to the guardian in the back room.

The **front** starts with the feeding ledge, lion shelter and gate lever, service door, and outer gate. The player learns where the lever is on the way past the bowls. During combat, a visible warning at the shelter shows when a poacher is tampering with the latch.

The **back** holds the cleanup bags, peephole, supply cupboard, and vine gun workbench. The peephole frames the first lion’s feeding spot and the outer gate together. The workbench is available during the break between fights.

After each completed round, roots pull back to open one small section of the front, such as a fern clearing, root bridge, or rock ledge. Each section adds a route, a place to move around a poacher, or a shortcut back to the shelter. Build reusable 3D sections with matching entrances, walkable surfaces, and navigation links for poachers. Keep the active fight close enough to the shelter that the player can respond to a warning.

## Endless rounds and health

Clear every poacher in the round, collect the parts they dropped, explore the new section, and rebuild your vine gun. Start the next round from the back room when you’re ready. Repeat for as long as you survive. **Rounds survived** is the main score, with the best run saved locally.

Each round raises poacher HP. Tougher types have more HP than ordinary poachers in the same round, and later rounds can mix in more of them. Keep simultaneous attackers within a manageable limit and use the new sections to vary where pressure comes from.

For initial playtesting, try 30 HP for a standard poacher in Round 1 and add 6 HP each round. That gives the standard poacher 36 HP in Round 2, 54 in Round 5, and 84 in Round 10. An armored poacher starts at one and a half times that round’s standard HP. Tune those numbers alongside the strength of the parts players find.

A poacher dies when **their** HP reaches zero. The guardian has a separate health bar. If it reaches zero or the shelter is breached, the run ends and the results show the round reached. During the story, retry the first fight or Round 1 from its opening checkpoint. In Endless Defense, keep the best score and any story progress when a run ends.

## Building vine guns

Poachers drop collectible parts. At the workbench, choose one part per slot from the parts you’ve found. Preview the result before equipping it. You can store and reuse parts between rounds.

| Part slot | What changes | Example |
| --- | --- | --- |
| Handle | Shot recovery and how tightly the vines aim together | **Steady Handle** groups the vines more closely. |
| Barrel | The number and spread of vines per shot | **Forked Barrel** fires three vines in a fan. |
| Ammo | Damage per vine or a special effect | **Thornseed Ammo** adds damage to each vine. |

A **Steady Handle + Forked Barrel + Thornseed Ammo** fires three closely grouped, hard-hitting thorn vines. Every build fires vines, including the starter gun. Aim over the guardian’s shoulder. The reticle marks the aim point, and vines travel from the gun through the 3D scene, stopping at walls and rocks. Each vine can hit separately, so a wider build can catch several poachers while a tighter build can land multiple hits on one tough target. Seed ammo sets the vine type, and shots recharge after a short delay.

## Vine finishing animation

When a vine deals the final hit, that vine stays attached, wraps around the poacher, and pulls them into the ground. Anchor the animation to the surface beneath the poacher so it lines up on slopes, ledges, and raised paths. Dirt and leaves scatter, and the collectible part lands on a nearby walkable surface. The poacher stops fighting as soon as their HP hits zero. If several vines hit together, only the one that brought their HP to zero triggers the pull and the drop. Keep the animation brief so the player can move on to the next threat.

## Music and cues

Start with insects, distinct lion sounds, and a warm melody. Let the melody fall quiet when the footsteps begin. Use low percussion during the first fight, a brief pause before the backup headlights appear, and a stronger pulse as the reinforcements enter. Between rounds, bring back a quieter version of the feeding melody as the player collects parts and works at the bench.

Show the current objective, player HP, and remaining poacher count during a fight. Give the footsteps, radio call, and shelter warning captions or visual cues. Support remappable controls and a reduced-motion option for the peephole and vine pull.

## First playable build

1. **Build the two areas and story sequence.** Block out the den with simple 3D geometry in Godot 4. Verify the feeding route, camera clearance around the service door, switch into and out of the peephole view, three original poachers, and two enemies left after the driver exits.
2. **Build combat and the first round.** Add separate guardian and poacher HP, the shelter objective, and the exact five-poacher backup arrival. Check aiming around obstacles and between different heights. Verify that one final vine triggers one pull and one reachable drop, even when several vines hit together.
3. **Add the workbench and round progression.** Store the three part slots in the equipped gun. Use the round number to determine the encounter and a saved layout seed to place each new section. Save between rounds as the player collects parts, changes their build, or records a clue. Test a mixed build, clear more rounds than there are section templates, and reload during a break. Verify that new sections connect cleanly, poachers can navigate across them, the den grows once per clear, and collected parts stay collected.
4. **Connect the ending and polish.** Make the note and wave clue available after Round 1. Use the [illustrated world map](<Jungle Fever - World Map.png>) to highlight the discovered cave route. Test both endings to the session by leaving for the map and by continuing into later rounds. Verify the full opening, shelter warning, and cave clue with audio muted.
