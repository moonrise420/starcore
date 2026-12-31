# Changelog

## 1.0.10
**New**
- Another addon can hold a ship slower than its settings (hook StarCore.SpeedLimit); SpaceGrid's setting "Engines set the speed" uses it.

**Changed**
- "Land here" parks on slopes and bumpy ground too and stays parked; the ship comes to rest before it parks.
- The line about what the weapons aim at comes only in a ship that has weapons.

**Fixed**
- A ship set down by hand on a slope comes to rest instead of creeping along.
- In single player the view turns with the ship you stand in. Standing in a turning ship, the room no longer trembles in the picture.
- On ships made of props you no longer get stuck at a seat or crate, walking against one no longer pushes you off the deck, and walking into one or jumping over it no longer throws the ship off its course.
- On a server with lag, whoever stands or walks on a flying ship no longer slides on the deck, and their view no longer twitches.
- A player with a bad connection stays aboard a fast or climbing SpaceGrid ship. They could fall through the floor, or see the ship from outside for a moment.
- A jump started while the ship is half through a Supergate no longer takes the Supergate along.
- A loose crate on a ship made of props is no longer thrown off the deck when the ship comes out of a Stargate that faces another way.
- On a SpaceGrid ship in fast flight the tractor beam starts in the middle of the ship again, not beside it.
- A SpaceGrid ship no longer slides away after it lets go of a dock.
- A Stargate on a ship is whole again after the cloak is switched off; its ring and chevrons stayed invisible.

## 1.0.9
**New**
- Ship weapons can name their own barrel and shot speed (StarCoreBarrel, StarCoreShotSpeed); guided weapons (StarCoreGuided) skip the line-of-sight checks. The pilot, gunners and fire control use SpaceGrid's new guns, missiles and torpedoes.

**Changed**
- A destroyed ship whose hull is one body (SpaceGrid ships) falls and lies where it lands instead of being flung and spun.
- SpaceGrid's weapons keep their balance on hulls when Ascension Gates is not installed.

**Fixed**
- A prop ship set down with Ctrl no longer slides, turns or rises once it is on the ground.
- Rebuilding a hovering ship (moving, turning or rewelding a part while the core is on) no longer drags the whole ship.
- The unseen seats of a destroyed SpaceGrid ship stay with the wreck instead of falling out of the world.

## 1.0.8
**New**
- Tactical map (ship menu, Map tab): the map from above with the ship, marks and radar contacts. Click up to 16 places, then fly the route or patrol it; the ship flies round obstacles, also with nobody in the seat.
- F1 in the pilot seat lists the ship's keys as they are bound; a small "Controls [F1]" box sits in the corner.
- Admin page: "Max. StarCores per player".

**Fixed**
- A ship on autopilot climbed for ever when someone stood on its deck in front of the core.

## 1.0.7
**Fixed**
- A ship copied while it flew came out of a dupe hanging in the air with its core off. Pasted ships (GMod Duplicator, Dupes tab, Workshop dupes, Advanced Duplicator 2, saves) now come in like landed ones and switch on.
- When the hover refuses to switch on, StarCore now says why: ship disabled, docked, a second core, or too big - with the part count and the server's limit (admin setting "Max. parts per ship", 600 by default). The Helm tab shows "ship disabled" too.

**Changed**
- Only loose parts (with their own physics) count toward the server's part limit. Parented props ride along with their parent and cost next to nothing, so big ships built from parented props fly at the default limit.

**New**
- The first time you sit in a pilot seat, a second hint says where the third person view is (R menu, Helm tab, View) and that the mouse wheel zooms. All 12 languages.

## 1.0.6
**New**
- Player setting "Walking aboard: view tilts with the ship" (ship menu R, Settings; off by default): walking in a flying ship, floor and walls stay straight on your screen.
- Server setting "Ships track Stargates" (admin page, Ships). Off: the Gates tab lists only what the near or own gate can dial, with no distances, no gates on the radar and no jumping or flying to a gate. Dialling still works. Private gates are no jump target anymore either.

**Fixed**
- A ship docked in a carrier no longer jumps around in the hangar after a Stargate.
- A ship's tractor beam no longer grabs a big SpaceGrid ship (over 80 pieces): the game dropped to 1-2 fps and then crashed. Small SpaceGrid ships and props are taken as before.
- Walking or jumping on a SpaceGrid ship on a server, the view no longer shakes, and riding a lift in a turning ship it no longer jumps at the top.
- Landing on a moving ship's deck you no longer slide along it.
- A Wire value that is no number (0/0) on Forward, Turn, Up, Strafe, Pitch or Boost counts as no input (it was full stick and boost). The autopilot refuses a target of 1/0.
- Russian, Czech and other letters are drawn in the addon's own fonts.

## 1.0.5
**New**
- Pick how your ship flies in the StarCore menu (Settings): Classic is the default and flies like before. In Free flight the mouse steers and the nose stays where you leave it. Acrobatic is the old free flight with loops and rolls.

**Changed**
- If a ship gets destroyed, everyone inside dies with it, seated or standing (not in god mode). A ship that's only disabled hurts nobody.
- The red "under attack" and "ship destroyed" pop-ups are gone. The ship's voice still tells you.

**Fixed**
- Walking in a flying ship: no more getting stuck in a deck that climbs or leans, and no jumping view on servers, on lifts or at doors either.
- Standing still on a deck that leans or climbs, you don't slide along it anymore. Walking on a ship made of props doesn't drift you towards the edge either.
- Jumping from one flying ship into another, by Stargate, rings or transporter, you're carried by the ship you arrive in right away, not dragged along by the one you left.
- On servers, other players aboard are drawn where they really stand (they used to float next to you or sink into the floor), and shots at someone on the same flying ship hit.
- Standing on your own ship's moving deck doesn't hurt you anymore.
- If the engine stops in full flight, the people inside stay in the ship instead of being left in the air.
- People and cargo on a ship made of props go through a Stargate with it.
- Out of a Stargate the ship flies on the way its nose points. Before, it could fly straight back into the gate or through the floor.
- A ship docked in a carrier goes through a gate together with the carrier.
- After a landing the ship stays still. It used to keep grinding and turning on the spot, and welded parts got pushed out of place.
- The tractor beam holds things outside your ship. On a big ship it could ram them into your own hull.
- The ship window doesn't flicker anymore while a gate is being dialled.
- The autopilot flies to a gate on the ground again. It used to climb to the top of the map and stay there.
- When the part that held other things on your ship gets destroyed, those things fall down instead of hanging in the air.

## 1.0.4
**New**
- A ship without a Stargate of its own dials from the nearest gate within 5000 units: the Gates tab names the gate, Dial and Close gate work. Never a gate that is part of another ship, and Close shuts only the wormhole the ship opened itself. The iris button and Wire's Dial still mean the ship's own gate. Texts in all 12 languages.

**Changed**
- With mouse steering a ship leans into a turn only once the turn is held for a moment, so small corrections no longer rock it from side to side. Ships longer than 2000 units lean less.

## 1.0.3
**New**
- Crosshair aim: pilots and gunners switch the weapons between auto aim (the radar target, with lead) and the crosshair (key `starcore_key_aim`, default middle mouse). Gunners' turrets follow the crosshair without pressing fire.
- Free flight (player setting `starcore_free_flight`, off by default): the mouse turns the ship any way, A and D roll, nothing levels it. The nose follows the mouse and stops where the mouse stopped; the ship flies where its nose points.
- Admin setting "Ships may shoot at their owner's other ships" (`starcore_shoot_own_ships`, on by default).
- Admin setting "Seconds between two 'under attack' messages" (`starcore_attack_notice`, 120 by default, 0 = never), counted per ship.
- Docked ships go through a Stargate or Supergate together with their carrier.
- Hyperspace jumps take loose cargo along: crates and props lying in the ship, as well as standing players.
- New self-destruct sounds: an alarm at the start and at 4 and 1 seconds left, a beep every second, a stop sound, one blast. Without Ascension Gates the countdown uses Garry's Mod's own sounds.

**Changed**
- The ship fires all Ascension Gates ship weapons, but no longer devices that are not ship guns (Gate Overloader, AG-3 Satellite).
- With Ascension Gates 1.0.2: hull damage follows its "Weapons against ships" setting, and its weapons on the ship use the ship's power (ZPMs, generators and batteries welded on). The Power page counts those sources.
- Climbs and turns ease in and out; ships longer than 2000 units tilt less (12 instead of 30 degrees) and slower.
- Engineers repair 0.5 % of the hull a second each (two at most) and pause 5 seconds after a hit.
- Texts in all 12 languages read again and reworded.

**Fixed**
- A ship that hits a wall or the map's edge no longer bounces off faster and faster.
- Crosshair aim skips the own ship. Letting go of fire stops every weapon; drones launch with the crosshair beside, behind or below the ship and keep following it. The aim hint shows only the first time you sit down.
- Getting up from a seat puts you on the deck next to it, also in a tilted or rolled ship - never out through a window or into a console.
- Sitting down in a tilted ship no longer makes the tilt its new level.
- A removed core lets go of what its tractor beam held.
- Works with SpaceGrid's new big ships.
- Ship menu: no more big gaps between Parts, Seats and Size.

## 1.0.2
- Carriers: small ships dock in bigger ones (key N) and fly and jump with them
- Every ship has a name, a hull number and a class, shown on radar, HUD and screens
- New pilot HUD in three looks
- Tractor beam: aims where you look, can be seen, pulls in and pushes away (keys K, I, O); cloak key L
- The autopilot keeps its height over walls; ships fly straight when their parts are not lined up
- No cut-off texts in the ship window (12 languages), which opens on the last tab; clearer texts
- Ships go through Stargates in one piece (with Ascension Gates 1.0.1)

## 1.0.1
- Admin settings page: spawn menu Utilities > Admin > StarCore - every server setting as a checkbox, slider or choice (only admins can change them)
- New server setting: hyperspace jumps on/off (starcore_allow_jump)
- Pilot seat keys, changeable in the menu under Settings: look around (Alt - hold or tap), mouse steering on/off (M), hover on/off (H), freeze/unfreeze (J); also console binds starcore_toggle_look, _mouse, _hover, _freeze
- "Park" / "Hold position" is now called "Freeze" everywhere; the Wire input Park is now Freeze (wire old builds again), new Wire output Frozen
- Fixed: the menu window can be moved and resized again (title bar, edges, corner)
- The pilot seat hint shows only on the first sit-down of a game

## 1.0.0
First release.

- One core turns a build into a ship: hover, autopilot, hyperspace jumps with safety checks
- Radar, auto-defence, shields, cloak, tractor beam, crew seats, hull and repair
- Stargate tie-in and Asgard beaming with Ascension Gates (or CAP / EAP)
- 12 core designs in four families, HUD and ship screens in your own units
