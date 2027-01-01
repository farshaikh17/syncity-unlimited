# How to play Syncity Unlimited on Windows

The game is a **folder with two files**: `Syncity.exe` and `Syncity.pck`. Keep them side by side. (The data is in the `.pck` because one `.exe` over 4 GB will not start on Windows.) You need about 10 GB of free disk space (the download is about 4.8 GB and it unpacks to about the same) and no installer.

## Get it from GitHub

1. Open https://github.com/farshaikh17/syncity-unlimited/actions/workflows/windows-build.yml and sign in to GitHub.
2. Click the newest run with a green tick (branch `claude/final` or `claude/playtest`).
3. Scroll to **Artifacts** at the bottom and click **Syncity-Windows**. A zip downloads (about 4.8 GB, so it takes a while). The newest green run that has this file is run 53056093362, built from the last commit of `claude/final`.
4. No green run there? Click **Run workflow**, pick the branch `claude/final`, press the green button, wait about 2.5 hours (the first build after a texture change compresses thousands of textures), then do step 2.

## Start it

1. Right-click the zip, **Extract All**, pick a folder such as `C:\Syncity`. Do not play from inside the zip.
2. Open the folder and double-click **Syncity.exe**.
3. Windows may say "Windows protected your PC" because the game is not signed. Click **More info**, then **Run anyway**.

## If it does not start
- Check that `Syncity.exe` and `Syncity.pck` are in the same folder and the names are unchanged.
- Run it again from the folder, not from the zip.
- Tell me what the screen said and, if you can, send the file `%APPDATA%\Godot\app_userdata\Syncity Unlimited\logs\godot.log`.

## What to try first
- New City > Ready-built cities: Small, Medium, Large, and the four grown ones (Town, Large Town, City, Big City, played for 20 years).
- Footpaths: draw a footpath off a road, then zone beside it. Homes, shops, offices, parks and small services can front onto it.

## Honest notes
- This build was made and tested on a Linux machine without a graphics card, and has never been opened on real Windows. The speed on an Intel UHD laptop (target 30 fps at 1920x1080) was not measured.
