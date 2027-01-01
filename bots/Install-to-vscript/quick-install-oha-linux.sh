#!/bin/bash

# Open Hyper AI (OHA) - Quick Install Script for Linux
# Creates a symbolic link from the Workshop download to the vscripts/bots folder.
# This lets the bot scripts load correctly in Custom Lobbies with Local Host.
# Run it as your normal user (no sudo needed):  ./quick-install-oha-linux.sh

# No root needed: the Steam library lives in your own home folder.
# If the script is still run with sudo, use the invoking user's home instead of
# /root, and hand the created link back to that user.
real_user="${SUDO_USER:-$(id -un)}"
if [ -n "$SUDO_USER" ] && [ "$SUDO_USER" != "root" ]; then
  user_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
else
  user_home="$HOME"
fi
if [ -z "$user_home" ]; then
  user_home="$HOME"
fi

# Common Steam install locations on Linux (native, Debian package, Flatpak, Snap)
steam_paths=(
  "$user_home/.steam/steam"
  "$user_home/.local/share/Steam"
  "$user_home/.steam/debian-installation"
  "$user_home/.var/app/com.valvesoftware.Steam/.local/share/Steam"
  "$user_home/.var/app/com.valvesoftware.Steam/.steam/steam"
  "$user_home/snap/steam/common/.local/share/Steam"
)

steam_path=""
for p in "${steam_paths[@]}"; do
  if [ -d "$p/steamapps" ]; then
    steam_path="$p"
    break
  fi
done

if [ -z "$steam_path" ]; then
  echo "Steam folder not found. Checked:"
  for p in "${steam_paths[@]}"; do
    echo "  - $p"
  done
  echo ""
  echo "If Steam is installed in a custom location, edit this script"
  echo "and set steam_path manually."
  exit 1
fi

echo "Found Steam at: $steam_path"

# Dota 2 and its Workshop content can be in another Steam library folder
# (e.g. a second drive). Check the main library first, then the ones listed
# in libraryfolders.vdf.
library_paths=("$steam_path")
vdf="$steam_path/steamapps/libraryfolders.vdf"
if [ -f "$vdf" ]; then
  while IFS= read -r lib; do
    [ -n "$lib" ] && library_paths+=("$lib")
  done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$vdf")
fi

dota_library=""
for lib in "${library_paths[@]}"; do
  if [ -d "$lib/steamapps/common/dota 2 beta" ]; then
    dota_library="$lib"
    break
  fi
done

# Check if Dota 2 is installed
if [ -z "$dota_library" ]; then
  echo "Dota 2 folder not found. Checked these Steam libraries:"
  for lib in "${library_paths[@]}"; do
    echo "  - $lib/steamapps/common/dota 2 beta"
  done
  echo "Please ensure Dota 2 is installed and try again."
  exit 1
fi

# Define paths (Workshop content is stored in the same library as the game)
dota_path="$dota_library/steamapps/common/dota 2 beta/game/dota/scripts/vscripts/bots"
workshop_path="$dota_library/steamapps/workshop/content/570/3246316298"

# Check if Workshop item is downloaded
if [ ! -d "$workshop_path" ]; then
  echo "Workshop folder not found at:"
  echo "  $workshop_path"
  echo ""
  echo "Please subscribe to Open Hyper AI in the Steam Workshop first,"
  echo "then wait for the download to complete before running this script."
  exit 1
fi

# Get the current timestamp (format: YYYYMMDD_HHMMSS)
timestamp=$(date +"%Y%m%d_%H%M%S")

# Check if the bots folder already exists
if [ -d "$dota_path" ] || [ -L "$dota_path" ]; then
  if [ -L "$dota_path" ]; then
    echo "Existing symlink found, removing..."
    rm "$dota_path"
  else
    echo "Existing bots folder found, renaming to bots_old_$timestamp..."
    mv "$dota_path" "${dota_path}_old_$timestamp"
  fi
fi

# Create the parent directory if it doesn't exist
mkdir -p "$(dirname "$dota_path")"

# Create symbolic link
echo "Creating symbolic link..."
echo "  From: $workshop_path"
echo "  To:   $dota_path"
ln -s "$workshop_path" "$dota_path"
link_status=$?

# If run with sudo, make the link owned by the real user, not root
if [ $link_status -eq 0 ] && [ "$(id -u)" -eq 0 ] && [ "$real_user" != "root" ]; then
  chown -h "$real_user" "$dota_path" 2>/dev/null
fi

if [ $link_status -eq 0 ]; then
  echo ""
  echo "============================================"
  echo "  Install Succeeded!"
  echo "============================================"
  echo ""
  echo "You can now create a Custom Lobby with"
  echo "Local Host server to use OHA bot scripts."
  echo ""
  echo "Note: Linux file names are case-sensitive. If enabling Fretbots mode"
  echo "says 'Script not found (scripts/vscripts/bots/fretbots)', type the path"
  echo "with the same case as the file (bots/FretBots.lua):"
  echo "  sv_cheats 1; script_reload_code bots/FretBots"
else
  echo ""
  echo "============================================"
  echo "  Install Failed!"
  echo "============================================"
  echo ""
  echo "1. Ensure Dota 2 is installed and paths are correct."
  echo "2. Ensure your user can write to the Dota 2 folder."
  echo "3. Check file permissions on the Dota 2 folder."
fi

# Pause to keep the terminal open
read -p "Press Enter to exit..."
