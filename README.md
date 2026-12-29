# Sunrift

A desert real-time strategy game: deploy your builder, raise a base on the rock, mine ember from the dunes
and break the rival house. Four houses, three maps, skirmish against the computer and games over a local network.

It runs on its own. No other game's files are needed.

## Install

Take the newest version from [Releases](https://github.com/zasosa/Dune-2026/releases).

| System | File | Note |
| --- | --- | --- |
| Windows 10/11 | `Sunrift-…-windows-setup.exe` | Windows may warn about an unknown publisher: **More info**, then **Run anyway**. |
| macOS 11 or newer | `Sunrift-…-macos.dmg` | Drag Sunrift to Applications. The first time, macOS blocks it: open **System Settings, Privacy & Security** and choose **Open Anyway**. |
| Linux | `Sunrift-….AppImage` or `.deb` | Make the AppImage executable, then open it. |

The installers are not signed with a paid certificate, which is why Windows and macOS ask.

## First minutes

1. **Play, Skirmish, Start Game.**
2. Click the Mobile Yard, then click it again to deploy it.
3. Build a Steam Plant, a Refinery (it comes with a harvester), a Barracks and a Works.
4. Pick finished buildings from the side panel and place them on rock, near your base.

## Build it yourself

`game/` holds the rules, maps, pictures, sounds and the scripts that make them. `engine/` is the program.

```
pip install numpy pillow scipy
python game/tools/build_data.py SunriftData
cd engine && cargo build --release --locked --bin vera20k
```

Put `SunriftData` beside the program and start it. `.github/workflows/build.yml` makes the installers.

## Origin and licence

Sunrift is **based on [VERA20K](https://github.com/YuriPlanet/vera20k)** and is a **changed version** of it.
It is not VERA20K, and its authors neither made nor endorse Sunrift. See [NOTICE.md](NOTICE.md) for the changes,
credits and licences. The program is free software under the [GNU GPL version 3](engine/LICENSE-GPL).
