# Flogan’s Heroes

Fox Hearth Games • Camp 47 • 0.1.17 playtest • 1–6 players

You’re an Allied prisoner in a fictional wartime camp. Keep your cover, run a basement business, and smuggle secrets to the Allies. This is a persistent sandbox. Daily field orders offer optional missions and a shared score. There’s no final victory screen.

## Start here

Extract the entire archive before launching. On Windows, run FlogansHeroes.exe next to its .pck. On Linux x86-64, keep the executable, .pck and shared libraries in the same folder. Open a terminal there and run `chmod +x FlogansHeroes.x86_64 && ./FlogansHeroes.x86_64`. For older archives with a shell launcher, run `chmod +x FlogansHeroes.sh Godot && ./FlogansHeroes.sh`.

Click **Graphics** on the title screen or use **Esc → Graphics** in camp to cycle presets. The game remembers the choice on that device. Try **Performance** first in Chromebook Linux. It lowers 3D resolution, skips sun shadows and simplifies distant scenery while keeping the HUD sharp and the tower searchlights shadowed. **Balanced** brings back nearby sun shadows. **Quality** uses native resolution and 4× MSAA. Players can use different settings in the same camp.

The **Chromebook** playtest APK uses the same keyboard and mouse controls. It includes x86, x86-64, ARMv7 and ARM64 builds in one file. It needs a Chromebook with Android apps, OpenGL ES 3 support and permission to install a local APK. Use a mouse with a wheel and both buttons. For co-op, try hosting on the desktop and joining from the Chromebook. Allow microphone access for optional proximity chat. For installation on a device you manage, follow [Google's ChromeOS instructions for testing an APK](https://developer.android.com/develop/devices/chromeos/learn/development-environment). Managed devices may block installation.

Choose a call sign. Solo starts a private, pausable game. Host lets you set a limit of two to six players, including yourself. Continue saved camp loads your last local solo or hosted camp. There is one local autosave slot. Starting fresh replaces it on the next save. The host saves every 45 seconds, on leaving the session, and on window close. To resume in your old position, reuse your call sign. Friends can join a running game.

For a fresh camp, uncheck **Continue saved camp** and choose Solo or Host. The New Camp screen lets you set shared cash, wood, scrap metal, bones, drinks, starting tool and the Klink sentence in seconds. Defaults are $0, no wood or scrap, one bone, two drinks, a spoon and 60 seconds. Guests use the host’s settings. Older saves retain camp funds, workshops and tools. If a returning player had a packet, cargo and a tool, the packet and cargo fill their hands and the tool lands at their feet.

## Get friends connected

Use the same build and pick a different call sign for each friend. The host runs the simulation and saves the camp. Leaving the game ends that session for everyone. Host again with **Continue saved camp** to pick up where you left off. Every new session gets a new invite.

1. Choose **Host** and either continue your saved game or set the starting rules. On **Host a Camp**, pick LAN, give your camp a name, choose the total player limit, and set visibility. Use an optional game-only password to restrict entry.
2. **Public** LAN camps appear under **Find a Camp → LAN** on your network. **Private** hides the listing. Press **Esc → Copy Code** and share the eight-character invite privately. Enter it under **Find a Camp** and choose **Look Up**. For a locked camp, choose **Password** and enter the separate password.
3. The browser shows players, capacity, day, security and join status. Guests can join a running camp, including after a save is restored. **Esc** cancels an unfinished connection. In co-op the clock continues with the menu open.
4. **Direct IP** still works for a LAN host, including on a private gaming VPN. The host can copy an IP and port from Esc and cycle adapters. Guests paste the numeric address, e.g. `192.168.1.10:27145`. For two instances on one machine use `127.0.0.1:27145`. The invite is a discovery filter, so anyone with the address can try to join. Use a separate password. LAN and IP connections are unencrypted. Play with trusted friends.
5. If LAN discovery fails, allow UDP 27146 on the host’s **local** network and check whether guest Wi-Fi isolates devices. Use **Direct IP** if a Chromebook or VPN filters broadcasts. The game itself uses UDP 27145 by default. For different networks, a shared VPN works without LAN broadcasts. With a publicly reachable address the host can also forward only the game port while playing. Never forward the discovery port. Carrier NAT and managed networks may block direct connections.

**Internet** is an optional build with its own directory and peer transport. In a configured build, pick Internet on both ends and use the same browser or code flow. LAN and IP clients cannot join an Internet room. The standard playtest needs no storefront, developer account or server. See [online setup](docs/online-setup.md) for the optional SDK and product configuration.

Hold V online to transmit to nearby players within 18 m. Release to stop. Allow microphone access on the device if you want voice. Sound travels through walls and loud speech can draw patrols. Esc lets you mute incoming voice or set the music level. Chat is relayed through the host. There is no dedicated hosting or host migration.

## First five minutes

- Hold Tab to see the field book and scroll the mouse wheel for recipes, gathering locations and automation. Use WASD and mouse, Shift to run, Ctrl to sneak and Space to jump. F interacts with what you face.
- Get three planks from the supplies chest by the barracks door. The chest refills at midnight. F on a bunk, watchtower, bench or drying rack removes wood. Leave at least one support. Taking the last one brings it down and lands you in trouble. If an unbribed guard sees you take wood, even from the supply chest, the guard interrupts the theft, reacts, blows a whistle and gives chase. You can still run. An arrest requires the guard to reach you.
- Start with your spoon in your left hand. Hold the left mouse button on a clear patch of barracks floor until the circle fills. Release early or change the target to cancel. Below ground the direction of your view picks a side, floor or ceiling. Each 3 m voxel is excavated separately. The ground is a sparse grid with finite horizontal map boundaries and no preset depth limit.
- Entrances and ladder landings are safe from natural cave-ins, even with a disguised hatch closed. Guards can still raid them.
- Each prisoner, guard or dog crossing an unbraced tunnel roof has a 5% chance of bringing that section down. Standing still adds no extra foot traffic risk.
- At the top of each in-game hour, each section more than three connected blocks from a brace has a 2% chance of caving in. Support follows tunnels and ladders around corners. T spends one plank to brace your current section, or the one you face if yours is already braced. Brace a section directly to protect it from foot traffic too.
- Push into the ladder or press R to grab it. Hold W to climb up or S to descend. Press F to use the hatch. If trapped, Esc lets you turn yourself in.
- Soil fills your own pockets. Full pockets slow you down but draw no suspicion. Press G on the surface to scatter soil. Make sure no guard is watching when you do. Cash, wood, scrap, spare bones, spare drinks, bricks and toys belong to the camp. Tools, components, ingredients and bottled recipes travel in your hands.
- Check the scrap bin outside the northwest corner of the barracks. F takes three pieces for the camp. The bin refills in 50 seconds. Steal out of sight.
- For a starter workshop, dig a shaft and a side room. Brace the side room, then press H to build a workbench for three more planks. Press F to open the bench, select Shovel and load a plank and two scrap. Hold Space for five seconds, then click the shovel in the output box.

## Two hands

| Action | Left hand | Right hand |
| --- | --- | --- |
| Use what you hold | Left click | Right click |
| Dig with a tool | Hold left mouse | Hold right mouse |
| Drop an item | Q | E |
| Pick up with an empty hand | Left click | Right click |

Look at a loose item and press F to take it in the first free hand. A teammate can pick up what you drop. Loose items stay in the camp save and disappear if their tunnel is destroyed. At the mess counter, press 5 for a free spare spoon if you lose yours. Spares restock every 30 seconds.

Buying a tool or collecting one from the output box puts it in a free hand. Once someone buys or finishes crafting a shovel, the camp can buy or craft picks. Starting with a shovel or pick also opens that recipe.

| Tool | Seconds per voxel | Base risk | Craft at bench | General store |
| --- | ---: | ---: | --- | ---: |
| Spoon | 4.00 | 0% | Mess counter | — |
| 4 · Shovel | 1.40 | 35% | 1 wood + 2 scrap | $18 |
| 8 · Pick | 0.55 | 75% | 2 wood + 4 scrap | $40 |

## What guards see

The two hand panels show each item's base risk. Rations are 5%, ammunition 50%, and the press, still and toy workshop kits are 45%, 60% and 85%. Carrying a spoon or bone always has zero risk. An exposed shaft or a witnessed theft can still give you away.

A guard checks each visible hand when they first see you and roughly every 1.25 seconds while watching. Two conspicuous items increase the odds. A wall can hide one hand. Guards get a better look up close, in direct light and when already suspicious. Crouching, shade, night and distance help. A lamp can give you away at night. Holding a shovel or pick can attract attention even if you never dig.

The personal risk panel shows one row per current risk, including the **BASE** percentage for each hand carrying a suspicious item. While guards can see your hands, the heading shows their highest chance of noticing something on their last glance. **WANTED** shows why a chase started, even if you've since dropped the item. Lingering suspicion alone can't get you arrested.

A glimpse makes the guard investigate. If they call **Halt! Show your hands!**, you have about 1.8 seconds before that guard checks again. Drop the suspicious items or get behind cover. They’ll still check the last place they saw you. A clear look at close range can trigger an immediate alarm, roll call and chase. Dropping the item after recognition won't cancel the chase.

## Earn your first dollars

Steal rations in the northwest mess hall ($10, restocks in 45 seconds) or ammunition inside the southern bunker ($20, restocks in 75 seconds). Guards who see you stealing give chase. Each package, kit or packet occupies a hand. Capture costs both held items.

**Slip under the fence.** Wait for the patrol to turn away. Stand close to the middle of a wooden panel, face it and hold **F** for 2.25 seconds. Release early to cancel. When the ring fills, you automatically duck and shuffle underneath for 1.2 seconds. You can look around while you lift. You keep both items and can come back the same way.

The gate swings open for nearby vehicles. Pick a panel with room on both sides. Friends can use adjacent panels at the same time. The rails drop back into place after each crossing. If you disconnect or reload during a lift, you resume on your starting side.

Watch both sides until you're clear. A guard who spots the lift goes **Alert**, blows a whistle and gives chase. A dog on duty can tip off its handler. If a patrol catches you in the act from behind, you scramble back. A guard who spots you emerging can chase you on the far side. The lift alone costs one security mark when witnessed and doesn't call roll.

**Dig a lasting route.** The north fence is at z = -18. Go at least one full voxel beyond it, aim up and dig an exit. A short route starting near the north side of camp leaves room in your pockets for the final shaft.

- **West general store** — Look at the TRADE counter. Click the hand holding a sale item to sell it. The counter buys rations, ammunition, pop guns, raw sugar and all five still recipes. Selling takes priority over drinking or firing while the counter is targeted. F buys five planks for $6. Press 5 for a $3 drink or 6 for a $40 component. Each component takes one hand. This is the only place to get them.
- **East export office** — F sells the camp’s bricks at $4 each and toys at $12 each.
- **American spy** — Deliver a regular packet for $8 or the general’s large packet for $25 in addition to the intel points.

## Underground industry

Each production station starts manual. Press **H** for a workbench or **J** for a storage bin in an empty, braced room under camp without a ladder. Both cost three wood. Make tools and machine kits at the workbench. You can also buy some kits in town. Carry each kit into its own braced room, then click its hand to assemble it.

| Station or item | Materials | Town key and price | Use |
| --- | --- | --- | --- |
| Workbench | 3 wood | — | One tool or kit in 5 seconds |
| Storage bin | 3 wood | — | 48 items of mixed types, gear included |
| Wrench | 2 scrap | — | Reusable for upgrades and connections |
| Steam boiler | 6 scrap + 2 components | — | Supplies 6 power, gear included |
| Brick press | 2 wood + 2 scrap | 1 · $20 | 1 soil → 2 bricks in 12 seconds |
| Still | 3 wood + 3 scrap | 2 · $26 | 1 ingredient → 1 drink in 25 seconds |
| Toy workshop | 4 wood + 4 scrap | 3 · $32 | 1 wood → 1 toy in 20 seconds |
| Instrument workshop | 3 wood + 2 scrap | — | One instrument in 12 seconds |
| Gun press | 8 scrap | — | 4 scrap → 1 pop gun in 18 seconds |
| Spa | 4 wood + 1 scrap | — | F starts a 10-second soak |
| Bone press | 2 wood + 2 scrap | — | 1 food → 1 bone in 6 seconds |
| Chemist station | 2 wood + 2 scrap + 1 component | — | 1 alcoholic drink + 1 bone → Alarm clock. 1 Alarm clock + 2 scrap → Demo bomb. Each batch takes 12 seconds. |

### Making a batch

1. Stand in the station room and press **F**. Choose a recipe if the station has several. Load ingredients from your hands, soil pockets or shared materials. You can also click a matching hand at a station to deposit that item before opening the panel.
2. Hold **Space** or the work button for one batch. Releasing, closing the panel with F or Esc, or leaving pauses the job. Any teammate can pick up where you left off. The ingredients are charged once, when the batch starts. The clock keeps running while the panel is open.
3. Click an item in either box to take one. Each machine holds 24 inputs and 12 finished items. Soil goes back in your pockets. Wood, scrap, bricks and toys return to camp stock. Keep a hand free for other items. To store a wrench in a bin, use its hand button inside the panel.

### Power and conveyors

- **Upgrade** — Hold a wrench and click its hand at a production station to fit a gear for **2 scrap** from camp stock. You can also fit the gear in the panel. It starts in automatic mode. Switch back to manual at any time with F to release power or finish a paused batch. The gear stays attached.
- **Run a drive belt** — Click the wrench at one gear and then another. Each run needs a straight, clear passage on one floor spanning up to six rooms. Use each consecutive pair of gears to extend the line. Repeat a connection to remove it. K cancels your selection.
- **Move items** — Press **Y** to switch the wrench between drive belts and conveyors. In conveyor mode, click the source first, then the destination. A conveyor moves one item every 1.25 seconds from a bin or workshop output into a bin or workshop input. Connect the source gear to power separately. A receiving machine requests up to two batches of its selected ingredients, even in manual mode. A full destination stops deliveries. Reverse a conveyor by removing the original connection first.
- **Balance the line** — Each boiler provides 6 power without fuel. Each automatic station reserves 2 and each outgoing conveyor reserves 1, even while idle. If demand exceeds supply, every powered device on that line stops. Add another boiler to the line, switch a station to manual or remove a conveyor to restart. The panel shows total demand and supply.
- **Protect your factory** — Closed bulkheads interrupt connections until reopened. Cave-ins and raids destroy affected machines, contents and crossing connections. Unaffected rooms keep their stock. The host saves recipes, boxes, upgrades, connections, deliveries in transit and unfinished batches. Older workshops load in manual mode with paid batches or completed items preserved.

**Example** — Build a boiler, bin, still and second bin in a row. Fit a gear to the still. Connect the four gears with three drive belts. Select prison beer at the still. Switch to conveyors and connect the first bin to the still, then the still to the second bin. Load wheat into the first bin. The whole line uses 4 of the boiler’s 6 power. Collect the beer from the last bin and sell it in town.

### Five drinks

Press F to gather an ingredient. The farm is northeast of camp, east of the village. Look for nuts, fruit trees and hollow stumps in the woods east and west of camp. The commandant keeps raw sugar at the back right of his office. Wait for visiting officers to turn away and watch for guards. Sugar sells for $35 if you skip the still.

| Ingredient | Source | Bottle | Store pays | Effect |
| --- | --- | --- | ---: | --- |
| Forest nuts | Woods | Nut juice | $8 | Sheds 12 seconds of wobble |
| Potatoes | Farms | Moonshine | $26 | Adds 34 seconds |
| Wheat | Farms | Prison beer | $14 | Adds 12 seconds |
| Fruit | Woods or farms | Prison wine | $20 | Adds 21 seconds |
| Raw sugar | Commandant’s office | Rum | $80 | Maximum wobble for a 45-second recovery |

Click the bottle away from the trade counter, a bin and the chemist to drink. The more time left, the harder it is to walk straight. Nut juice is alcohol-free. If several prisoners overdo it, start the spa with F and stay by the heated tub. The soak speeds up recovery and reduces personal heat. Wanted notices and roll call still stand.

### Getting out of trouble

- **Pop gun** — Sell one for $55 or aim at a guard within 13 m and click the gun hand. A hit knocks the guard over for 12 seconds. They wake on Alert. The pop can draw nearby patrols and an existing wanted notice survives. The gun is reusable. Dogs ignore it.
- **Alarm clock** — Click to throw the wind-up clock. It drops when it hits a wall and pops after 2.5 seconds, drawing nearby patrols toward the noise. It cannot destroy targets. Loose charges and unfinished batches from older camps count as alarm clocks.
- **Demo bomb** — At the chemist station, load one Alarm clock and two scrap, select the sabotage recipe and work the bench. The clock strapped to the red bundle is the version you can plant. Guards are more likely to spot the bundle. An existing planted timer in an older camp still triggers demolition.
- **Bones** — Feed the bone press a ration pack or any still ingredient. Alternatively, search hollow stumps in the woods or rubbish bins behind the mess hall. Each spot has a 50% chance of yielding a bone and resets in 40 seconds. Offer one to a dog to stop it following trails and checking entrances for 70 seconds. Once a guard has begun a raid, distracting the dog won't call the guard back.

## District 47 and daily missions

A day runs from dark reveille at **04:30** to midnight in **15 real minutes**. The next day starts immediately. Daylight, curfew and roll call follow the camp clock. Work times, the Klink, rescue windows and charge timers use real seconds. Hold **O** for the district map and current field orders. Gold dispatches announce events to the whole team. Your score, stolen rides, workshops, tunnels and security carry over.

The village is north of the camp. The blue mailbox in the small forest beyond it marks the American spy and extraction point. The farm is northeast, the airfield northwest and the military depot west. The eastern road crosses a bridge, loops around the southern woods and heads back north through the military base.

### The visiting general

Follow his jeep through the gate. The general visits the commandant and tours the yard. During his visit, camp guards can see 15% farther on routine patrol. The dossier can turn up on the jeep, in the office, or anywhere along the marked tour. The general notices after 10–26 seconds and retraces his steps. Face the misplaced red folder and press **F** before he retrieves it. Deliver it by hand or radio for **400 intel**.

**F** takes a parked jeep or motorcycle. Use **W/S** for throttle and brake or reverse, **A/D** to steer, **Shift** for full speed and the mouse to look around. Press **F** again to park and step out. Guards who recognize a prisoner driving give chase. A uniform and fake mustache help at a distance. Hide a stolen ride in the woods to use later. The motor pool beside the north gate supplies a replacement jeep when needed and replenishes its service bike after 90 seconds.

### Daily targets

| Site | Team intel |
| --- | ---: |
| East bridge | 600 |
| Signals bunker | 500 |
| Military depot | 500 |
| Airfield hangar | 750 |

Each site scores once per day, regardless of who hits it. The damage is shared and saved. Midnight rebuilds the sites and leaves your points intact. Hold **O** to see the remaining targets. Watch for a rising mushroom cloud above the trees. The boom and camera shake arrive a little later at a distance. As the shock wave reaches each guard, they stop, turn toward the blast and clutch their cheeks for a moment. They resume their previous task afterward, so a pursuit can still catch up with you. A missed delivery makes the same cloud, so check your team's intel award to confirm the hit.

- **By hand** — Make a Demo bomb at the chemist station. Sneak it out, approach a marked target and face the placement point. Press **[** or **]** to set the timer from 1 to 180 seconds. Hold **Shift** for ten-second steps. Click the hand holding the Demo bomb at the placement prompt. Clicking elsewhere keeps it in your hand.
- **By post** — The courier sets out at **07:00** and **16:00**. He stops in the yard for 40 seconds before calling at the motor pool, village, farm, bridge, southern junction, bunker, depot and airfield. At a stop, face the bike and **hold L** to read his clipboard. Match your timer to the live window for a target and click the hand holding the Demo bomb at the bike. The countdown starts when you plant it, including the rest of his stop. A blast too far from a target makes noise and earns nothing. A missing bridge sends him around the west road.
- **Intercept mail** — Sometimes there’s a 100-point file in his satchel. Use **F** with a free hand to take it and deliver it to the Allies.

### Extraction

A smoking wreck marks a downed aircraft. Beat the two searchers to the pilot for a chance at **800 intel**. A separate **600-intel** event sends you to meet an Allied VIP in the southern woods. Hold **O** to locate the meeting area. You have six minutes from the dispatch.

Near the person, press **F** to have them follow on foot. **Ctrl** makes them crouch with you. Press **F** again to have them crouch and stay put. Any teammate can take over. Lead them within three meters of the American spy in the northern woods to bank the points. If a guard catches them or you run out of time, the event ends.

## Allied intelligence

Hold **I** for the live briefing, bearings, antenna visibility and team score. One prisoner can carry one packet. A packet in hand has no delivery deadline. Capture costs you the packet. Reconnecting under the same call sign restores what you carried, but you must restart an interrupted action.

The first **100-point** file arrives on the commandant’s back desk 25 seconds into a new game. Face the file, press **F** and stand still for 1.2 seconds. Watch for guards and the officers’ briefing. Each office file stays available for 150 seconds. New files arrive 90–145 seconds after collection or expiry. Press **F** again to cancel a theft or transmission.

### Two ways to score

- **Courier** — Tunnel beyond the wire, head north through or around the village and look for the blue mailbox in the woods north of the shops. The American spy waits there. Face him and click the hand holding the packet.
- **Radio** — Press 6 in an unoccupied, braced underground room without a ladder. Hold a town component in each hand and have six scrap in camp stock. Press 7 on a clear patch of yard within 18 m of the set to put up a mast for two scrap. Cable length includes depth. Hide it behind buildings, check the sightline in the briefing and watch where guards walk. Press 7 at its base to recover the parts.
- Take a packet into the radio room, click its hand and stay there for five seconds. Patrols can spot and confiscate the antenna even while the set is idle. Losing the signal interrupts transmission and leaves you with the packet. A tunnel raid can destroy the radio. Both routes pay the same intel points. Only hand delivery earns cash.

## Acting casual

Press **Z**, then 1–4 to perform an emote. Move, interact or press Z to stop. Keep up a convincing act for a moment where an investigating guard can see you. A friend can deliberately use the wrong emote to draw a patrol away from your route.

| Choice | Where it fits |
| --- | --- |
| 1 · Jumping jacks | Yard |
| 2 · Read the paper | Mess & rec hall, barracks, village or woods |
| 3 · Sip coffee | Mess & rec hall, barracks or village |
| 4 · Salute | Yard or public office counter |

| Guard state | What to expect |
| --- | --- |
| Casual | Follows a regular route. |
| Concerned | Steps away to check a noise, missing planks or strange behavior. |
| Alert | Closes in to inspect suspicious cargo, curfew violations or a distant figure outside. A fitting emote can hide a file. |
| Alarm | A confirmed offense calls roll. The guard chases a suspect or investigates a discovered shaft. Acting casual cannot undo it. |

It’s safe to sign in at the front desk. The back office and the ammunition bunker by the south fence are off limits. The village sentry can recognize a prisoner up close even during an emote.

## Camp security

Fresh camps start at **Low**. Suspicion cools off, but the team’s security marks carry over across days and saves. Older saves keep their marks under the new thresholds, so a camp with five marks now loads at **Medium**.

| Security | Marks | Camp guards | Watchtowers | Kennel dogs |
| --- | ---: | ---: | ---: | ---: |
| Low | 0–4 | 2 | 2 | 1 |
| Medium | 5–14 | 3 | 3 | 2 |
| High | 15 | 4 | 4 | 3 |

- A guard becoming **Concerned** costs nothing. An **Alert** costs one mark and an **Alarm** costs two in total. For 60 real seconds after the first alert or alarm, only the most serious sighting counts, regardless of how many guards see it. Additional sightings during an emergency roll call or search add nothing.
- A routine roll call is free if everyone checks in. If anyone is missing at the deadline, the whole team gets two marks once, even if several prisoners are missing.
- Pickles, Biscuit and Pretzel wait in their bays by the south fence. Alert guards can call a dog to join them. An emergency mobilizes all available teams. At High security a concerned guard within six metres can walk over, fetch a dog and resume investigating. Dogs return to their own bays when stood down. A bone buys you 70 seconds and the handler won't immediately take a replacement.
- Watchtowers sweep the yard from 21:00 to 06:00. **IN SPOTLIGHT** means a guard with a clear view can more easily identify what you’re carrying. Wait for the beam to move or take cover behind a wall or under a roof. Bringing down a tower puts its light out. A new tower waits if its site is occupied or has a tunnel entrance.
- Bruno still patrols the village. The outside search party joins in only when somebody misses roll call.

## Keeping out of the Klink

Roll call is at 09:00 and 18:00, when camp suspicion peaks or immediately on a confirmed alarm. Get to the circle in the yard within 40 seconds. Later alarms never reset the deadline. Any absences prompt a search until everyone checks in or is accounted for in custody.

Curfew starts at 21:00 and lifts at reveille. Guards suspend curfew for roll call and give you 25 seconds after dismissal to get back to the barracks. Extra duty pauses during assembly and searches. Release from the Klink gives you 15 seconds to return safely after dark. Checking in won't clear an existing chase.

During a search, camp patrols look farther and are more likely to notice disguised entrances. The outside handler sends Pepper and Mustard into the woods. Sneak to shorten your scent trail. Going underground leaves them at your last known surface position. A bark gives you a brief chance to click the hand holding a bone. The dogs can sniff out hidden exits and summon the handler to raid them. Checking everyone in recalls the dogs. An entrance they already found is still in danger.

- F offers a bribe to a guard. Use F at the mess counter to take a bone, or press 9 outside the station panel to draw one from camp stock. Face a dog and click the hand holding the bone. X whistles to distract patrols. Press 0 to draw a bottle from stock, then click that hand to drink. Good luck walking straight.
- Unbribed guards stop to stare, blow their whistle and sprint after you. Once wanted, you stay wanted until caught. Guards can raid a shaft you duck into. Taking the last support unseen still earns a timed report at the northeast office. Miss it and expect roll call.
- On arrest your view fades to black and friends see you disappear. You wake in the Klink with a rubber ball for one minute by default. Left click to throw, aim at a wall, then left click again to catch the rebound. Consecutive catches build a streak. A missed ball can be retrieved with left click and returns automatically after five seconds. A friend can post $6 bail at the jail door. You leave with a fresh spoon. Shared stock is safe.
- The host controls the sentence. Set **Klink (seconds)** on the New Camp screen. Developers can change the default on the Camp node in the Godot Inspector. The exported variable `klink_seconds` defaults to 60. The camp save retains its own setting and each remaining sentence.

## Keeping a tunnel secret

### Ladders and hatches

- Walk onto an uncovered opening to catch the top rung, or press R at the rim. From below, move against the rungs or press R. W and S control height. Release to hang still, hold Ctrl to slow down, and use A or D to step off at a landing. You can climb through stacked shafts.
- Stand near a shaft or below its mouth. C cycles the available disguises, U installs or upgrades, and F closes an open hatch. F also fits the selected cover if there isn't one yet. Look down at your feet if a nearby prop is taking priority. Upgrades cost the difference. Installed covers stay attached and reopen or close for free.
- From below, climb to a closed lid. Press F once for a peek, look around, then press F again to open. S withdraws without opening. From above, F opens the lid directly. A teammate halfway through the hatch blocks closure.

| Placement | 1 plank • Hidden 50 | 3 planks • Hidden 75 | 5 planks • Hidden 90 |
| --- | --- | --- | --- |
| Camp building | Loose boards | Barracks rug | Fitted floorboards |
| Camp yard | Duckboards | Canvas tarp | Packed soil |
| Woods | Split logs | Pine boughs | Living sod |
| Town | Packing lid | Cellar doors | Storm grate |
| Underground | Mine planks | Rock paving | False bedrock |

### Detection and raids

- Higher Hidden scores reduce the chance a passing guard notices a seam or spots your peek. Looking straight at you makes a guard much more likely to notice. Concealment checks happen when a guard gets a better look, so one glance does not trigger a new roll every frame.
- Patrols can spot an uncovered shaft inside camp on an ordinary round. Search parties look farther. A dog on duty barks and draws guards to the opening. Cover your entrance before a guard sees it.
- Once spotted, the guard heads down the ladder and blows a whistle twice. Watch the countdown. You have until the guard climbs out to get clear or close off the rest of your base. Covering that entrance or bribing the guard is too late.
- Face an adjacent tunnel and press B to fit a closed camouflaged bulkhead for two planks. Press B from either side to open or close it for free. Keep the doorway clear. A closed hatch protects a vertical connection.
- Demolition follows every connected passage and open ladder. A closed bulkhead or covered hatch blocks that route, but a loop around it can still expose your workshop. Braces cannot stop a raid. Every reachable cell, loose item, machine, unfinished batch and adjoining door is lost. Anyone caught inside faces punishment. Shared inventory and rooms isolated from the raid survive.
- Earlier camp saves still load. Old plank covers become the first disguise tier. Everyone in a co-op session needs 0.1.17.

## Camp hijinks

**L** at either laundry rack north of the yard steals a guard uniform. Be sure nobody is watching. An intact rack gets a new uniform every 90 seconds. Click the hand holding it to dress up, then click a fake mustache for extra cover. **P** returns the top layer to a free hand. A uniform limits routine recognition to 5.5 m and the mustache cuts it to 3 m. Dogs, guards already chasing you and witnesses to theft can still catch you. The Klink confiscates worn disguises.

The starter workbench makes all four props. Hold **Tab** and scroll to Camp Hijinks for a reminder.

| Recipe | Ingredients | How to play |
| --- | --- | --- |
| Fake mustache | 1 wood | Wear it over a stolen uniform. |
| General’s greatcoat | 1 stolen uniform, 2 scrap | Click the folded coat in the open. A friend faces you and presses **F** within 12 seconds. The bottom player steers. On top, face a challenging guard and click within 3 seconds to salute. Both hold **Ctrl** at doors. **F** splits up. |
| Flowerpot periscope | 1 wood, 2 scrap | Click in an empty tunnel just under intact ground. **F** looks through the daisy or steps away. **Ctrl + F** packs it. **F** above ground waters it and fogs the lens for 4 seconds. |
| Roll-call dummy | 2 wood, 1 scrap | Click inside the chalk circle to plant it. During roll call, hold **F** and release once the arm is up, between 0.8 and 2 seconds. Each dummy answers for one missing friend per call. Pull too hard and the arm snaps. **F** repairs it for 1 scrap or packs an intact dummy outside roll call. |

**Laundry cart derby** starts at the barracks and mess hall. Face a parked cart and click a held item to stow it or an empty hand to retrieve the last item. Each cart holds six items and a passenger. **L** hides you in the sheets. **A/D** leans to steer and **F** jumps out. A friend with a free hand can press **F** to push or let go, steer with the mouse or **A/D**, drive with **W**, sprint with **Shift**, and brake or reverse with **S**. Crashes at speed throw passengers, scatter their belongings and the cargo, and draw patrols. A hidden rider needs a stand-in at roll call.

## Camp band

Face the general store counter in the west of the village. **M** toggles the instrument catalogue. Use **1–5** with a free hand to buy an instrument. To build your own, make a music bench kit at the workbench and assemble it in a braced room. The instrument workshop uses the same input, output, manual work and gear upgrade controls as other workshops.

| Key | Instrument | Price | Workshop recipe |
| --- | --- | --- | --- |
| 1 | Harmonica | $10 | 1 scrap |
| 2 | Guitar | $20 | 2 wood + 1 scrap |
| 3 | Violin | $24 | 2 wood + 2 scrap |
| 4 | Accordion | $32 | 1 wood + 3 scrap |
| 5 | Snare drum | $16 | 1 wood + 1 scrap |

- Hold **LMB** or **RMB** for the hand carrying the instrument. Release to stop. Move around with friends or drop the instrument with Q or E to share it. At a bin the same click stores it.
- When nobody is playing, **N** cycles through *Boots on Backwards* (march), *Seconds for Soup* (waltz) and *The Missing Sock* (two-step). Whoever plays first sets the tune for the whole session. The other parts join in time and keep going until the last musician stops. Two players on the same instrument share an audio part.
- Instruments have **0% base suspicion**. A guard can still spot contraband in your other hand or recognize a prisoner in a restricted area. Playing is fine even when there’s nobody around to listen.
- A casual patrol within 13 m on the same beat with a clear view will walk over, face the nearest musician and clap. Each nearby musician narrows the guard’s view and reduces sight range and hand recognition by a little more. With one to six performers, the total reduction is 10%, 17%, 23%, 28%, 32% or 35%. Try playing on one side of the yard while a friend lifts the fence behind the guard.
- Guards can still catch you up close. Dogs, alerted guards, searches and roll call take priority. Playing underground won’t draw guards through the ceiling.
- Music fades with distance. The Esc music slider adjusts the band and background music locally. Lowering your volume has no effect on the guard simulation.

## Background music

Click Load Music at the title screen to choose a local MP3 up to 48 MB. The game stores the selected music locally between launches. It does not upload it or share it with peers. Alternatively place Mind-the-Floor.mp3 beside the executable. Music plays more quietly underground and during speech. Use the Esc slider to adjust it.

## Development

Open project.godot in Godot 4.8 with the Compatibility renderer. Simulation, terrain edits, time, patrols, purchases and enforcement run on the host. Clients predict local walking and interpolate remote poses. Both transports use reliable control and chunked terrain data plus separate compressed snapshots for the camp and factory, input and proximity voice channels. This is a friends-only playtest.

The host sends just the tune, its starting time and the performing hands. Each client plays the original arrangements from the bundled Ogg Vorbis tracks. To rebuild these loops, run `python3 tools/arrange.py` with NumPy, SciPy, FFmpeg, libfluidsynth and the TimGM6mb General MIDI soundfont installed. Set `GM_BANK` to override its path. The instrument bank is used only during rendering. Players need no audio tools or downloads.

Use an isolated data directory to keep playtest saves separate from personal camps. On Linux run the following checks from the project folder.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --editor --import
for test in terrain_test tests/{missions,demolition,rescues,vehicles,world_map,hijinks,flowerscope,greatcoat,laundry,band,instrument_pose,instrument_shop,fence,new_camp,digging,economy,hands,perception,harvest_map,workshops,dizzy,drive,automation,factory_view,factory_ui,security,kennel,watchlight,camp,escape,bulkhead,raids,ladder,disguises,concealment,ball,intelligence,stealth,search_party,opportunities}
do
    godot --headless -s "$test.gd" || exit 1
done
godot --headless --script tests/lan_directory.gd
godot --headless --script tests/lobby_panel.gd
godot --headless --script tests/lobby_provider.gd
bash tests/network_lobby.sh
bash tests/network.sh
bash tests/network_raid.sh
bash tests/network_chase.sh
bash tests/network_fence.sh
bash tests/network_intel.sh
bash tests/network_intel.sh economy
bash tests/network_intel.sh workshops
bash tests/network_intel.sh band
bash tests/network_security.sh
for mode in hijinks greatcoat laundry vehicles mail sabotage; do bash tests/network_intel.sh "$mode"; done
```

Use the Windows, Linux and Chromebook presets with matching Godot 4.8 export templates. The Chromebook preset is a standard Android APK. It needs a configured Android SDK, JDK and signing key. A local test build can be exported with `godot --headless --export-debug Chromebook build/FlogansHeroes-Chromebook.apk` after creating the build directory. Keep signing keys outside the repository, reuse the same signing identity for updates, and increment the Android version code for new releases.
