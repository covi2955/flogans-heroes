# Flogan’s Heroes

Fox Hearth Games • Camp 47 • 0.1.4 playtest • 1–6 players

You’re an Allied prisoner in a fictional wartime camp. Keep your cover, run a basement business, rescue airmen and smuggle secrets to the Allies. This is a persistent sandbox. There are no story episodes or final victory screen in this build.

## Start here

Extract the entire archive before launching. On Windows, run FlogansHeroes.exe next to its .pck. On Linux x86-64, run ./FlogansHeroes.sh from the extracted folder. If an unzipper drops execute permissions, use `chmod +x FlogansHeroes.sh Godot`. The Linux archive includes a full Godot 4.8 binary and a launcher.

Choose a call sign. Solo starts a private, pausable game. Host opens five guest slots. Continue saved camp loads your last local solo or hosted camp. There is one local autosave slot. Starting fresh replaces it on the next save. The host saves every 45 seconds, on leaving the session, and on window close. To resume in your old position, reuse your call sign. Friends can join a running game.

## Get friends connected

1. Everyone needs this version. The host picks a UDP port (default 27145) and an optional shared room code, then clicks Host. Use a unique code for the game. Play only with trusted friends. The connection is unencrypted.
2. On the same LAN, the host presses Esc and copies the local address. Next Adapter cycles network interfaces if several are available. Send the address and code privately. For testing two instances on the same machine use 127.0.0.1:27145.
3. On different networks, join the same private gaming VPN and use the host’s VPN address. Alternatively the host can forward just the selected UDP port on their router to their gaming PC and share their public IP with the port. Guests do not need incoming port forwarding. Local addresses like 192.168.x.x work only from a network that can reach them.
4. Guests paste the host address including the port, enter the matching code, and select Join a Friend. The host must stay in game. Opening Esc during online play does not pause time.
5. On timeout check the host is in camp, everyone uses the same build, and both sides have the right address, code and UDP port. Allow the game's traffic through the host firewall for the relevant network. A guest Wi-Fi network may isolate devices. Carrier NAT, double NAT and some managed networks can prevent inbound public connections. Try the private VPN route if forwarding fails. Remove the forwarding rule after use.

Hold V online to transmit to nearby players within 18 m. Release to stop. Allow microphone access on the device if you want voice. Sound travels through walls and loud speech can draw patrols. Esc lets you mute incoming voice or set the music level. Chat is relayed through the host. There is no matchmaking, dedicated hosting, NAT relay, or host migration in this build.

## First five minutes

- Hold Tab to see the field book. Use WASD and mouse, Shift to run, Ctrl to sneak and Space to jump. E interacts with what you face.
- Get three planks from the supplies chest by the barracks door. The chest refills at midnight. E on a bunk, watchtower, bench or drying rack removes wood. Leave at least one support. Taking the last one brings it down and lands you in trouble. If an unbribed guard sees you take wood, even from the supply chest, the guard interrupts the theft, reacts, blows a whistle and gives chase. You can still run. An arrest requires the guard to reach you.
- Left click in a clear area in the barracks to dig under your feet. Below ground the direction of your view picks a side, floor or ceiling. Each 3 m voxel is excavated separately. The ground is a sparse grid with finite horizontal map boundaries and no preset depth limit.
- Right click shores your current voxel with a plank, then the one you face if yours is already safe. Unsupported earth lasts up to 100 seconds. Footfalls above can bring it down much sooner. This applies to other prisoners, guards and Pickles too.
- Push into the ladder or press R to grab it. Hold W to climb up or S to descend. Press E to use the hatch. If trapped, Esc lets you turn yourself in.
- Soil fills your own pockets. G scatters it on the surface. Full pockets slow you down. The entire group shares tools, timber, money, drinks, bones and manufactured goods.
- Try a brick press in a braced horizontal room. Machines require a solid ceiling and a clear room. Use E in the same voxel to start each batch. Products go into shared stock automatically.

| Key | Facility | Build cost | Batch |
| --- | --- | --- | --- |
| 1 | Brick press | 2 wood | 1 soil into 2 bricks in 12 seconds |
| 2 | Potato still | 3 wood | 1 drink in 25 seconds |
| 3 | Toy workshop | 4 wood | 1 wood into 1 toy in 20 seconds |

## Beyond the wire

Tunnel toward N on your compass. The north fence is at z = -18. Go at least one full voxel beyond it, aim up and dig an exit. Leave enough space for the ladder. The village has two merchants. Use E at the eastern export office to sell all bricks ($4 each) and toys ($12 each). The western store sells five planks for $6 with E, a faster shovel for $18 with 4, or a drink for $3 with 5.

With a route ready, use E beside the cot east of your barracks. Carry the airman through the tunnel and press E at Safe Passage beyond the shops to earn $25. A new airman arrives a minute later. Watch the clock on the way back.

## Camp events

A short dispatch sound and a gold banner announce scoring opportunities to the whole team. The banner shows the objective, location, potential reward and time remaining. You can keep moving and interacting while it’s up. Ordinary messages and roll call stay visible.

The first event is the general’s visit. The announcement lasts six seconds, then the smaller tracker takes over. Joining during a visit shows the remaining time if the dossier is still available. The timer is for taking the dossier. You earn the points when you deliver it.

## Allied intelligence

Hold **I** for the live briefing, bearings, antenna visibility and team score. One prisoner can carry one packet. The group earns points when a packet reaches the Allies. Getting caught costs you the packet. Reconnecting under the same call sign restores what you carried, but you must restart an interrupted action.

- **100 points** for the gold file on the commandant’s back desk in the northeast office. Face the file, press E and stay still for 1.2 seconds. A replacement appears after 90 seconds.
- **400 points** for the general’s red dossier. He visits at 07:30, 12:00, 16:00 and 20:00. A visit lasts 60 real seconds. Wait near the front counter until both officers turn to the map. You need two uninterrupted seconds to take the file. Keep an eye on the patrol, too. Each visit offers one large packet for the whole team.
- The general takes any unclaimed dossier when he leaves. A packet already in your hands has no delivery deadline. Press E again to cancel a theft or transmission.

### Two ways to score

- **Courier** — Tunnel beyond the wire, head north through or around the village and turn west at Safe Passage. The American spy waits by a blue mailbox near the northwest tree line. Face him and press E.
- **Radio** — Press 6 in an unoccupied, braced underground room without a ladder. The team set costs $80 and three planks. Press 7 on a clear patch of yard within 18 m of the set to put up a mast for $8 and two planks. Cable length includes depth. Hide it behind buildings, check the sightline in the briefing and watch where guards walk. Press 7 at its base to recover the parts.
- Take a packet into the radio room, press E and stay there for five seconds. Patrols can spot and confiscate the antenna even while the set is idle. Losing the signal interrupts transmission and leaves you with the packet. A tunnel raid can destroy the radio. Both routes pay the same intel points.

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

## Keeping out of the Klink

Each real second advances one game minute. Roll call is at 09:00 and 18:00, when camp suspicion peaks or immediately on a confirmed alarm. Get to the circle in the yard within 40 seconds. Any absences prompt a search until everyone checks in or is accounted for in custody. Lights out runs from 21:00 to 06:00. Later alarms never reset the 40-second deadline.

During a search, camp patrols look farther and are more likely to notice disguised entrances. The outside handler sends Pepper and Mustard into the woods. Sneak to shorten your scent trail. Going underground leaves them at your last known surface position. A bark gives you a brief chance to offer a bone with E. The dogs can sniff out hidden exits and summon the handler to raid them. Checking everyone in recalls the dogs. An entrance they already found is still in danger.

- E offers a bribe to Otto, Fritz or Bruno. Feed Pickles a bone the same way. The mess counter has spare bones. X whistles to distract patrols. Q drinks and makes walking a challenge.
- Unbribed guards stop to stare, blow their whistle and sprint after you. Once wanted, you stay wanted until caught. Guards can raid a shaft you duck into. Taking the last support unseen still earns a timed report at the northeast office. Miss it and expect roll call.
- On arrest your view fades to black and friends see you disappear. You wake in the Klink with a rubber ball for three minutes. Left click to throw, aim at a wall, then left click again to catch the rebound. Consecutive catches build a streak. A missed ball can be retrieved with left click and returns automatically after five seconds. A friend can post $6 bail at the jail door. Tools and shared goods become available again on release.
- The host controls the sentence. Change **Klink Seconds** on the Camp node in the Godot Inspector before starting a new camp. The exported variable `klink_seconds` defaults to 180. The camp save retains its own setting and each remaining sentence.

## Keeping a tunnel secret

### Ladders and hatches

- Walk onto an uncovered opening to catch the top rung, or press R at the rim. From below, move against the rungs or press R. W and S control height. Release to hang still, hold Ctrl to slow down, and use A or D to step off at a landing. You can climb through stacked shafts.
- Stand near a shaft or below its mouth. C cycles the available disguises, F installs or upgrades, and E closes an open hatch. E also fits the selected cover if there isn't one yet. Look down at your feet if a nearby prop is taking priority. Upgrades cost the difference. Installed covers stay attached and reopen or close for free.
- From below, climb to a closed lid. Press E once for a peek, look around, then press E again to open. S withdraws without opening. From above, E opens the lid directly. A teammate halfway through the hatch blocks closure.

| Placement | 1 plank • Hidden 50 | 3 planks • Hidden 75 | 5 planks • Hidden 90 |
| --- | --- | --- | --- |
| Camp building | Loose boards | Barracks rug | Fitted floorboards |
| Camp yard | Duckboards | Canvas tarp | Packed soil |
| Woods | Split logs | Pine boughs | Living sod |
| Town | Packing lid | Cellar doors | Storm grate |
| Underground | Mine planks | Rock paving | False bedrock |

### Detection and raids

- Higher Hidden scores reduce the chance a passing guard notices a seam or spots your peek. Looking straight at you makes a guard much more likely to notice. Concealment checks happen when a guard gets a better look, so one glance does not trigger a new roll every frame.
- Patrols can spot an uncovered shaft inside camp on an ordinary round. Search parties look farther. Pickles barks and draws guards to the opening. Cover your entrance before a guard sees it.
- Once spotted, the guard heads down the ladder and blows a whistle twice. Watch the countdown. You have until the guard climbs out to get clear or close off the rest of your base. Covering that entrance or bribing the guard is too late.
- Face an adjacent tunnel and press B to fit a closed camouflaged bulkhead for two planks. Press B from either side to open or close it for free. Keep the doorway clear. A closed hatch protects a vertical connection.
- Demolition follows every connected passage and open ladder. A closed bulkhead or covered hatch blocks that route, but a loop around it can still expose your workshop. Braces protect against foot traffic only. Every reachable cell, machine, unfinished batch and adjoining door is lost. Anyone caught inside faces punishment. Shared inventory and rooms isolated from the raid survive.
- Earlier camp saves still load. Old plank covers become the first disguise tier. Everyone in a co-op session needs 0.1.4.

## Music

Click Load Music at the title screen to choose a local MP3 up to 48 MB. The game stores the selected music locally between launches. It does not upload it or share it with peers. Alternatively place Mind-the-Floor.mp3 beside the executable. Music plays more quietly underground and during speech. Use the Esc slider to adjust it.

## Development

Open project.godot in Godot 4.8 with the Compatibility renderer. Simulation, terrain edits, time, patrols, purchases and enforcement run on the host. Clients predict local walking and interpolate remote poses. ENet uses reliable control and terrain data plus compressed snapshots and separate input and proximity voice channels. This is a friends-only playtest.

Use an isolated data directory to keep playtest saves separate from personal camps. On Linux run the following checks from the project folder.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --editor --import
for test in terrain_test tests/{camp,escape,bulkhead,raids,ladder,disguises,concealment,ball,intelligence,stealth,search_party,opportunities}
do
    godot --headless -s "$test.gd" || exit 1
done
bash tests/network.sh
bash tests/network_raid.sh
bash tests/network_chase.sh
bash tests/network_intel.sh
```

Use the Windows and Linux export presets with matching templates for release builds.
