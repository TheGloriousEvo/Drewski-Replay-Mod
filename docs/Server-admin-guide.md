# From server mission to clan replay

You will handle two mission files. **The first PBO is the mission your clan plays.** It contains the recorder. **The second PBO is the replay your clan watches.** You create it after the match from the server log. Keep them in separate folders so you can tell them apart.

## 1. Install the recorder in your mission

1. On a Windows PC with Arma 3 installed, [download the Windows toolkit](https://github.com/businessdrewski-hash/Drewski-Replay-Mod/releases/latest/download/Drewski-Replay-Tools-Windows-x64.zip). In File Explorer, right-click the ZIP, choose **Extract All**, then open **Drewski Replay Tools.exe** from the extracted folder.
2. Select **Mission recorder**. Choose the editable mission's `mission.sqm`. To find it in Eden, open the mission and choose **Scenario → Open Scenario Folder**. If you received only a packed PBO, ask the mission author for the editable folder.
3. Click **Check mission**. Resolve any conflict shown in the job log. The installer backs up the files it changes beside the mission in `.drewski-replay-backups`.
4. Choose an output folder and click **Install and export PBO**. The resulting PBO is the one to run on the server.

## 2. Record the match

1. Copy that PBO into **MPMissions** inside the dedicated server's Arma installation. Select the mission in your server manager or mission rotation.
2. Start the server with its usual terrain and gameplay mods. Leave RPT logging enabled and remove `-noLogs` if present. Live players can join with the normal clan preset. The mission scripts record the round without requiring players to install the playback addon.
3. The recorder snapshots placed scenery and scans for hidden terrain once per mission. Search the server RPT for `DREWSKI_HIDDEN_TERRAIN` to see whether it finished, how many tiles it covered and the elapsed seconds. Actor recording runs during the scan. Before a clan event, run a short round, move around, end the mission normally, and complete steps 3 and 4 below. This checks the full path on your own server.
4. After the match, copy the host's `arma3server*.rpt` covering that session to the Windows PC. A dedicated server normally writes it in its configured `-profiles` directory or the server account's local application data. For a listen server, check `%LOCALAPPDATA%\Arma 3` on the host PC. Keep the original log until you have checked every round.

## 3. Convert and distribute the replay

1. Open **Drewski Replay Tools.exe → Replay converter**. Select the server RPT you copied.
2. Choose **Custom folder** and pick an empty folder for the finished replays. Leave the round selection at its default to export every recorded round, including two runs of the same mission. Click **Convert and export**.
3. Check the conversion report for incomplete rounds or missing packets. If you recorded several rounds, check that you received a replay PBO for each expected round. Preview the start, middle and end of the one you intend to share.
4. Send clan members the **finished replay PBO**, the **Arma 3 Launcher preset used in the match**, and the viewing instructions below. Keep the PBO's full filename, including the terrain suffix. Members can use the same shared viewer mod for later matches.

## Watch a replay on your own PC

1. **Install the match mods.** Import your clan's preset in **Arma 3 Launcher → Mods → Preset → Import** and let Steam finish downloading the required terrain, equipment, vehicles and other content. A vanilla recording only needs the base game and the replay mod.
2. **Enable Drewski Replay Mod.** [Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3850818884), wait for the download, and enable the mod in Arma 3 Launcher. Admins can add this item to a clan collection or export a Launcher preset with it enabled. If you prefer a local installation, the Windows release includes the same viewer. Extract the toolkit somewhere you plan to keep, choose **Viewer setup → Open mod location**, then in **Arma 3 Launcher → Mods → Local mod** select the **`@DrewskiReplayMod` folder itself**. Check that **Drewski Replay Mod** is in the loaded mods before starting the game. Restart the game if it was already running.
3. **Install the replay.** In **Viewer setup**, use **Install replay** for the finished PBO and select the singleplayer destination. Alternatively, in Steam, right-click **Arma 3 → Manage → Browse local files** and copy the PBO into the game's **Missions** folder.
4. **Watch.** Launch Arma 3 with the mods enabled. Open **Singleplayer → Scenarios**, select the replay and choose **Play**. Press **Tab** for the menus. Open **Controls** for camera and timeline keys, or double-click a name in **Players** to follow that person.

**Why the viewer mod is required.** The PBO contains the recorded round. The shared mod supplies playback animation definitions Arma must load at startup, including support for rifle pitch and seated poses. It is required even for a vanilla recording. Clan members don't need to convert the log or build an animation pack.

## Host a finished replay on a dedicated server

1. Copy the **finished replay PBO** into the replay server's **MPMissions** folder.
2. Use **Viewer setup → Copy mod and key** for the server installation. If you manage the server remotely, transfer the included `@DrewskiReplayMod` folder and put its public `.bikey` in the server's `keys` folder.
3. Enable **Drewski Replay Mod** in the server's normal **`-mod`** list alongside the original match mods. Joining viewers also need the viewer mod and match preset loaded. Restart the server after updating its mod list.
4. Select the replay mission and join its spectator slot. Each exported replay has **one spectator slot**. For multiple people to watch independently, distribute the same PBO for local singleplayer viewing.

| If you see this | Check this first |
| --- | --- |
| No recording found | Confirm the server ran the newly exported live mission and that you selected the host's log from that round. |
| Missing `DRPortableDirect` | Check that Drewski Replay Mod is **loaded** on the viewing PC and on a dedicated replay host. Restart Arma after enabling it. |
| Missing terrain, vehicles or equipment | Reload the match's original Launcher preset and allow Steam downloads to finish. |
| Replay missing from Scenarios | Check that the finished PBO is directly in the game's singleplayer **Missions** folder with its terrain suffix intact. |
