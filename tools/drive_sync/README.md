# Syncity Drive-to-GitHub Model Sync (Google Apps Script)

This script copies **only Safar-approved 3D models** from Google Drive (`Syncity queue` → `Results` and `Results 2`) directly to GitHub (`farshaikh17/syncity-unlimited`, branch `drive/models`, under `assets/models/owner/`) as exact binary files, with no AI in between.

## What it does
- Reads `Syncity queue` → `Results` and `Results 2` (including subfolders and `.zip` packs).
- Matches files strictly against the allowlist in `Code.gs` (taken from `docs/APPROVED-MODELS.md`). Anything not on the list—and anything on the rejected list—is ignored.
- Creates branch `drive/models` from `claude/playtest` if it does not exist yet. **Never touches `main`.**
- Uploads `.glb` files as exact binary (base64) via the GitHub REST API and skips any file already on `drive/models`.
- Writes `<id>.model.json` for zone buildings (matching `docs/MODEL-CATALOGUE.md`) only when both `<id>_near.glb` and `<id>_far.glb` exist.
- Pauses cleanly before Google's 6-minute limit, saves its place, and automatically resumes a minute later.

## Setup (plain steps)

### 1. Make a GitHub key limited to this one repository
1. Open GitHub → click your profile picture (top right) → **Settings**.
2. Scroll to the bottom of the left menu → **Developer settings**.
3. Click **Personal access tokens** → **Fine-grained tokens** → **Generate new token**.
4. Give it a name like `syncity-drive-sync` and pick an expiry (for example 90 days).
5. Under **Repository access**, choose **Only select repositories** → pick `farshaikh17/syncity-unlimited`.
6. Under **Permissions** → **Repository permissions** → set **Contents** to **Read and write** (leave everything else on *No access*).
7. Click **Generate token** and copy the key right away (GitHub only shows it once).

### 2. Create the Google Apps Script project
1. Go to [script.google.com](https://script.google.com) while signed in to the Google account that owns `Syncity queue`.
2. Click **New project** and rename it `Syncity Drive Sync`.
3. Delete the placeholder code in `Code.gs` and paste in the full contents of `tools/drive_sync/Code.gs`.
4. Click **Save** (floppy-disk icon).

### 3. Store the GitHub key in Script Properties (never in the code)
1. Click the **Project Settings** gear icon on the left sidebar.
2. Scroll down to **Script Properties** → click **Add script property**.
3. Set **Property** to `GITHUB_TOKEN` and **Value** to the GitHub key you copied.
4. Click **Save script properties**.

### 4. Test first, then run
1. Go back to **Editor** (`< >` icon).
2. In the top toolbar dropdown, select **`dryRunPreview`** and click **Run**.
3. Google will ask you to approve Drive (read-only) and external web access—approve it.
4. Check the **Execution log** at the bottom to confirm the files it plans to upload.
5. Select **`syncApprovedModels`** and click **Run** to do the first real sync.
6. To run automatically every hour, select **`installHourlyTrigger`** and click **Run** once. (Run **`removeAllTriggers`** any time to turn it off.)

## Adding newly approved models later
When Safar approves a new model in `docs/APPROVED-MODELS.md`, add one entry to `APPROVED_MODELS` in `Code.gs` (and remove it from `REJECTED_PATTERNS` if it was previously rejected).
