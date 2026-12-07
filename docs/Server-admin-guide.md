# Record a clan operation and share the replay

**Server admins:** Install the recorder addon once on your dedicated server, run your usual missions, and convert the server log afterward.

**Clan members:** If someone sent you a finished replay, skip to [Watch a replay on your own PC](#watch-a-replay-on-your-own-pc). You can watch with Arma 3, the shared viewer mod and the mods from the match. Only the admin needs the Windows toolkit.

## Before the operation

**Set up the clan mod preset once.** A *mod preset* is the list of mods Arma 3 Launcher enables together. Subscribe to [Drewski Replay Mod on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3850818884), enable it alongside the usual operation mods, and save the mod preset. Use the preset export option to share its HTML file with the clan. Members can then select the same mod preset for the match and the replay. The viewer supplies playback animations, even when the original mission used only vanilla Arma 3.

1. **Get the toolkit.** [Download the Windows toolkit ZIP](https://github.com/businessdrewski-hash/Drewski-Replay-Mod/releases/latest/download/Drewski-Replay-Tools-Windows-x64.zip). In File Explorer, right-click the downloaded ZIP, choose **Extract All**, then open **Drewski Replay Tools.exe** in the extracted folder. The converter needs access to an installed Arma 3 game folder for its animation files.
2. **Build the addon.** In the toolkit’s **Mission recorder** page, choose a **Recorder addon destination** and click **Build server addon**. Open the addon folder and upload the whole `@DrewskiReplayRecorder` folder to the server’s Arma 3 installation. On rented servers, use the host’s file manager.
3. **Enable it on the server.** Add `-serverMod=@DrewskiReplayRecorder` to the server launch options. If you already have a `-serverMod` list, append `@DrewskiReplayRecorder` to that list with a semicolon. Keep RPT logging enabled by removing `-noLogs` if present. Restart the server. Players and headless clients can join with their usual mods. [Arma 3 startup parameters](https://community.bistudio.com/wiki/Arma_3%3A_Startup_Parameters#serverMod)
4. **Run your usual mission.** The recorder starts automatically and writes `DREWSKI_SERVER_RECORDER` to the server RPT. Missions that already contain `bellum\init.sqf` continue to use their embedded recorder. Generated replay missions are skipped. Try a short round and end it normally before converting the log.

The server addon samples movement and state visible to the server. Use the [embedded recorder](Using%20the%20toolkit.md#embed-the-recorder-in-a-mission) for Eden, hosted multiplayer, or details available only on the owning machine, such as a remote player’s shot and projectile trace.

## After the operation

1. **Get the host’s log.** An RPT is Arma’s log file. Choose the log from the server run that hosted the match. Its filename can be dated earlier than the mission if the server was already running. Keep the whole file, even if the mission ran twice.
   - **Dedicated server:** Look for the matching `arma3server*.rpt`. Check the host’s logs panel or the folder named by the server’s `-profiles` launch option. On a Windows server with the default location, check `%LOCALAPPDATA%\Arma 3` under the account that runs the server.
   - **Hosted from the in-game multiplayer menu:** On the PC that hosted, paste `%LOCALAPPDATA%\Arma 3` into File Explorer’s address bar and find the `Arma3*.rpt` for that session.
2. **Convert the log.** If the converter runs on the host, open the RPT there. Otherwise, copy the whole RPT to the computer running the converter. In **Drewski Replay Tools.exe → Replay converter**, select that file, choose **Custom folder**, and pick an empty output folder. Click **Convert and export**. By default you get one **replay PBO per recorded round**. Check the report for incomplete rounds and keep the RPT until you’ve checked the replays.
3. Click **Open export folder**. **Send the file ending in `.pbo`** to your clan and keep its full filename. The adjacent `.pbo.json` file is the conversion report. Tell members which operation mod preset to select, and include the preset for anyone who missed the match.

## Watch a replay on your own PC

1. In **Arma 3 Launcher → Mods**, select the clan’s **mod preset for that operation**. If the admin sent you a preset file, choose **Preset → Import**. If the mod preset is missing the viewer, [subscribe to Drewski Replay Mod](https://steamcommunity.com/sharedfiles/filedetails/?id=3850818884) and enable it under **Mods**. Let Steam finish downloading before you launch.
2. In your **Steam Library**, right-click **Arma 3 → Manage → Browse local files**. Open **Missions** in that folder (create it if needed) and copy the replay PBO directly into it. For example, an Altis replay might end up at `Arma 3\Missions\Replay.Altis.pbo`.
3. Launch Arma 3 and open **Singleplayer → Scenarios**. Select the replay and click **Play**. Press **Tab** for replay menus and controls.

**Received a mission folder containing `mission.sqm`?** If you put that folder in your Arma profile’s `missions` folder under Documents, it may appear only in the Eden Editor. From the main menu, choose **Editor**, select the mission’s terrain, then use **Scenario → Open** to load it. Choose **Play → Play in Singleplayer** to watch.

## If something goes wrong

| Symptom | First thing to check |
| --- | --- |
| Converter finds no recording | Check that the server loaded the addon with `-serverMod` and that you selected its RPT from that session. |
| Missing `DRPortableDirect` | Enable Drewski Replay Mod in the Launcher and restart Arma. |
| Missing map, vehicles or equipment | Select the original match’s mod preset and let Steam finish downloading its mods. |
| Replay missing from Scenarios | Check that the PBO is directly in the game’s **Missions** folder and still has its original filename. |

For local addon installation and other export options, see the [toolkit guide](Using%20the%20toolkit.md).
