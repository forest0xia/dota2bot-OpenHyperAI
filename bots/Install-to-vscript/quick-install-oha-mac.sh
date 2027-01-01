#!/bin/bash

# No root needed: the Steam folder lives in your own home folder.
# Run it as your normal user:  ./quick-install-oha-mac.sh
# If it is still run with sudo, use the invoking user's home instead of root's.
if [ -n "$SUDO_USER" ] && [ "$SUDO_USER" != "root" ]; then
  user_home=$(dscl . -read "/Users/$SUDO_USER" NFSHomeDirectory 2>/dev/null | awk '{print $2}')
  [ -z "$user_home" ] && user_home="/Users/$SUDO_USER"
else
  user_home="$HOME"
fi

# Define paths
steam_path="$user_home/Library/Application Support/Steam"
dota_path="$steam_path/steamapps/common/dota 2 beta/game/dota/scripts/vscripts/bots"
workshop_path="$steam_path/steamapps/workshop/content/570/3246316298"
install_folder=$(cd "$(dirname "$0")" && pwd)

# Check if Steam and Dota paths exist
if [ ! -d "$steam_path" ]; then
  echo "Steam folder not found. Please ensure Steam is installed and try again."
  exit 1
fi

if [ ! -d "$workshop_path" ]; then
  echo "Workshop folder not found at $workshop_path. Please check your workshop item ID and try again."
  exit 1
fi

# Get the current timestamp (format: YYYYMMDD_HHMMSS)
timestamp=$(date +"%Y%m%d_%H%M%S")

# Check if the bots folder already exists
if [ -d "$dota_path" ]; then
  echo "Folder already exists, renaming to bots_old_$timestamp..."
  mv "$dota_path" "${dota_path}_old_$timestamp"
fi

# Create symbolic link
echo "Creating symbolic link..."
ln -s "$workshop_path" "$dota_path"
link_status=$?
# If run with sudo, make the link owned by the real user, not root
if [ $link_status -eq 0 ] && [ "$(id -u)" -eq 0 ] && [ -n "$SUDO_USER" ]; then
  chown -h "$SUDO_USER" "$dota_path" 2>/dev/null
fi
if [ $link_status -eq 0 ]; then
  echo "============"
  echo "Install Succeeded!!!"
  echo "============"
else
  echo "============"
  echo "Install failed!!!"
  echo "1. Ensure Dota 2 is installed and the paths are correct."
  echo "2. Ensure your user can write to the Dota 2 folder."
  echo "============"
fi

# Pause to keep the terminal open
read -p "Press Enter to exit..."
