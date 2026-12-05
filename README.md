# Drewski Replay Mod

## Description

Drewski Replay Mod lets you revisit an Arma 3 operation from another player's perspective. Follow a player, move the camera freely, or scrub the timeline to see what happened elsewhere during the match. Server admins add the recorder to a mission before play, then convert the server log into one playable Arma mission file (`.pbo`) per round to share with the group.

## Installation

**I want to…**

- [Record a mission and share the replay](#record-a-mission-and-share-it) — I’m preparing an operation for my group.
- [Watch a replay](#watch-a-replay) — I already have a replay file (`.pbo`).

### Record a mission and share it

1. Download the Windows toolkit, extract the ZIP, and open **Drewski Replay Tools.exe**. [Download the Windows toolkit](https://github.com/businessdrewski-hash/Drewski-Replay-Mod/releases/latest/download/Drewski-Replay-Tools-Windows-x64.zip)
2. Before the operation, open **Mission recorder**, select your editable mission’s `mission.sqm`, and choose **Install and export PBO**. Run that mission on your server.
3. After the operation, open **Replay converter**, select the host’s log (`.rpt`), and choose **Convert and export**. Send the finished replay PBO to your group. [Step-by-step server admin guide](docs/Server-admin-guide.md)

### Watch a replay

1. Subscribe to the viewer and enable it in Arma 3 Launcher alongside the mods used in the match. For clans, add it to your usual **operation mod preset** so everyone can use that same mod list afterward. [Get the viewer on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3850818884)
2. In Steam, right-click **Arma 3 → Manage → Browse local files**. Copy the replay `.pbo` into the **Missions** folder, then launch the game and open **Singleplayer → Scenarios**. [Full viewing instructions](docs/Server-admin-guide.md#watch-a-replay-on-your-own-pc)

For camera controls and conversion options, see the [toolkit guide](docs/Using%20the%20toolkit.md).

## Working on the source

Start with the function map to find the owner of a menu, capture field, conversion step or playback behavior. Use the validation guide to run the matching check.

| Directory | Responsibility |
| --- | --- |
| `app/` | Desktop UI and job selection |
| `recorder/` | Mission installation and live capture |
| `producer/` | Log decoding, animation preparation, mission export and in-game replay scripts |
| `viewer/` | Shared Arma addon, build inputs and engine fixtures |
| `scripts/` | Packaging, runtime setup and installation helpers |
| `validation/` | Test guide, desktop workflow test and replay UI probe |
| `docs/` | User guide, function map, build steps and third-party notices |

[Function map and build steps](docs/Maintenance.md) · [Validation guide](validation/README.md) · [Third-party notices](docs/Third-party%20notices.md)
