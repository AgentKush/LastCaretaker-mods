# The Last Caretaker mods

Mods for [The Last Caretaker](https://store.steampowered.com/app/1783560/), run by the UE4SS mod loader.

| Mod | What it does |
|---|---|
| [Caretaker Patch](#caretaker-patch) | Unofficial patch: 56 small fixes for bugs in the game |

Fan-made; not connected with the makers of the game.

## Caretaker Patch

An unofficial patch for mistakes in the game's own data and logic: a wrong link, a number that doesn't match
its description, a missing entry in a list. It adds no new content and doesn't rebalance anything.
Made for game build **27464364**.

**Download:** [Nexus Mods](https://www.nexusmods.com/thelastcaretaker/mods/613)

A fix only applies while the game still has the exact wrong value. If an update or another mod has already
changed it, the patch leaves it alone.

**Found a bug in the game? Send me as many as you come across** and I'll try to fix them in this mod:
[open an issue](https://github.com/AgentKush/LastCaretaker-mods/issues). Say what happened, what you expected,
where you were or which item it was, and how to make it happen again if you know. A screenshot helps.

### What it fixes

**Items and loot**
- The last nugget of a **rutile vein** drops when you mine it out or blow it up, as with other ores. *(tested in play)*
- An empty small **diesel**, petrol, fresh water or oxygen container leaves its own empty container behind, not
  an empty battery. *(tested in play)*
- The **Star Child** log is no longer handed out a second time as a separate log with the same text.
- A rocket's **reward pod** keeps everything it brings. Before, whatever went over the weight limit of its boxes was
  lost without a word: with 1,000 seeds on board, 250 were gone. *(tested in play)*
- **Rocket cargo** that still moves at the launch counts. Before, loose cargo that hadn't come to rest was destroyed
  without being counted. That goes for human pods too: each one lost also took its part of the reward pod with it. *(tested in the game with the launch steps run by hand)*
- Rocket cargo meant for a committee goes to the right committee in every language. Before, outside English the reward was
  held for a committee that doesn't exist. *(tested in German, Japanese and English, up to the reward being held)*

**Machines and rockets**
- A **Quantum Duplicator** or Entanglement Lens attached halfway through a craft copies the item being made.
  Before, it could use up a charge and copy nothing. *(tested in play)*
- An enhancer you moved to another fabricator stays locked during a craft when you cancel one on the old
  fabricator. Before, that unlocked it. *(tested in play)*
- A **Transfer Gate** you built no longer stays "busy" for good. It happened when you saved with a link open
  between two of your gates and loaded that save far away from both. *(tested in play)*
- A **rocket door** saved open comes back fully open. Before, it came back less than half open. *(tested in play)*
- The **rocket console** shows for each fuel line by itself whether it's connected, and notices within a few seconds
  when you plug one in or pull it out. Before, it showed the first line's state for all three and didn't update.
  *(tested in play)*
- The **Recovery Grinder** carries on within a few seconds when it gets stuck on an item for good. A rounding error left a
  tiny rest of work that never ran out. If yours still stops with a full oil tank, please report it. *(tested in play)*
- A **DataFreight filter** connected to your ship no longer pulls the paint off it. Paint it already took has to be put
  back by hand. *(tested in play)*

**Gear**
- The green **Night Sight** picture goes away with the goggles. Before, it could stay on the screen without them.
  *(seen and fixed in the game, but with a test command, not by taking them off by hand)*
- The **photo drone** follows your Invert Y, Invert X and sensitivity settings. Before, it ignored them. *(tested in
  the game with mouse settings; not with a controller)*
- The **boom box** plays at the volume you set, also after loading. Before, it went back to full volume. *(tested in
  play)*

**The world around you**
- **F.E.L.I.S.** no longer turns on you after a few stray hits. Before, it added up all the damage you did to
  it, never forgot it, and attacked once that passed 100. *(threat tested in play)*
- The **Aleppo Pine** also makes oxygen in its fourth growth stage. *(tested in play)*
- **Heavy rain and storms** have their own sounds again. *(tested in the game with the weather set by hand)*

**Quests**
- **First Roots** moves on as soon as any seed in a small Eden seed bed grows. Before, it only looked at the first one it
  found, so a second seed could be growing and the task stayed open. *(the quest's check tested in the game, not the
  whole quest)*
- **First Roots** also counts an Eden frame and a growing bed that you built before it asked for them. Before, they
  didn't count, and the frame can't be taken down to build it again. *(the quest's check tested in the game, not the
  whole quest)*
- The quests **Cognitive Resilience** and **Culture and Memory** count samples you sent before they began. *(the
  quest's check tested in the game, not the whole quest)*
- A **rocket delivery** made before its quest began counts while its reward is still held. *(the quest's check tested
  in the game, not the whole quest)*
- **True Choices** also counts a launched human grown with the Gold Standard memory. *(the quest tested in the game with a
  test human, not one grown in a pod)*

**Explosions**
- A destroyed fresh water barrel bursts like water and a battery barrel with electricity, not like petrol. *(tested in play)*
- These no longer explode like a big gas tank when destroyed: conveyor junction, item filter, item request,
  stock controller, dehumidifier and vacuum (DataFreight Converter). *(item filter and dehumidifier tested in play)*

**Texts**
- The Charge Injector says 25% power and 25% health, which is what it really uses and gives.
- The pear and its seed had each other's descriptions, and a grown pear tree is called "Pear Tree", not
  "Orchard Seed".
- The Thick Mounted Data Cable skill says it carries data, not gas.
- The transfer gate blueprint has its own name and description instead of the electric heater's, and the
  electric heater blueprint has its full name.
- "NDNs Node 210,-2" is written like the other nodes, in its name, on its marker and on the map.
- Typos in the DataFreight Converter description, the survival guide's battery text and a seed vault terminal
  message ("Authorizarion").
- The binoculars and their skill say anomalies, not "animalities".
- Typos in the Seed of the Future quest and the save export message.

The fixes marked *tested in play* were tried in the game with and without the patch. The others were checked
against the game's data, and most of them read back in the running game. If one doesn't work for you, please
[open an issue](https://github.com/AgentKush/LastCaretaker-mods/issues).

Some of the text fixes only work with the game in English.

**Looking for The Forbidden Fruit's pears?** The item is called "Child of the Orchard".

### Install
1. Install [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) into
   `Voyage\Voyage\Binaries\Win64` in your Steam library (the folder with `VoyageSteam-Win64-Shipping.exe`).
   If you use Caretakers Multiplayer you already have it.
2. Extract the Caretaker Patch zip into that same folder. It lands in `ue4ss\Mods\CaretakerPatch`.
3. Start the game. There are no keys or settings.

To see what it did, open `ue4ss\UE4SS.log` and look for `[CaretakerPatch]`.

### Uninstall
Delete `ue4ss\Mods\CaretakerPatch`.

### Good to know
- **It doesn't write to your save files or the game's files.** Everything is changed in memory each time you play. Items you
  got while playing with it are ordinary items and stay, a gate it freed stays free once you save, the ship's
  paint is saved the way the game does it, a cargo reward it moved to the right committee stays there, and a
  reward pod's boxes can hold more than their weight limit.
- **Multiplayer:** tested together with [Caretakers Multiplayer](https://github.com/Bemno/Caretakers-Multiplayer)
  on the host's PC only. Not tested with other players connected.
  Without that mod it was tested in a new world.
- **After a game update** it may have less to do, or need an update itself.
- It also guards against one crash seen with UE4SS, where a hook's code loses its permission to run. If that
  happens, the patch gives the permission back and writes a line in the log.

### What is in it
| File | What it is |
|---|---|
| `Scripts\*.lua` | Reads the values, writes the fixes. Plain text |
| `dlls\lcp_core.dll` | The list of fixes and the decision whether to apply one, written in [Blood](https://github.com/anomalyco/blood) |
| `dlls\main.dll` | Joins the two, and holds the crash guard. C++ |

Neither DLL goes online.

### Build it yourself
The source is in [`src/CaretakerPatch`](src/CaretakerPatch). You need PowerShell 7, Python 3, the Visual Studio C++
build tools, Blood 0.0.28 with LLVM, and a checkout of [meigrafd's Caretakers Multiplayer](https://github.com/meigrafd/Caretakers-Multiplayer) (for its build helper). Copy
`src/paths.example.ps1` to `src/paths.ps1`, fill in your folders, then:

```powershell
./src/Build-CaretakerPatch.ps1
```

```powershell
./Tools/Package.ps1
```

With `-Check` the build also compares the fixes with your own JSON export of the game's data and runs the tests,
which need that export and the UE4SS source. No game files are in this repo.

## Licence
[GPL-3.0](LICENSE). Parts from others are listed in [THIRD-PARTY.md](THIRD-PARTY.md).

## Support
The mods are free. If you want to say thanks: [Buy Me a Coffee](https://buymeacoffee.com/agentkush).
