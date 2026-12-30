# Flogan’s Heroes

Fox Hearth Games • Camp 47 • 0.1.0 playtest • 1–6 players

You’re an Allied prisoner in a fictional wartime camp. Keep your cover, run a basement business and get downed airmen to safety. This is a persistent sandbox. There are no story episodes or final victory screen in this build.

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
- Get three planks from the supplies chest by the barracks door. The chest refills at midnight. E on a bunk, watchtower, bench or drying rack removes wood. Leave at least one support. Taking the last one brings it down and lands you in trouble.
- Left click in a clear area in the barracks to dig under your feet. Below ground the direction of your view picks a side, floor or ceiling. Each 3 m voxel is excavated separately. The ground is a sparse grid with finite horizontal map boundaries and no preset depth limit.
- Right click shores your current voxel with a plank, then the one you face if yours is already safe. Unsupported earth lasts up to 100 seconds. Footfalls above can bring it down much sooner. This applies to other prisoners, guards and Pickles too.
- R climbs a shaft. When there are ladders in both directions look down to descend or ahead to climb. F conceals an entrance with a plank and returns the wood when lifted. Guards can find exposed entrances during a search. If trapped, Esc offers a penalized return to camp.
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

## Keeping out of the Klink

Each real second advances one game minute. Roll call is at 09:00 and 18:00, or when camp suspicion peaks. Get to the circle in the yard within 40 seconds. Any absences prompt a search until everyone checks in or is accounted for in custody. Lights out runs from 21:00 to 06:00. Guards notice suspicious activity and investigate noises.

- E offers a bribe to Otto or Fritz. Feed Pickles a bone the same way. The mess counter has spare bones. X whistles to distract patrols. Q drinks and makes walking a challenge.
- Caught players can face 22 seconds in the Klink or a timed report at the duty counter in the northeast office. A friend can post $6 bail at the jail door. Miss extra duty and expect roll call.
- Search parties can seal exposed entrances. Hide or brace an alternate route before getting too ambitious.

## Music

Click Load Music at the title screen to choose a local MP3 up to 48 MB. The game stores the selected music locally between launches. It does not upload it or share it with peers. Alternatively place Mind-the-Floor.mp3 beside the executable. Music plays more quietly underground and during speech. Use the Esc slider to adjust it.

## Development

Open project.godot in Godot 4.8 with the Compatibility renderer. Simulation, terrain edits, time, patrols, purchases and enforcement run on the host. Clients predict local walking and interpolate remote poses. ENet uses reliable control and terrain data plus compressed snapshots and separate input and proximity voice channels. This is a friends-only playtest.

Run `godot --headless -s terrain_test.gd`, `XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/camp.gd` and `bash tests/network.sh` on Linux. Always isolate the camp test from personal saves. Use the Windows and Linux export presets with matching templates for release builds.
