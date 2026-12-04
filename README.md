# Drewski Replay Mod

Install the recorder into an Arma 3 mission, convert the host's recording and watch each round as a playable scenario.

**[Subscribe to Drewski Replay Mod on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3850818884)** to watch a replay or add the viewer to a clan mod collection. Enable it in Arma 3 Launcher alongside the original match preset.

**[Download the Windows toolkit](https://github.com/businessdrewski-hash/Drewski-Replay-Mod/releases/latest/download/Drewski-Replay-Tools-Windows-x64.zip)** and extract the entire ZIP before opening **Drewski Replay Tools.exe**.

- **Hosting a match?** Follow the [server admin guide](docs/Server-admin-guide.md) from installing the recorder through sending the finished replay to your clan.
- **Received a replay?** Follow [Watch a replay on your own PC](docs/Server-admin-guide.md#watch-a-replay-on-your-own-pc). You need the replay PBO, the shared Drewski Replay Mod loaded in Arma 3 Launcher, and the original terrain and content mods.
- **Looking for controls or conversion options?** See the [toolkit guide](docs/Using%20the%20toolkit.md).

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
