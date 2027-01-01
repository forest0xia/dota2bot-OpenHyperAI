## Quick Install Scripts

These scripts create a symbolic link from the Steam Workshop download folder to the Dota 2 vscripts/bots folder. This lets the bot scripts load correctly in Custom Lobbies with **Local Host** server.

### Available Scripts

| File                         | OS      | Language |
| ---------------------------- | ------- | -------- |
| `quick-install-oha.bat`      | Windows | English  |
| `quick-install-oha-cn.bat`   | Windows | Chinese  |
| `quick-install-oha-mac.sh`   | macOS   | English  |
| `quick-install-oha-linux.sh` | Linux   | English  |

---

## Usage — Windows

1. In Dota 2, subscribe to **Open Hyper AI** in the Steam Workshop. Wait for the download to complete.
2. Navigate to folder: `Steam\steamapps\workshop\content\570\3246316298\Install-to-vscript`
3. Double-click `quick-install-oha.bat` to install.

**Finding the folder:** Right-click Dota 2 in your Steam Library → Properties → Installed Files → Browse. This opens `Steam\steamapps\common\dota 2 beta`. In the address bar, replace `common\dota 2 beta` with `workshop\content\570\3246316298\Install-to-vscript` and press Enter.

---

## Usage — macOS

1. Subscribe to **Open Hyper AI** in the Steam Workshop and wait for download.
2. Open Terminal.
3. Navigate to the script folder:
    ```bash
    cd ~/Library/Application\ Support/Steam/steamapps/workshop/content/570/3246316298/Install-to-vscript
    ```
4. Make it executable and run it as your normal user (no `sudo` needed):
    ```bash
    chmod +x quick-install-oha-mac.sh
    ./quick-install-oha-mac.sh
    ```

---

## Usage — Linux

1. Subscribe to **Open Hyper AI** in the Steam Workshop and wait for download.
2. Open a terminal.
3. Navigate to the script folder (common Steam locations):
    ```bash
    # Try one of these:
    cd ~/.steam/steam/steamapps/workshop/content/570/3246316298/Install-to-vscript
    cd ~/.local/share/Steam/steamapps/workshop/content/570/3246316298/Install-to-vscript
    # Flatpak Steam:
    cd ~/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/workshop/content/570/3246316298/Install-to-vscript
    ```
4. Make it executable and run it as your normal user (do **not** use `sudo`: under `sudo`, `$HOME` is `/root` on many distros and Steam is not found there):
    ```bash
    chmod +x quick-install-oha-linux.sh
    ./quick-install-oha-linux.sh
    ```

The Linux script checks the common Steam install locations (`~/.steam/steam`, `~/.local/share/Steam`, `~/.steam/debian-installation`, Flatpak `~/.var/app/com.valvesoftware.Steam/...`, Snap `~/snap/steam/common/.local/share/Steam`) and the extra Steam library folders listed in `steamapps/libraryfolders.vdf`, so Dota 2 on a second drive is found too.

**Linux file names are case-sensitive.** The files keep their original case (`bots/FretBots.lua`). If `script_reload_code bots/fretbots` reports `Script not found (scripts/vscripts/bots/fretbots)`, type the path with the file's case: `sv_cheats 1; script_reload_code bots/FretBots`. Don't lowercase the script files: the scripts `require` each other by their mixed-case names.

---

## How It Works

The script creates a **symbolic link** from the Workshop folder to the Dota 2 vscripts directory:

```
Workshop:  Steam/steamapps/workshop/content/570/3246316298
     ↓ (symlink)
Target:    Steam/steamapps/common/dota 2 beta/game/dota/scripts/vscripts/bots
```

Any Workshop updates to the script will automatically appear in the local dev folder.

## Why Is This Needed?

Some players experience issues where bots fail to load correctly from the Workshop folder alone. Installing the scripts to the vscripts/bots folder via symlink resolves these issues while keeping auto-updates from Workshop.

## Uninstall

Close Dota 2 first. Then remove what the install created (`<dota>` below is your `Steam/steamapps/common/dota 2 beta` folder):

1. **The `bots` folder or link** at `<dota>/game/dota/scripts/vscripts/bots`.
    - Installed with these scripts: it is a symbolic link. Deleting it only removes the link; the Workshop files stay.
    - Installed manually (copied the files, no Workshop): it is a real folder with the bot files. Deleting it removes the bot scripts.
2. **The `Customize` copy** at `<dota>/game/dota/scripts/vscripts/game/Customize`, if it exists. The Windows installer creates it, and the README suggests copying it there to keep your settings across Workshop updates. Delete only the `Customize` folder, not the rest of `vscripts/game`.
3. **Backups** the installer made: `bots_old_<timestamp>` (and `Customize_old_<timestamp>`) next to the folders above. Delete them, or rename the newest one back to `bots` if you had your own scripts there before.
4. **The Workshop subscription**: unsubscribe from Open Hyper AI in the Dota 2 client or on the [Workshop page](https://steamcommunity.com/sharedfiles/filedetails/?id=3246316298). Steam then deletes `Steam/steamapps/workshop/content/570/3246316298`.

Commands for step 1 (adjust the Steam path if yours is elsewhere):

**Windows** (Command Prompt):

```cmd
rmdir "C:\Program Files (x86)\Steam\steamapps\common\dota 2 beta\game\dota\scripts\vscripts\bots"
```

`rmdir` removes the link. For a manually copied folder, use `rmdir /s` instead, which deletes the folder and its contents.

**macOS:**

```bash
rm -r ~/Library/Application\ Support/Steam/steamapps/common/dota\ 2\ beta/game/dota/scripts/vscripts/bots
```

**Linux** (use `~/.local/share/Steam` or the Flatpak path instead of `~/.steam/steam` if that's where Steam is):

```bash
rm -r ~/.steam/steam/steamapps/common/dota\ 2\ beta/game/dota/scripts/vscripts/bots
```

On macOS and Linux, `rm -r` on a symbolic link removes only the link, not the Workshop files it points to.

After this, Custom Lobbies use Valve's default bots again. Dota 2's own files are not affected.

---

## Troubleshooting

-   **"Steam folder not found"**: Make sure Steam and Dota 2 are installed. If Steam is in a custom location, edit the script and set the path manually.
-   **"Workshop folder not found"**: Subscribe to Open Hyper AI in Workshop and wait for the download to complete before running the script.
-   **Permission errors**: On Windows, run the `.bat` as Administrator (creating a symbolic link needs it). On Mac/Linux, run the script as your normal user; `sudo` is not needed because Steam lives in your home folder.
-   **Linux "Steam folder not found" when run with sudo**: Older versions of the Linux script re-ran themselves with `sudo`, which made them look in `/root`. Use the current script and run it without `sudo`.
-   **Bots still not loading**: Create a Custom Lobby and select **Local Host** as the server location.

For more detailed guides: https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions
