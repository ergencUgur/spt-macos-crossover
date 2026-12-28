# SPT 5.x on macOS with CrossOver

**English** | [Türkçe](README.tr.md)

One script that gets [SPT](https://github.com/SP-Tushonka) (Single Player Tarkov) 5.x running on a Mac. The server runs natively on macOS; the launcher and the game run in CrossOver.

This is an unofficial community workaround. It contains no game files and no SPT files. You need your own copy of Escape from Tarkov.

## Tested on

| | |
|---|---|
| Mac | MacBook Pro, M4, 16 GB RAM |
| macOS | 27.2.1 |
| CrossOver | 26.3, D3DMetal graphics |
| SPT | 5.0.0 and 5.0.1 |

That is one machine. Other Apple Silicon Macs should need the same fixes. Intel Macs, Fika and other Wine apps are untested. Reports are welcome in Issues.

## Before you start

- SPT 5.x installed in a folder inside a CrossOver bottle, following SPT's own instructions
- The .NET 10 runtime for Windows x64 installed in that bottle (SPT needs it)
- D3DMetal selected as the bottle's graphics backend
- On Apple Silicon, Rosetta: `softwareupdate --install-rosetta`
- An internet connection for the first run

## Use it

1. Close the game, the launcher and the server.
2. Download this repository (**Code > Download ZIP**), unzip it, and open Terminal in that folder.
3. Apply the fixes:

   ```bash
   bash spt-mac.sh setup
   ```

4. Quit all applications in the bottle.
5. Start the server and keep its window open:

   ```bash
   bash spt-mac.sh server
   ```

6. Open `SPT.Launcher` in CrossOver. Do not open `SPT.Server`; that is the Windows server and it cannot start there.

The first launch of the game can show an empty screen for several minutes.

The script finds your SPT folder by itself. If it cannot, or if you have more than one install:

```bash
bash spt-mac.sh setup --spt-dir "/path/to/SPT" --bottle "BottleName"
```

`SPT` here is the folder that contains `EscapeFromTarkov.exe` and `SPT_Runtime`.

## After every SPT update

An update puts the original launcher back, so run `setup` again.

When you copy an update by hand, merge the folders. **Replace** in Finder removes the old folder first, including your mods and profiles. `ditto` merges:

```bash
ditto "/path/to/new-SPT-package" "/path/to/your/SPT"
```

Back up `SPT_Runtime/user` (profiles) and `BepInEx` (mods and their settings) first.

## What it changes

| Problem | Cause | Fix |
|---|---|---|
| Server stops with `Hosting failed to start` / `Success.` | Wine cannot attach an in-memory key to the HTTPS certificate (`CopyWithEphemeralKey`) | Run `SPT.Server.Linux.dll` on macOS with x64 .NET instead of the Windows server |
| `Unable to load shared library 'argon2_sharp_core'` | SPT ships no macOS build of this library | Add `libargon2_sharp_core.dylib` from the official `Argon2Sharp` NuGet package, same version as SPT uses |
| Launcher closes at once, with no window | Its "already running?" check wrongly answers yes under Wine | Build the launcher from its source with a 3 second wait in that check |
| `The version.dll in the game folder is not the SPT loader` (5.0.1) | Wine reports its own `version.dll` instead of the one in the game folder | Accept that answer in the launcher; the script checks the real file itself |
| `The required BattlEye service is not running` | Wine loads its own `winhttp.dll` and `version.dll`, so SPT never loads into the game | Set both to `native,builtin`, for `EscapeFromTarkov.exe` only |
| Mod settings menu has no text | Arial is missing in the bottle | Copy Arial from your own macOS |

The script does not delete anything. It:

- replaces `SPT.Launcher.exe` and keeps the first one as `SPT.Launcher.original-<version>.exe`
- adds `libargon2_sharp_core.dylib` to `SPT_Runtime`
- adds two registry values and four font files to the bottle
- installs .NET 10 in `~/.dotnet-sdk10` and `~/.dotnet-x64`, apart from any other .NET you have

If the launcher source changes so that a fix no longer fits, or if the build fails, the script stops and leaves your launcher as it was.

<details>
<summary>Why the launcher thinks it is already running</summary>

At startup the .NET runtime queues a special user-mode APC to its own thread, to see whether Windows supports it. Under Wine it stays pending until the thread's first alertable wait. In the launcher that is `mutex.WaitOne(0)`. The wait returns early with `WAIT_IO_COMPLETION`, and because the timeout is 0, .NET reports a timeout instead of trying again. The launcher takes that as "another instance owns the mutex" and exits. With a timeout above zero, .NET retries and gets the mutex.

This explanation comes from the .NET and launcher source code and one CrossOver log.

</details>

## If it does not work

- **`STOPPED` or `WARNING`:** open an issue with the Terminal output.
- **The launcher opens but the game does not start:** look at the end of `SPT_Runtime/user/logs/Launcher.log`.
- **The game starts but mods do not load:** look at `BepInEx/LogOutput.log`. If the file is missing, SPT did not load into the game; run `setup` again and check step 4.
- **Undo the launcher:** copy `SPT.Launcher.original-<version>.exe` over `SPT.Launcher.exe`.

Logs contain your macOS user name in file paths. Remove it before you post them.

Please do not take problems with this setup to the SPT team. They do not support it, and the launcher here is modified.

## Notes

- For SPT's offline game only. It does not make the live, online game work on a Mac, and it does nothing to BattlEye.
- Not affiliated with SPT, Battlestate Games or CodeWeavers.
- The launcher is built on your Mac from [SPT's source](https://github.com/SP-Tushonka/launcher), which has its own NCSA license. The files in this repository are under the [MIT License](LICENSE).
