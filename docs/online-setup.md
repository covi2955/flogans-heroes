# Internet camps for Flogan’s Heroes

A player’s game runs the camp and owns its save. Epic Online Services (EOS) handles discovery, device sign-in and peer connections, with relays available if a direct connection fails. Leaving as host ends the session. LAN and direct IP work without installing anything below.

## Configure a playtest product

1. In the [Epic Developer Portal](https://dev.epicgames.com/portal), use your organization and product or create them. Review the [Game Services agreement](https://onlineservices.epicgames.com/licensing) and applicable SDK distribution terms before using the SDK. Choose a sandbox and deployment for this test.
2. Under **Product Settings → Clients**, create a [client policy](https://dev.epicgames.com/docs/epic-online-services/eos-fundamentals/client-and-client-policy/client-policy-guide) for a player-hosted game. Use the **Peer2Peer** preset with **User Required** enabled, or restrict a custom policy to Connect, Lobbies and P2P. Create a client with this policy. Check that the test deployment allows your testers.
3. Put the five values below in a local `eos.cfg` at the project root. Replace every empty string using the product settings and client details. Keep the quotes. All devices need the same product, sandbox, deployment and game version.

```ini
[eos]
product_id=""
sandbox_id=""
deployment_id=""
client_id=""
client_secret=""
```

**Players can read credentials in a distributed game.** Use only credentials issued to this untrusted game client. Never use a trusted server, admin or store publishing credential. Keep the local config out of Git, chat, screenshots and build logs. For local testing, a Godot `user://eos.cfg` overrides the project copy. Remove old overrides before testing a packaged build.

[Device ID](https://dev.epicgames.com/docs/epic-online-services/eos-fundamentals/connect-interface/connect-reference) lets a player sign in without linking an Epic Games account. This identity is tied to local device data and may be lost on reinstall. It does not back up a camp.

## Test from the editor

With Godot 4.8 and Python 3.9 or later, close the editor and run from the repository root.

```sh
python3 tools/setup_online.py
godot --headless --import
```

The installer checks the SHA-256 of the [GD-EOS 0.8.1 release](https://github.com/Daylily-Zeleen/GD-EOS/releases/tag/v0.8.1), installs only the Windows and Linux x86-64 and Android 64-bit runtime files and copies `online/eos_directory.gd` into the ignored addon folder. You can pass `--archive /path/to/GD-EOS-v0.8.1-min-godot-4.3.zip` to either installer command. The AOOLU variant has a different API. Rerun both commands after updating the source to refresh the adapter. Use a clean checkout without the addon for standard offline-capable builds.

## Package an Internet build

From a Git checkout with the public game client `eos.cfg` in the project root, run the following commands. This also works without installing in the editor first.

```sh
python3 tools/setup_online.py --configure-export
# Run this step for the Linux x86-64 build on a Linux build machine.
bash tools/prepare_linux_online.sh
cd build/online
godot --headless --import
mkdir build
godot --headless --export-release Windows build/FlogansHeroes.exe
godot --headless --export-release Linux build/FlogansHeroes.x86_64
```

The Linux preparation step uses GCC, Ninja, curl and standard GNU tools to build a [pinned polyfill-glibc revision](https://github.com/corsix/polyfill-glibc/tree/e8107d6b05aab7dfe1f52ff3d362c15909cb03ff). It checks the source archive and both input and output hashes. It updates only the staged GD-EOS bridge so Debian 12 (glibc 2.36) can load it. The original GD-EOS 0.8.1 bridge requires glibc 2.38 even though the game itself starts on older versions. Skip this step for Windows or Android alone. For an offline build, pass the pinned source tarball as the script’s first argument.

The installer stages tracked project files, the runtime, the public client configuration and separate export settings under `build/online`. It leaves your normal presets unchanged. Move the previous staging directory out of the project before generating another. Use matching Godot export templates. Package the executable, PCK and all generated native libraries together. Include the GD-EOS license from `addons/gd-eos/LICENSE`. A pack-only export does not copy the libraries.

For Chromebook, open the **staged** project. Configure Android signing, install the [Godot 4.8 Gradle template](https://docs.godotengine.org/en/4.8/tutorials/export/android_gradle_build.html) from **Project → Setup Android Build**, then export **Chromebook**. Keep the default template location. The staged export plugin sets up the [Android SDK](https://dev.epicgames.com/docs/epic-online-services/platforms/android) libraries, login scheme and launcher initialization. This preset targets Android 8 or newer on arm64 and x86-64 devices. The normal APK retains its existing architecture support. Verify the APK on a physical Chromebook before release.

## Check the Linux package

Extract the complete ZIP on a clean Debian 12 x86-64 system. In that folder, run `ldd -r ./libgdeos.linux.x86_64.so` and check for missing libraries, unresolved symbols or version errors. Launch the game, open Find a Camp and select Internet. Look Up and Refresh should be enabled even if the network is down. A connection error after this point is separate from library loading. Check that a missing shared library produces a specific message and leaves LAN and Direct IP usable.

## Verify on two devices

- Start **Internet** on separate devices with distinct device identities. Host a public two-player camp. Check the second device can see the name, day and security level, join and receive the same camp state.
- Run a second test with an unlisted camp and a unique game password. Confirm it stays out of the normal list. Share the host’s eight-character code privately. Test a bad password followed by the correct one.
- Test from different networks without opening a game port. Check disconnect, rejoin, host departure and reopening the save. A successful LAN test does not verify [EOS peer connectivity](https://dev.epicgames.com/docs/epic-online-services/multiplayer/nat-p2p-interface/p2p-guide/p2p-intro).
