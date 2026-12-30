# Syncity Drive-to-GitHub Model Sync (Google Apps Script)

This script copies **only Safar-approved 3D models** from Google Drive (`Syncity queue` → `Results` and `Results 2`) directly to GitHub (`farshaikh17/syncity-unlimited`, branch `drive/models`, under `assets/models/owner/`) as exact binary files, with no AI in between.

## What it does
- Reads `docs/APPROVED-MODELS.md` **live at every run** from `main` and (while it is unmerged) from `gemini/verdicts`. Nothing is hardcoded as approved in `Code.gs`.
- Imports what `docs/APPROVED-MODELS.md` approves and **never** imports what it rejects (`REJECT:` always wins over `APPROVE:`).
- Scans `Syncity queue` → `Results` and `Results 2` (including subfolders and `.zip` packs), saving its exact folder/file scan position if Google's 6-minute limit is approached so long scans resume instead of restarting from scratch.
- Creates branch `drive/models` from `claude/playtest` if it does not exist yet. **Never touches `main`.**
- Checks `drive/models`, `claude/playtest`, `oc/approved-extras`, and `oc/approved-buildings-b` before uploading and **skips any model already present on any of those branches, whatever folder it is in**.
- Retries every GitHub API call up to 4 times with backoff on transient network errors (such as `"Address unavailable"`), HTTP 429, and HTTP 5xx.
- Crash-safe: if any run fails unexpectedly, it keeps its saved position, schedules a retry 2 minutes later, and keeps the hourly trigger alive.
- Writes `<id>.model.json` for zone buildings (matching `docs/MODEL-CATALOGUE.md`) only when both `<id>_near.glb` and `<id>_far.glb` exist in that folder and no `<id>.model.json` exists on any checked branch.

## Machine-readable format for `docs/APPROVED-MODELS.md`

Add one bullet per verdict using this exact format (the script picks it up automatically on the next run with zero edits to `Code.gs`):

```markdown
- APPROVE: <model_or_prefix*> | folder: <category> | catalogue: <json or none>
- APPROVE: <model_or_prefix*> | folder: <category> | catalogue: <json or none> | exclude: <word1, word2>
- REJECT: <model_or_prefix*>
```

Examples:
```markdown
- APPROVE: l2_14_mansion_redo_* | folder: homes | catalogue: {"type":"homes","density":1,"wealth":3}
- APPROVE: sc85_lotus_redo_* | folder: parks | catalogue: none
- APPROVE: x2_* | folder: services | catalogue: none | exclude: hydro, solar
- REJECT: l2_14_mansion_v1
- REJECT: sc85_lotus_v1*
```

- `folder` is the subfolder under `assets/models/owner/` (`homes`, `shops`, `industry`, `services`, `parks`, `street_items`, `vehicles`).
- `catalogue` is `none` for parks, services, vehicles, and street items, or a compact JSON object using only keys allowed by `docs/MODEL-CATALOGUE.md` (`type`, `density`, `wealth`, `size`, `height`, `weight`, `corner`, `kinds`).
- Existing 28–29 December prose lines in `docs/APPROVED-MODELS.md` continue to work automatically as long as they stay in the document.

## Setup & Updating in Google Apps Script

### 1. Make a GitHub key limited to this one repository (first time only)
1. Open GitHub → click your profile picture (top right) → **Settings**.
2. Scroll to the bottom of the left menu → **Developer settings**.
3. Click **Personal access tokens** → **Fine-grained tokens** → **Generate new token**.
4. Give it a name like `syncity-drive-sync` and pick an expiry (for example 90 days).
5. Under **Repository access**, choose **Only select repositories** → pick `farshaikh17/syncity-unlimited`.
6. Under **Permissions** → **Repository permissions** → set **Contents** to **Read and write** (leave everything else on *No access*).
7. Click **Generate token** and copy the key right away (GitHub only shows it once).

### 2. Paste or update `Code.gs` in Google Apps Script
1. Open your `Syncity Drive Sync` project at [script.google.com](https://script.google.com).
2. Click `Code.gs`, click inside the editor, press **Ctrl+A** then **Backspace** so the file is completely empty.
3. Paste the full contents of `tools/drive_sync/Code.gs` and click **Save** (floppy-disk icon).
4. (First time only) Go to **Project Settings** (gear icon) → **Script Properties** → **Add script property** → Property: `GITHUB_TOKEN`, Value: your GitHub key → **Save script properties**.

### 3. Start and enable the hourly trigger
1. Back in **Editor** (`< >`), select **`resetResumeState`** in the top dropdown and click **Run** (clears any old saved cursor).
2. Select **`installHourlyTrigger`** and click **Run** once (turns on the hourly timer and enables automatic self-healing).
3. Select **`syncApprovedModels`** and click **Run** to start syncing right away. (Run **`removeAllTriggers`** any time to turn off all timers.)
