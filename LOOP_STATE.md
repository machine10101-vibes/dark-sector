LOOP STATE
==========
Build: Godot 4.7.2 stable, GL Compatibility
Slice just completed: Inertial ship handling and combat presentation across fleet combat, duels and Gauntlet
Player-visible what works now:
- Standard flight reaches 166 m/s with a mass-dependent turn ramp and counter-thrust. The cruise drive retains its 3.2x multiplier. Combat uses a lower adaptive camera, projected hull and screen meters, tracked Arc flashes, missile trails, hull fires, staged explosions, and engine and weapon audio.
- Wing orders (L T Y U R) run fighters, pickets, mauls and menders from a strip that is the same in the helm and in combat. Boats rearm and relaunch by themselves. Orders, posts and torpedo counts survive a save.
- The helm has a brake (X), bow track (V), cruise drive (Z), course autopilot (G) and a power bus (7 8 9 0). Dossier moved from D to I, because D also yaws.
- Two more batteries: Seeker (5) and Flak (6). A full Arc ionises. Hulls can carry screens; the stock keels do not, and the stock guns are still 5/4/9.
- The Red Keel flies reavers, mites and brood barges. They answer in the campaign once the skiffs are dead, and fill the five waves of the Gauntlet on the title page. The gauntlet never touches a save.
- Flight has bloom, hexagon screens, smooth shock fronts, drive and missile wakes, dust at speed, and a small camera knock near a blast. Bloom is off on touch devices.
- Quick duel starts a separate fight against Violet Fang. Rematch or leave without changing the campaign save. Combat [C] on a campaign helm opens the same controls and adaptive camera. The four batteries are Pivot, Broadside, Starfall, and Arc. The two missile patterns resolve in world coordinates with travel time and splash damage. Aegis blocks frontal fire; Boost moves along the chosen course. Shields, missiles, cooldowns and damage survive a campaign save. The stock guns remain 5/4/9.
- The title shows the three keels moored on the near face of Hollow Latch. The colored rings and their lamps stay off that page, and the hulls do not drift or circle. New game picks exactly one keel: Vesper Needle, Anvil Barn, or Kestrel Beak, each shown with its yard piece. Continue log opens the same yard on the saved keel. Fleet register shows all three keels, five individual local ships and seven hangar craft in two views. Next hull cycles through skiffs and cutters. Their agent IDs preserve the same art on wrecks. The eight yard and fabricator parts attach to 3D hulls in flight.
- Hollow Latch is a three-ring station with a central traffic tower. The docks display installed upgrades. Planets have shaded spherical surfaces; Mire has an orbiting moon and Vellum has tilted rings. Six asteroid surfaces carry removable ore clusters. The bay and homestead display the corresponding goods and upgrades.
- Ashen Reach is one 3D system: Ash Lamp, Cinder, Mire, Vellum, the Slat, Hollow Latch, a Vellum Compact patrol, and a Red Keel pack. Green, amber, and dark rule layers share a flight plane.
- Helm is inertial: thrust, retro, strafe, independent yaw. The bottom instrument row is a ship-status dial (hull arc, power arc, speed), circular module slots, an inventory grid, and a sensor radar. Tab or a radar blip locks a contact; the lock line reads range, gun solution, and the target's hull. Hits show a rising damage number and corner brackets. Options toggles Classic (backtick cycles orbit, chase and tactical) and Free orbit (drag to turn and tilt). Middle-drag rotates the camera. The wheel and Zoom out pull back from the hull until the belts read as a sector.
- Reach chart, from the title menu, signs in the guild account and can change that email and password. Its tiled map adds, revises, moves, duplicates, and removes worlds, regions, deposits and NPCs. A position can be typed or dragged, and a pale ring shows the unsaved edit. Save * means the inspector still differs from the chart. Near the selection, ordinary deposits outside that neighbourhood drop off the map. The list leads with chart marks, pages the rest, and can show only chart marks or only removed ones. Surface, moon, and rings sit beside the radius. Undo puts back the last edit. The Latch follows its anchor world. The chart is applied to a new keel and to a loaded log.
- A survey probe writes a layered dossier. A harvest drone returns ore and depletes the deposit. Barn can send a salvage tender; Beak can send a fighter and an away shuttle that marks Hollow Latch surveyed.
- The yard module bolts once, changes the hull, and changes mass, power, cargo, or the gun. Spare power can reject a module. The keel warns when the frame is over mass.
- Skiffs and the player share one hull path. Wrecks keep the dead agent id. A green-lane shot or a protected harvest writes heat and faction memory.
- Hold, Esc, F5, and F9 write and read the log: ship layout, craft, crew, claim homestead, heat, quest flags, galaxy seed, zoom. Continue log opens the hangar first: the saved keel turns in front of Hollow Latch, the list sits on the right, and Launch returns to the helm. Commissioning another class parks the current keel in the same log.
- The three origin quests advance from play. The Long Errand pays with an Errand mark off Cinder and a wider Compact patrol. A Hold Worth Landing posts one cutter to Hollow Latch and plants a Charter buoy. Beak and Charter tightens the Compact cordon after a walk of the Latch and a live crossing of the Slat. A pathfinder does not paint over a quest beacon.
- Hollow Latch takes a Claim Core printed from two cinder-ore and planted inside the pocket. An ash dome, one ember-kale sowing (cinder-heat), one ash hen that dies if unfed, and a stake turret bought with keel salvage. A Red Keel on an undefended stake cracks the core and freezes the dome, crop, and hen without deleting the ship. Replanting wakes the same stake.
- Every keel mounts a plasma gatherer. Left-click looks at almost anything: a rock, torn plate, a world, a ship, your keel, Ash Lamp, or the Latch mark. A gold ring sits on it. Right-click uses it. Ore, torn plate, and abandoned hulls inside beam range take the plasma column until the node is a husk, the hold is full, or the keel slips out of range. Right-click empty dark stows the beam. A world sends a probe, or a harvest drone once the dossier is sealed. A battle wreck sends a tender when the keel has one. Your keel opens the bay. The Latch mark opens the homestead. Guns stay on Space.
- Ore is cluttered through the Reach, including around Hollow Latch, not only in the named belts. Rust Arc (iron), Pale Shelf (aluminum), Copper Vein, and King's Drift (gold) are still the dense arcs, and each holds large asteroids. Meteors are dark regolith; iron, aluminum, copper, and gold sit on the stone as nodules, seams, and exposed faces, and some rocks carry much more ore than others, sometimes two metals. The old barren Slat polygons are gone. Keel Grave and Quiet Debris are torn-plate fields, and more plate drifts with the rocks. Five abandoned hulls drift in the dark. A kill throws extra battle plate around the wreck; the tender's one keel-salvage is unchanged.
- The bay fabricator spends that ore. Coil Cannon, Ion Booster, and Plated Armor bolt onto Weapon, Drive, and Plate hardpoints, change the silhouette, and stay on. Reactor spare can refuse a drawing. Depleted seams and battle debris survive the log.
- Hollow Latch buys raw ore, synthetics, ember kale, and lamp lichen for scrip. The purse is not cargo. Outside the pocket the chandlery will not deal. A sale drops that good by up to 3 scrip and lifts the next good on the board by 1. The moved board survives the log.
- A Signal Vane bolts to a free Utility hardpoint from 1 copper and 1 aluminum. It adds sensor range and does not change the gun or the silhouette.
- The lee of the ash dome is ash-shade. Lamp lichen grows there while ember kale still wants cinder-heat. A lamp moth eats the lichen and dies if unfed. A freeze pauses her. The Shade Charter pays 40 scrip and a Moth roost once a live stake, a sowing, and a feeding are done. A Lamp cache of three lichen hangs off the Latch.
- The quest card names the current step and the payoff. A cut names the units left, and a fat rock reads as a rich seam. The homestead names the seconds until a crop is ready and until a hen or a moth starves, and the hen warns once before she dies. The hangar row names the parts bolted to each keel.
- A sealed dossier posts 15 scrip once. Compact heat cools outside the green lane, and Red Keel heat cools outside the amber. The stake turret names the hull it fires on. A prospector on a rich seam brings two units. The chandlery line names the quotes that moved.
- The kiln under the dome is kiln-glass. Glasswheat grows there. A cinder newt eats it. The Glass Tithe pays 28 scrip and a Glass mark after that wheat is sold at the Latch. A lamp ward, bought with lichen, slows a core crack. A Hold Net on a free Utility hardpoint adds 24 cargo and does not change the gun.
- A damaged live core takes one alloy billet and comes back 30 integrity. A frozen core does not. The turret line names its recharge. Stripping a wreck posts 6 scrip. A finished charter stays in the kept purse on the quest log.
- The keel rolls into yaw and strafe. The plume spools up and fades. Retro kills sideways drift while it backs the nose. A shot flashes the muzzle and kicks the hull. A moving lock draws a lead cross, and the helm names that lead. Hostile ships weave inside gun range. Tracers have a soft tail and a hard head. Gun damage is unchanged.
- Hollow Latch and the Spindle stay in motion: three latch rings spin, lamps blink, a crane and a pod move, and the city ring, inner ring, windows, and tram move. Every hull breathes, shows running lights, and idles a nozzle glow. Masts and guns shift. The lead Red Keel skiff and the lead Compact cutter wear a slow halo. A hit scorches the hull in patches that spread as integrity falls, and the flash, spark streaks, and rising number scale with the share of hull that shot took. A kill is a ragged fireball in the weapon's color, a broken shock, smoke, cinders, short sparks, and plate that trails fire. The muzzle flash matches the weapon. A lance stays a needle, a coil jitters, and a Red Keel shot is a fat bolt. Pulse, coil, lance, sponson, fighter, raider, patrol, and stake shots read as different bolts. Gun damage is unchanged.
- An overloaded keel thrusts slower. The yard names hull, cargo, or sensor when those change. Dark cools a slate at 3 a second; the Latch stays at 2, and the heat card names the rate. A gun solution names how many shots drop the locked hull. Tab names which contact this is. Chandlery quotes ease one point toward the old price every 8 seconds inside the Latch. A planetary seam with five or more left gives the drone two crates and still one heat line. A prospector that only has room for one cut keeps that cut. Recalling a craft names the errand. Feeding a hen, moth, or newt who has been hungry less than 8 seconds still feeds her and says she was not hungry yet. A pathfinder still reports a rock when a charter mark owns the chart, and does not paint over that mark.
- Inside Hollow Latch, a pardon clears one slate at 3 scrip a point. Memory stays. The seed vault holds ember kale through a freeze. Killing a Red Keel skiff posts 4 scrip. The Ash Bond pays 36 scrip and a Bond mark after a ward, a turret, and one patch. A Bond Plate on a free Utility hardpoint adds 40 hull and does not change the gun.
- The refinery pours alloy billet (iron and aluminum), circuit lace (copper and gold), and hull resin (wreck plate and aluminum). A pour takes time, one job runs at a time, and a half-finished pour survives the log.
- Shard Lance and Composite Belt are the synthetic weapon and armor. They take the same hardpoints as the raw parts and do not come off.
- The boat yard lays a Pathfinder (exploration ship) and a Prospector (belt drone). The pathfinder seals an open dossier or marks the richest rock. The prospector cuts one unit off a meteor in range and brings it home. A full rack refuses another hull. A lost boat can be rebuilt onto the same rack.
- A hit that takes at least 6 hull shears the heaviest live module, then the keel holds for 8 seconds before another shear. The part stays bolted and its effects go dark, including a weapon bonus. The hull gun numbers are unchanged. The module ring reads OFF, and the bay reseats each sheared part for 4 scrip. A sheared keel survives the log.
- A Vellum Compact cutter in the green lane hails. Heave to (4) stops the keel, drops 8 heat, and keeps the guns cold for six seconds. Pay the fine (5) at 3 scrip a heat point, at least 12, and the slate clears. Refuse (6), or fire while the hail is open, and the cutters shoot. The helm readout is back on the flight view.
- The windward face of the ash dome is rime-cold. Rime reed grows there. A rime hare eats the reed and dies if unfed. A freeze pauses her. The Rime Tally pays 32 scrip and a Rime mark after that reed is sold at the Latch. The homestead board names each climate, the crop timer, and each animal's hunger. The helm log keeps the two newest lines, and it sits below the flight readout.
- The holds are deeper. Needle carries 40, Beak 72, and Barn 140. The cargo blister adds 72 and the Hold Net adds 24. The helm inventory names the hold as used over capacity. Gun damage is unchanged.
- A phone shows a touch helm: a stick for thrust, retro, and yaw, plus Strafe, Gun, Use, Probe, Drone, Boat, and Zoom. A drag orbits the camera, and a tap inspects. Full screen sits on the title, the helm, and the pause card.
- The helm, menus, and sheets use a cyan glass theme: thin cyan borders, dark translucent panels, and pale cyan type. The ship dial, module rings, and sensor radar use that same cyan. Faction colors on the radar and the rule-layer rings stay as they were.
- Hollow Latch posts one generated contract at a time. Quests shows the board above the charter list: a scan of an ore belt (left-click the rocks, 18 scrip), a burn of 2 Red Keel hulls (22 scrip), or a haul of 3 iron, aluminum, copper, or gold (16 scrip, the ore leaves the hold). Take it and turn it in inside the Latch. Leave it and the board posts the next one. The offer is seeded, an open contract survives the log, and a contract mark does not paint over a quest beacon. The helm names the open count. Gun damage is unchanged.
What is next (ordered):
1. Keep the previous slices working. Gun damage is unchanged.
2. No new star system until this stake's climates and the Latch contract board stay playable.
Blocked by:
- Nothing in this repo blocks the next slice. Multiplayer is not required; heat, wrecks, and claim ownership already use agent ids.
Open design decisions (max 5):
- Planets stay on fixed positions until a later slice adds orbits.
- Wreck loot from the tender is still one keel-salvage plus at most one cargo unit. Plasma plate around a fresh wreck is extra, and it does not spend wreck rights.
- Fabricated parts do not come off. The gatherer is on every playable keel, including the Beak, which still has no harvest drone. The chandlery buys only inside Hollow Latch. The bay runs one pour, weapon, or boat at a time.
- Ember kale matches Hollow Latch cinder-heat. Lamp lichen matches the ash-shade lee. Glasswheat matches the kiln. Rime reed matches the windward rime-cold face. Each crop has one animal. Hunger kills them. A freeze pauses them and does not kill them.
- Core crack is a living Red Keel inside the stake radius while the turret is down, or sitting on the stake even if the turret is up. Replant uses a new core and the same dome.
Files touched:
- project.godot
- icon.svg
- README.md
- PLAYTEST.md
- LOOP_STATE.md
- CONTINUE_PROTOCOL.md
- DARK_SECTOR_ONLINE_GDD.md
- DARK_SECTOR_ONLINE_MASTER_PROMPT.md
- data/ships.json
- data/modules.json
- data/craft.json
- data/system.json
- data/factions.json
- data/quests.json
- data/claim.json
- data/harvest.json
- export_presets.cfg
- tools/export_web.sh
- scripts/game.gd
- scripts/main.gd
- scripts/serde.gd
- scenes/main.tscn
- ships/silhouette.gd
- modules/fit.gd
- craft/orders.gd
- world/sector_sim.gd
- world/sector_view.gd
- factions/heat.gd
- quests/log.gd
- quests/contracts.gd
- claims/pocket.gd
- net/ownership.gd
- ui/theme_kit.gd
- ui/menu.gd
- ui/hud.gd
- audio/tones.gd
- tests/slice1_sim.gd
- tests/slice5_claim.gd
- tests/slice_harvest.gd
- tests/origin_quests.gd
- tests/latch_contract.gd
- world/plasma_harvest.gd
- world/body_render.gd
