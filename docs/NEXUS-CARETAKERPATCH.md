# Nexus Mods page: Caretaker Patch

Text for the Nexus Mods upload form. The description is in Nexus BBCode.

## Name
Caretaker Patch - Unofficial Bug Fixes

## Version
0.10.0

## Category
Miscellaneous (the category the other mods for this game use)

## Summary (max 255 characters)
Unofficial patch with 56 small fixes: reward pods and rocket cargo no longer lose items, the photo drone follows Invert Y, Transfer Gates no longer stay busy, quests count what you did before, wrong explosions, swapped texts. No settings. Needs UE4SS.

## File
`Release\CaretakerPatch-0.10.0.zip`. File name on Nexus: **Caretaker Patch**, category **Main Files**.

## Image
`Release\CaretakerPatch-image-16x9.jpg`, header `Release\CaretakerPatch-header.png`

## Requirements
- UE4SS v4.0.0: https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0

## Page
https://www.nexusmods.com/thelastcaretaker/mods/613 (published 2026-12-31)

## Permissions
Custom: GPL-3.0, with the credits from THIRD-PARTY.md.

## Tags
Bug Fixes. AI-generated content tags, as on the earlier mods.

## Description (BBCode)

```
[size=5][b]Caretaker Patch[/b][/size]

An unofficial patch for mistakes in the game's own data and logic: a wrong link, a number that doesn't match its description, a missing entry in a list. It adds no new content and doesn't rebalance anything. No keys, no settings.

A fix only applies while the game still has the exact wrong value. If an update or another mod has already changed it, the patch leaves it alone.

Made for game build [b]27464364[/b].

[size=4][b]Found a bug in the game?[/b][/size]
Send me as many as you come across and I'll try to fix them in this mod. Post them in the comments or the Bugs tab, or [url=https://github.com/AgentKush/LastCaretaker-mods/issues]on GitHub[/url]. Say what happened, what you expected, where you were or which item it was, and how to make it happen again if you know. A screenshot helps.

[size=4][b]What it fixes[/b][/size]

[b]Items and loot[/b]
[list]
[*]The last nugget of a [b]rutile vein[/b] drops when you mine it out or blow it up, as with other ores. [i](tested in play)[/i]
[*]An empty small [b]diesel[/b], petrol, fresh water or oxygen container leaves its own empty container behind, not an empty battery. [i](tested in play)[/i]
[*]The [b]Star Child[/b] log is no longer handed out a second time as a separate log with the same text.
[*]A rocket's [b]reward pod[/b] keeps everything it brings. Before, whatever went over the weight limit of its boxes was lost without a word: with 1,000 seeds on board, 250 were gone. [i](tested in play)[/i]
[*][b]Rocket cargo[/b] that still moves at the launch counts. Before, loose cargo that hadn't come to rest was destroyed without being counted. That goes for human pods too: each one lost also took its part of the reward pod with it. [i](tested in the game with the launch steps run by hand)[/i]
[*]Rocket cargo meant for a committee goes to the right committee in every language. Before, outside English the reward was held for a committee that doesn't exist. [i](tested in German, Japanese and English, up to the reward being held)[/i]
[/list]

[b]Machines and rockets[/b]
[list]
[*]A [b]Quantum Duplicator[/b] or Entanglement Lens attached halfway through a craft copies the item being made. Before, it could use up a charge and copy nothing. [i](tested in play)[/i]
[*]An enhancer you moved to another fabricator stays locked during a craft when you cancel one on the old fabricator. Before, that unlocked it. [i](tested in play)[/i]
[*]A [b]Transfer Gate[/b] you built no longer stays "busy" for good. It happened when you saved with a link open between two of your gates and loaded that save far away from both. [i](tested in play)[/i]
[*]A [b]rocket door[/b] saved open comes back fully open. Before, it came back less than half open. [i](tested in play)[/i]
[*]The [b]rocket console[/b] shows for each fuel line by itself whether it's connected, and notices within a few seconds when you plug one in or pull it out. Before, it showed the first line's state for all three and didn't update. [i](tested in play)[/i]
[*]The [b]Recovery Grinder[/b] carries on within a few seconds when it gets stuck on an item for good. A rounding error left a tiny rest of work that never ran out. If yours still stops with a full oil tank, please report it. [i](tested in play)[/i]
[*]A [b]DataFreight filter[/b] connected to your ship no longer pulls the paint off it. Paint it already took has to be put back by hand. [i](tested in play)[/i]
[/list]

[b]Gear[/b]
[list]
[*]The green [b]Night Sight[/b] picture goes away with the goggles. Before, it could stay on the screen without them. [i](seen and fixed in the game, but with a test command, not by taking them off by hand)[/i]
[*]The [b]photo drone[/b] follows your Invert Y, Invert X and sensitivity settings. Before, it ignored them. [i](tested in the game with mouse settings; not with a controller)[/i]
[*]The [b]boom box[/b] plays at the volume you set, also after loading. Before, it went back to full volume. [i](tested in play)[/i]
[/list]

[b]The world around you[/b]
[list]
[*][b]F.E.L.I.S.[/b] no longer turns on you after a few stray hits. Before, it added up all the damage you did to it, never forgot it, and attacked once that passed 100. [i](threat tested in play)[/i]
[*]The [b]Aleppo Pine[/b] also makes oxygen in its fourth growth stage. [i](tested in play)[/i]
[*][b]Heavy rain and storms[/b] have their own sounds again. [i](tested in the game with the weather set by hand)[/i]
[/list]

[b]Quests[/b]
[list]
[*][b]First Roots[/b] moves on as soon as any seed in a small Eden seed bed grows. Before, it only looked at the first one it found, so a second seed could be growing and the task stayed open. [i](the quest's check tested in the game, not the whole quest)[/i]
[*][b]First Roots[/b] also counts an Eden frame and a growing bed that you built before it asked for them. Before, they didn't count, and the frame can't be taken down to build it again. [i](the quest's check tested in the game, not the whole quest)[/i]
[*]The quests [b]Cognitive Resilience[/b] and [b]Culture and Memory[/b] count samples you sent before they began. [i](the quest's check tested in the game, not the whole quest)[/i]
[*]A [b]rocket delivery[/b] made before its quest began counts while its reward is still held. [i](the quest's check tested in the game, not the whole quest)[/i]
[*][b]True Choices[/b] also counts a launched human grown with the Gold Standard memory. [i](the quest tested in the game with a test human, not one grown in a pod)[/i]
[/list]

[b]Explosions[/b]
[list]
[*]A destroyed fresh water barrel bursts like water and a battery barrel with electricity, not like petrol. [i](tested in play)[/i]
[*]These no longer explode like a big gas tank when destroyed: conveyor junction, item filter, item request, stock controller, dehumidifier and vacuum (DataFreight Converter). [i](item filter and dehumidifier tested in play)[/i]
[/list]

[b]Texts[/b]
[list]
[*]The Charge Injector says 25% power and 25% health, which is what it really uses and gives.
[*]The pear and its seed had each other's descriptions, and a grown pear tree is called "Pear Tree", not "Orchard Seed".
[*]The Thick Mounted Data Cable skill says it carries data, not gas.
[*]The transfer gate and electric heater blueprints have their proper names and descriptions.
[*]"NDNs Node 210,-2" is written like the other nodes.
[*]Typos in the DataFreight Converter description, the survival guide and a seed vault terminal message.
[*]The binoculars and their skill say anomalies, not "animalities".
[*]Typos in the Seed of the Future quest and the save export message.
[/list]

The fixes marked [i]tested in play[/i] were tried in the game with and without the patch. The others were checked against the game's data, and most of them read back in the running game. If one doesn't work for you, tell me in the comments. Some text fixes only work with the game in English.

[b]Looking for The Forbidden Fruit's pears?[/b] The item is called "Child of the Orchard".

[size=4][b]Install[/b][/size]
[list=1]
[*]Install [url=https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0]UE4SS v4.0.0[/url] into [i]Voyage\Voyage\Binaries\Win64[/i] in your Steam library (the folder with VoyageSteam-Win64-Shipping.exe). If you use Caretakers Multiplayer you already have it.
[*]Extract this mod's zip into that same folder. It lands in [i]ue4ss\Mods\CaretakerPatch[/i].
[*]Start the game.
[/list]
To see what it did, open [i]ue4ss\UE4SS.log[/i] and look for "CaretakerPatch".

[size=4][b]Uninstall[/b][/size]
Delete [i]ue4ss\Mods\CaretakerPatch[/i].

[size=4][b]Good to know[/b][/size]
[list]
[*][b]It doesn't write to your save files or the game's files.[/b] Everything is changed in memory each time you play. Items you got while playing with it are ordinary items and stay, a gate it freed stays free once you save, the ship's paint is saved the way the game does it, a cargo reward it moved to the right committee stays there, and a reward pod's boxes can hold more than their weight limit.
[*][b]Multiplayer:[/b] tested together with Caretakers Multiplayer on the host's PC only. Not tested with other players connected. Without that mod it was tested in a new world.
[*]After a game update it may have less to do, or need an update itself.
[*]It contains two small DLLs. Neither goes online, and the full source is on GitHub.
[/list]

[size=4][b]Source[/b][/size]
[url=https://github.com/AgentKush/LastCaretaker-mods]github.com/AgentKush/LastCaretaker-mods[/url] (GPL-3.0)

Fan-made; not connected with the makers of the game.
```
