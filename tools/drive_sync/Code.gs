/**
 * Syncity Unlimited — Google Drive -> GitHub Approved Model Sync
 *
 * Copies ONLY Safar-approved 3D models from Google Drive
 * ("Syncity queue" -> "Results" and "Results 2") directly to GitHub
 * as exact binary (base64) via the GitHub REST API.
 *
 * Rules enforced in code:
 * - No AI in the loop; purely deterministic allowlist from docs/APPROVED-MODELS.md.
 * - Target branch is "drive/models" (created from "claude/playtest" if missing).
 * - NEVER touches "main" (hard-blocked).
 * - NEVER imports anything not on the explicit APPROVED_MODELS allowlist.
 * - Explicitly blocks rejected/superseded patterns as a second safety net.
 * - Skips files that already exist on "drive/models".
 * - Writes small <id>.model.json files for zone buildings per docs/MODEL-CATALOGUE.md
 *   (only when both <id>_near.glb and <id>_far.glb are present).
 * - Reads the GitHub token from Script Properties ("GITHUB_TOKEN"), never from code.
 * - Can run on a timer and automatically pauses + resumes before Google's 6-minute limit.
 */

var CONFIG = {
  GITHUB_OWNER: 'farshaikh17',
  GITHUB_REPO: 'syncity-unlimited',
  BASE_BRANCH: 'claude/playtest',
  TARGET_BRANCH: 'drive/models',
  DEST_ROOT: 'assets/models/owner',

  DRIVE_QUEUE_FOLDER_NAME: 'Syncity queue',
  DRIVE_RESULTS_FOLDERS: ['Results', 'Results 2'],

  // Stop after 4.5 minutes (Google Apps Script hard limit is 6 minutes).
  MAX_RUN_MS: 270000,
  // Delay before automatic continuation run when pausing for time limit.
  RESUME_DELAY_MS: 60000,
  // Safety cap for a single binary upload through UrlFetchApp (~35 MB raw -> ~47 MB base64).
  MAX_FILE_BYTES: 35 * 1024 * 1024,

  // Script Property keys
  PROP_TOKEN: 'GITHUB_TOKEN',
  PROP_QUEUE_FOLDER_ID: 'DRIVE_QUEUE_FOLDER_ID', // Optional override
  PROP_RESUME_STATE: 'SYNC_RESUME_STATE_V1',
  PROP_RESUME_TRIGGER_ID: 'SYNC_RESUME_TRIGGER_ID'
};

/**
 * Hard safety net: any file or folder path matching one of these patterns is
 * ALWAYS skipped, even if a broad rule might otherwise match it.
 * Derived from rejected / superseded entries in docs/APPROVED-MODELS.md.
 */
var REJECTED_PATTERNS = [
  /mid_rise_apartments_v3(?!_redo)/i,
  /villa_with_garden_v3/i,
  /brick_cottage_v2\b/i,
  /bakery_and_cafe_v2\b/i,
  /small_office_v2\b/i,
  /warehouse_v2\b/i,
  /wheat_field_v2\b/i,
  /winery_v2\b/i,
  /x4_side_menu_3d_icons/i,
  /commercial_vehicles_redo/i,
  /future_buildings_redo/i,
  /power_stations_redo/i,
  /sewage_and_water_works/i,
  /lotus_conservatory/i,
  /\bsc[-_]?85\b/i,
  /\bl5[-_]?23\b/i,
  /\bl2[-_]?14\b/i,
  /\bl2[-_]?16\b/i,
  /curved_tile_roof/i,
  /painted_plaster_wall/i,
  /clock_tower/i
];

/**
 * Explicit allowlist of Safar-approved models from docs/APPROVED-MODELS.md.
 *
 * Fields:
 * - id: Short rule identifier for logging.
 * - folderMatch: Optional RegExp matching parent folder name (inside Results / Results 2).
 * - fileMatch: RegExp matching the .glb filename (or inner zip .glb filename).
 * - excludeFileMatch: Optional RegExp to exclude specific files within an approved set
 *   (e.g., hydro/solar inside x2_power_stations_v3_redo).
 * - category: Subfolder under assets/models/owner/ (e.g., "homes", "shops", "industry",
 *   "services", "parks", "street_items", "vehicles").
 * - catalogue: Optional object for <id>.model.json (zone buildings ONLY, per docs/MODEL-CATALOGUE.md).
 *   Allowed keys ONLY: type, density, wealth, size, height, weight, corner, kinds, order, rows.
 *   Set to null for non-zone assets (parks, services, vehicles, street_items, etc.).
 */
var APPROVED_MODELS = [
  // --- Homes (zone buildings) ---
  {
    id: 'mid_rise_apartments_v2',
    fileMatch: /^mid_rise_apartments_v2_(near|mid|far)\.glb$/i,
    category: 'homes',
    catalogue: { type: 'homes', density: 2, wealth: [1, 2] }
  },
  {
    id: 'mid_rise_apartments_v3_redo',
    fileMatch: /^mid_rise_apartments_v3_redo_(near|mid|far)\.glb$/i,
    category: 'homes',
    catalogue: { type: 'homes', density: 2, wealth: [1, 2] }
  },
  {
    id: 'villa_with_garden_v2',
    fileMatch: /^villa_with_garden_v2_(near|mid|far)\.glb$/i,
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: 3 }
  },
  {
    id: 'brick_cottage_v3',
    fileMatch: /^brick_cottage_v3_(near|mid|far)\.glb$/i,
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: 1 }
  },
  {
    id: 'w14_six_family_homes',
    folderMatch: /^w14_six_family_homes/i,
    fileMatch: /^(w14_[a-z0-9_]+)_(near|mid|far)\.glb$/i,
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: [1, 2] }
  },

  // --- Shops & offices (zone buildings) ---
  {
    id: 'shop_front_v3',
    fileMatch: /^shop_front_v3_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'bakery_and_cafe_v3',
    fileMatch: /^bakery_and_cafe_v3_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'r14_bakery_and_cafe_redo',
    fileMatch: /^r14_bakery_and_cafe_redo_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'small_office_v3',
    fileMatch: /^small_office_v3_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 2, wealth: [1, 2], kinds: ['offices'] }
  },
  {
    id: 'b2_modern_downtown',
    folderMatch: /^b2_modern_downtown/i,
    fileMatch: /^b2_modern_downtown_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: [2, 3] }
  },
  {
    id: 'b2_downtown',
    folderMatch: /^b2_downtown/i,
    fileMatch: /^b2_downtown_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: [1, 2] }
  },
  {
    id: 'v15_nightlife_more',
    folderMatch: /^v15_more_nightlife/i,
    fileMatch: /^v15_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    excludeFileMatch: /cemeter/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 2, wealth: [2, 3] }
  },
  {
    id: 'x8_future_buildings',
    folderMatch: /^x8_future_buildings/i,
    fileMatch: /^x8_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: 3 }
  },

  // --- Industry & farms (zone buildings) ---
  {
    id: 'warehouse_v3',
    fileMatch: /^warehouse_v3_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'winery_v3',
    fileMatch: /^winery_v3_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [2, 3] }
  },
  {
    id: 'wheat_field_v3',
    fileMatch: /^wheat_field_v3_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'w12_farm_buildings',
    folderMatch: /^w12_farm_buildings/i,
    fileMatch: /^w12_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'w13_dairy_orchard_vineyard',
    folderMatch: /^w13_dairy_orchard_vineyard/i,
    fileMatch: /^w13_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'farm_flower_farm',
    fileMatch: /^farm_flower_farm_(near|mid|far)\.glb$/i,
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [2, 3] }
  },

  // --- Services, parks, bridges, civic (non-zone: NO .model.json) ---
  {
    id: 'b7_sports_grounds',
    fileMatch: /^b7_sports_grounds[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'parks',
    catalogue: null
  },
  {
    id: 'softball_ground_v1',
    fileMatch: /^softball_ground_v1_(near|mid|far)\.glb$/i,
    category: 'parks',
    catalogue: null
  },
  {
    id: 'b17_bridges',
    fileMatch: /^(b17_bridges[a-z0-9_]*|cable_stayed_bridge_v2|stone_arch_bridge_v2|viaduct_v2)_(near|mid|far)\.glb$/i,
    category: 'street_items',
    catalogue: null
  },
  {
    id: 'b6_places_of_worship',
    fileMatch: /^b6_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'b11_schools',
    fileMatch: /^b11_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'job4_benches',
    fileMatch: /^job4_[a-z0-9_]*bench[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'street_items',
    catalogue: null
  },
  {
    id: 'wind_turbine',
    fileMatch: /^wind_turbine[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'r11_cemeteries_redo',
    fileMatch: /^r11_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'r15_passenger_station_redo',
    fileMatch: /^r15_passenger_station_redo[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'x2_power_stations_v3_redo_approved_only',
    fileMatch: /^x2_[a-z0-9_]*(coal|oil|gas|nuclear)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    excludeFileMatch: /(hydro|solar)/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'x6_hydro_and_solar_redo',
    folderMatch: /^x6_hydro_and_solar_redo/i,
    fileMatch: /^x6_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'utility_coal_mine',
    fileMatch: /^utility_coal_mine_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'sc86_data_center_campus',
    fileMatch: /^(sc[-_]?86|data_center_campus)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },
  {
    id: 'sc64_electric_car_charging_hub',
    fileMatch: /^(sc[-_]?64|electric_car_charging|ev_charging)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    category: 'services',
    catalogue: null
  },

  // --- Vehicles (non-zone: NO .model.json) ---
  {
    id: 'x7_commercial_vehicles_v2',
    folderMatch: /^x7_commercial_vehicles_v2/i,
    fileMatch: /^x7_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    category: 'vehicles',
    catalogue: null
  }
];

// ============================================================================
// PUBLIC ENTRY POINTS (run these from the Apps Script toolbar or timer)
// ============================================================================

/**
 * Main sync function. Safe to run manually or on a time-based trigger.
 * Automatically pauses and schedules a continuation if nearing Google's 6-min limit.
 */
function syncApprovedModels() {
  return runSync_({ dryRun: false });
}

/**
 * Read-only preview: logs which approved files would be uploaded and which
 * would be skipped, without writing anything to GitHub.
 */
function dryRunPreview() {
  return runSync_({ dryRun: true });
}

/**
 * Installs a recurring hourly timer for syncApprovedModels().
 */
function installHourlyTrigger() {
  removeAllTriggers();
  ScriptApp.newTrigger('syncApprovedModels')
    .timeBased()
    .everyHours(1)
    .create();
  Logger.log('Installed hourly trigger for syncApprovedModels().');
}

/**
 * Removes all triggers (recurring and one-shot resume triggers) for this script.
 */
function removeAllTriggers() {
  var triggers = ScriptApp.getProjectTriggers();
  for (var i = 0; i < triggers.length; i++) {
    ScriptApp.deleteTrigger(triggers[i]);
  }
  PropertiesService.getScriptProperties().deleteProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
  Logger.log('Removed ' + triggers.length + ' trigger(s).');
}

/**
 * Clears any saved resume cursor so the next run starts a fresh scan.
 */
function resetResumeState() {
  var props = PropertiesService.getScriptProperties();
  props.deleteProperty(CONFIG.PROP_RESUME_STATE);
  cleanupOneShotResumeTriggers_(props);
  Logger.log('Cleared saved resume state.');
}

// ============================================================================
// CORE SYNC ENGINE
// ============================================================================

function runSync_(options) {
  var dryRun = Boolean(options && options.dryRun);
  var startMs = Date.now();

  assertNotMainBranch_(CONFIG.TARGET_BRANCH);

  var lock = LockService.getScriptLock();
  if (!lock.tryLock(10000)) {
    Logger.log('Another sync run is already in progress. Exiting.');
    return { status: 'locked' };
  }

  try {
    var token = getGitHubToken_();
    var stats = {
      dryRun: dryRun,
      uploadedGlbs: 0,
      uploadedMeta: 0,
      skippedExisting: 0,
      skippedTooLarge: 0,
      skippedIncompleteZone: 0,
      errors: 0,
      pausedForTimeLimit: false
    };

    // 1. Ensure target branch drive/models exists (created from claude/playtest).
    var branchSha = ensureTargetBranch_(token, dryRun);

    // 2. Fetch existing files on drive/models so we can skip anything already there.
    var existingState = fetchExistingPaths_(token, branchSha);

    // 3. Load resume queue or build a fresh list of approved Drive items.
    var props = PropertiesService.getScriptProperties();
    var resumeState = dryRun ? null : loadResumeState_(props);
    var workItems;
    var cursorIndex = 0;

    if (resumeState && Array.isArray(resumeState.items)) {
      workItems = resumeState.items;
      cursorIndex = resumeState.nextIndex || 0;
      Logger.log('Resuming previous run at item ' + cursorIndex + ' of ' + workItems.length + '.');
    } else {
      workItems = discoverApprovedWorkItems_(startMs);
      if (workItems === null) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) scheduleResumeTrigger_(props);
        Logger.log('Time limit approached during Drive scan. Scheduled retry.');
        return stats;
      }
      Logger.log('Discovered ' + workItems.length + ' approved candidate file(s) in Drive.');
    }

    // Collect all zone building candidates across the full queue (so resumed runs
    // still generate .model.json for models whose GLBs were uploaded in an earlier slice).
    var zoneModelCandidates = {};
    for (var z = 0; z < workItems.length; z++) {
      if (workItems[z].catalogue) {
        registerZoneCandidate_(zoneModelCandidates, workItems[z]);
      }
    }

    for (var i = cursorIndex; i < workItems.length; i++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            items: workItems,
            nextIndex: i,
            savedAt: new Date().toISOString()
          });
          scheduleResumeTrigger_(props);
        }
        Logger.log(
          'Approaching Google time limit at item ' + i + '/' + workItems.length +
          '. Saved progress and scheduled resume.'
        );
        return stats;
      }

      var item = workItems[i];
      var destPath = item.destPath;

      if (pathExistsOnBranch_(token, existingState, destPath)) {
        stats.skippedExisting++;
        continue;
      }

      var blob = loadWorkItemBlob_(item);
      if (!blob) {
        stats.errors++;
        Logger.log('ERROR: Could not read Drive file for ' + destPath + ' (fileId=' + item.fileId + ')');
        continue;
      }

      var bytes = blob.getBytes();
      if (bytes.length > CONFIG.MAX_FILE_BYTES) {
        stats.skippedTooLarge++;
        Logger.log(
          'SKIP (too large for Apps Script upload): ' + destPath +
          ' (' + Math.round(bytes.length / (1024 * 1024)) + ' MB)'
        );
        continue;
      }

      if (dryRun) {
        Logger.log('[DRY RUN] Would upload GLB: ' + destPath + ' (' + bytes.length + ' bytes)');
        stats.uploadedGlbs++;
        existingState.paths[destPath] = true;
        continue;
      }

      var base64Content = Utilities.base64Encode(bytes);
      var ok = putFileToGitHub_(
        token,
        destPath,
        base64Content,
        'Add approved model ' + item.fileName + ' from Google Drive'
      );
      if (ok) {
        stats.uploadedGlbs++;
        existingState.paths[destPath] = true;
        Logger.log('Uploaded: ' + destPath);
      } else {
        stats.errors++;
      }
    }

    // 4. Write <id>.model.json description files for approved zone buildings
    //    (only if both <id>_near.glb and <id>_far.glb exist on drive/models).
    var modelKeys = Object.keys(zoneModelCandidates);
    for (var m = 0; m < modelKeys.length; m++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            items: workItems,
            nextIndex: workItems.length,
            savedAt: new Date().toISOString()
          });
          scheduleResumeTrigger_(props);
        }
        Logger.log('Approaching time limit while writing .model.json files. Scheduled resume.');
        return stats;
      }

      var cand = zoneModelCandidates[modelKeys[m]];
      var metaPath = cand.folderPath + '/' + cand.modelId + '.model.json';

      if (pathExistsOnBranch_(token, existingState, metaPath)) {
        continue;
      }

      var nearPath = cand.folderPath + '/' + cand.modelId + '_near.glb';
      var farPath = cand.folderPath + '/' + cand.modelId + '_far.glb';
      var hasNear = pathExistsOnBranch_(token, existingState, nearPath);
      var hasFar = pathExistsOnBranch_(token, existingState, farPath);

      if (!hasNear || !hasFar) {
        stats.skippedIncompleteZone++;
        Logger.log(
          'SKIP .model.json (missing near or far GLB): ' + metaPath +
          ' (near=' + hasNear + ', far=' + hasFar + ')'
        );
        continue;
      }

      validateCatalogueJson_(cand.catalogue);
      var jsonText = JSON.stringify(cand.catalogue, null, 2) + '\n';

      if (dryRun) {
        Logger.log('[DRY RUN] Would create catalogue file: ' + metaPath + ' -> ' + JSON.stringify(cand.catalogue));
        stats.uploadedMeta++;
        existingState.paths[metaPath] = true;
        continue;
      }

      var metaBase64 = Utilities.base64Encode(Utilities.newBlob(jsonText, 'application/json').getBytes());
      var metaOk = putFileToGitHub_(
        token,
        metaPath,
        metaBase64,
        'Add catalogue description ' + cand.modelId + '.model.json'
      );
      if (metaOk) {
        stats.uploadedMeta++;
        existingState.paths[metaPath] = true;
        Logger.log('Created: ' + metaPath);
      } else {
        stats.errors++;
      }
    }

    // Completed full pass cleanly — clear resume state and any one-shot resume trigger.
    if (!dryRun) {
      props.deleteProperty(CONFIG.PROP_RESUME_STATE);
      cleanupOneShotResumeTriggers_(props);
    }

    Logger.log('Sync complete: ' + JSON.stringify(stats));
    return stats;
  } finally {
    lock.releaseLock();
  }
}

// ============================================================================
// DRIVE DISCOVERY & ALLOWLIST MATCHING
// ============================================================================

function discoverApprovedWorkItems_(startMs) {
  var queueFolder = findQueueFolder_();
  var items = [];
  var seenDestPaths = {};

  for (var i = 0; i < CONFIG.DRIVE_RESULTS_FOLDERS.length; i++) {
    var resultsName = CONFIG.DRIVE_RESULTS_FOLDERS[i];
    var folders = queueFolder.getFoldersByName(resultsName);
    while (folders.hasNext()) {
      var resultsFolder = folders.next();
      var ok = scanFolderRecursive_(resultsFolder, '', items, seenDestPaths, startMs);
      if (!ok) return null;
    }
  }

  // Deterministic order so resume cursor stays stable.
  items.sort(function (a, b) {
    return a.destPath < b.destPath ? -1 : (a.destPath > b.destPath ? 1 : 0);
  });

  return items;
}

function findQueueFolder_() {
  var overrideId = PropertiesService.getScriptProperties().getProperty(CONFIG.PROP_QUEUE_FOLDER_ID);
  if (overrideId && overrideId.trim()) {
    return DriveApp.getFolderById(overrideId.trim());
  }

  var folders = DriveApp.getFoldersByName(CONFIG.DRIVE_QUEUE_FOLDER_NAME);
  if (!folders.hasNext()) {
    throw new Error('Could not find Google Drive folder named "' + CONFIG.DRIVE_QUEUE_FOLDER_NAME + '".');
  }
  return folders.next();
}

function scanFolderRecursive_(folder, relFolderName, items, seenDestPaths, startMs) {
  if (isTimeAlmostUp_(startMs)) return false;

  var folderName = relFolderName || folder.getName();

  // 1. Inspect files directly inside this folder.
  var files = folder.getFiles();
  while (files.hasNext()) {
    if (isTimeAlmostUp_(startMs)) return false;
    var file = files.next();
    var fileName = file.getName();

    if (/\.glb$/i.test(fileName)) {
      var rule = matchApprovedRule_(folderName, fileName);
      if (rule) {
        addWorkItem_(items, seenDestPaths, {
          sourceType: 'file',
          fileId: file.getId(),
          zipEntryName: null,
          fileName: fileName,
          category: rule.category,
          catalogue: rule.catalogue,
          destPath: CONFIG.DEST_ROOT + '/' + rule.category + '/' + fileName
        });
      }
    } else if (/\.zip$/i.test(fileName)) {
      if (isRejected_(folderName + '/' + fileName)) continue;
      if (!zipMayContainApproved_(folderName, fileName)) continue;

      try {
        var unzipped = Utilities.unzip(file.getBlob());
        for (var z = 0; z < unzipped.length; z++) {
          var entryBlob = unzipped[z];
          var entryPath = entryBlob.getName();
          var baseName = entryPath.split('/').pop();
          if (!/\.glb$/i.test(baseName)) continue;

          var zipRule = matchApprovedRule_(folderName, baseName);
          if (zipRule) {
            addWorkItem_(items, seenDestPaths, {
              sourceType: 'zip',
              fileId: file.getId(),
              zipEntryName: entryPath,
              fileName: baseName,
              category: zipRule.category,
              catalogue: zipRule.catalogue,
              destPath: CONFIG.DEST_ROOT + '/' + zipRule.category + '/' + baseName
            });
          }
        }
      } catch (e) {
        Logger.log('WARNING: Could not inspect zip "' + fileName + '": ' + e.message);
      }
    }
  }

  // 2. Recurse into subfolders.
  var subFolders = folder.getFolders();
  while (subFolders.hasNext()) {
    if (isTimeAlmostUp_(startMs)) return false;
    var sub = subFolders.next();
    if (isRejected_(sub.getName())) continue;
    var ok = scanFolderRecursive_(sub, sub.getName(), items, seenDestPaths, startMs);
    if (!ok) return false;
  }

  return true;
}

function isRejected_(text) {
  for (var i = 0; i < REJECTED_PATTERNS.length; i++) {
    if (REJECTED_PATTERNS[i].test(text)) return true;
  }
  return false;
}

function matchApprovedRule_(folderName, fileName) {
  if (isRejected_(folderName) || isRejected_(fileName)) {
    return null;
  }

  for (var i = 0; i < APPROVED_MODELS.length; i++) {
    var rule = APPROVED_MODELS[i];
    if (rule.folderMatch && !rule.folderMatch.test(folderName)) {
      continue;
    }
    if (!rule.fileMatch.test(fileName)) {
      continue;
    }
    if (rule.excludeFileMatch && rule.excludeFileMatch.test(fileName)) {
      continue;
    }
    return rule;
  }
  return null;
}

function zipMayContainApproved_(folderName, zipName) {
  var combined = folderName + '/' + zipName;
  if (isRejected_(combined)) return false;
  var hintPattern = /(mid_rise_apartments_v2|mid_rise_apartments_v3_redo|villa_with_garden_v2|brick_cottage_v3|w14_six_family_homes|shop_front_v3|bakery_and_cafe_v3|r14_bakery_and_cafe_redo|small_office_v3|b2_modern_downtown|b2_downtown|v15_|x8_|warehouse_v3|winery_v3|wheat_field_v3|w12_|w13_|farm_flower_farm|b7_sports|softball_ground_v1|b17_bridges|cable_stayed_bridge_v2|stone_arch_bridge_v2|viaduct_v2|b6_|b11_|job4_|wind_turbine|r11_cemeteries_redo|r15_passenger_station_redo|x2_power_stations_v3_redo|x6_|utility_coal_mine|sc[-_]?86|data_center|sc[-_]?64|ev_charging|electric_car_charging|x7_)/i;
  return hintPattern.test(combined);
}

function addWorkItem_(items, seenDestPaths, item) {
  if (seenDestPaths[item.destPath]) return;
  seenDestPaths[item.destPath] = true;
  items.push(item);
}

function loadWorkItemBlob_(item) {
  try {
    var file = DriveApp.getFileById(item.fileId);
    if (item.sourceType === 'file') {
      return file.getBlob();
    }
    if (item.sourceType === 'zip') {
      var entries = Utilities.unzip(file.getBlob());
      for (var i = 0; i < entries.length; i++) {
        if (entries[i].getName() === item.zipEntryName) {
          return entries[i];
        }
      }
    }
  } catch (e) {
    Logger.log('ERROR loading Drive blob: ' + e.message);
  }
  return null;
}

function registerZoneCandidate_(map, item) {
  var m = item.fileName.match(/^(.+)_(near|mid|far)\.glb$/i);
  if (!m) return;
  var modelId = m[1];
  var folderPath = CONFIG.DEST_ROOT + '/' + item.category;
  var key = folderPath + '/' + modelId;
  if (!map[key]) {
    map[key] = {
      modelId: modelId,
      folderPath: folderPath,
      catalogue: item.catalogue
    };
  }
}

/**
 * Validates that a generated .model.json uses ONLY keys accepted by
 * docs/MODEL-CATALOGUE.md so Godot's tools/check_models.gd never rejects it.
 */
function validateCatalogueJson_(obj) {
  var allowed = {
    type: true,
    density: true,
    wealth: true,
    size: true,
    height: true,
    weight: true,
    corner: true,
    kinds: true,
    order: true,
    rows: true
  };
  var keys = Object.keys(obj);
  for (var i = 0; i < keys.length; i++) {
    if (!allowed[keys[i]]) {
      throw new Error('Invalid catalogue key "' + keys[i] + '" in .model.json');
    }
  }
  if (!obj.rows && (!obj.type || obj.density === undefined)) {
    throw new Error('Catalogue .model.json requires "type" and "density".');
  }
}

// ============================================================================
// GITHUB REST API HELPERS (exact binary via base64, never touches main)
// ============================================================================

function assertNotMainBranch_(branchName) {
  var normalized = String(branchName || '').trim().toLowerCase();
  if (!normalized || normalized === 'main' || normalized === 'master') {
    throw new Error('SAFETY STOP: Refusing to write to branch "' + branchName + '".');
  }
}

function getGitHubToken_() {
  var token = PropertiesService.getScriptProperties().getProperty(CONFIG.PROP_TOKEN);
  if (!token || !token.trim()) {
    throw new Error(
      'Missing GitHub key. Add "' + CONFIG.PROP_TOKEN +
      '" in Project Settings -> Script Properties.'
    );
  }
  return token.trim();
}

function githubApi_(token, method, endpoint, payloadObj, allowStatusCodes) {
  var url = 'https://api.github.com/repos/' + CONFIG.GITHUB_OWNER + '/' + CONFIG.GITHUB_REPO + endpoint;
  var opts = {
    method: method,
    muteHttpExceptions: true,
    headers: {
      Authorization: 'Bearer ' + token,
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': 'syncity-drive-sync-apps-script'
    }
  };
  if (payloadObj !== null && payloadObj !== undefined) {
    opts.contentType = 'application/json';
    opts.payload = JSON.stringify(payloadObj);
  }

  var resp = UrlFetchApp.fetch(url, opts);
  var code = resp.getResponseCode();
  var text = resp.getContentText();
  var allowed = allowStatusCodes || [200, 201];

  if (allowed.indexOf(code) === -1) {
    throw new Error('GitHub API ' + method + ' ' + endpoint + ' failed (' + code + '): ' + text);
  }
  return {
    code: code,
    json: text ? JSON.parse(text) : null
  };
}

function ensureTargetBranch_(token, dryRun) {
  assertNotMainBranch_(CONFIG.TARGET_BRANCH);

  var refRes = githubApi_(
    token,
    'get',
    '/git/ref/heads/' + encodeBranchPath_(CONFIG.TARGET_BRANCH),
    null,
    [200, 404]
  );
  if (refRes.code === 200) {
    return refRes.json.object.sha;
  }

  var baseRes = githubApi_(
    token,
    'get',
    '/git/ref/heads/' + encodeBranchPath_(CONFIG.BASE_BRANCH),
    null,
    [200]
  );
  var baseSha = baseRes.json.object.sha;

  if (dryRun) {
    Logger.log(
      '[DRY RUN] Would create branch "' + CONFIG.TARGET_BRANCH +
      '" from "' + CONFIG.BASE_BRANCH + '" (' + baseSha + ').'
    );
    return baseSha;
  }

  githubApi_(
    token,
    'post',
    '/git/refs',
    {
      ref: 'refs/heads/' + CONFIG.TARGET_BRANCH,
      sha: baseSha
    },
    [201]
  );
  Logger.log('Created branch "' + CONFIG.TARGET_BRANCH + '" from "' + CONFIG.BASE_BRANCH + '".');
  return baseSha;
}

function fetchExistingPaths_(token, commitSha) {
  var commitRes = githubApi_(token, 'get', '/git/commits/' + commitSha, null, [200]);
  var treeSha = commitRes.json.tree.sha;
  var treeRes = githubApi_(token, 'get', '/git/trees/' + treeSha + '?recursive=1', null, [200]);

  var paths = {};
  var tree = treeRes.json.tree || [];
  for (var i = 0; i < tree.length; i++) {
    if (tree[i].type === 'blob') {
      paths[tree[i].path] = true;
    }
  }
  return {
    paths: paths,
    truncated: Boolean(treeRes.json.truncated)
  };
}

function pathExistsOnBranch_(token, existingState, repoPath) {
  if (existingState.paths[repoPath]) {
    return true;
  }
  if (!existingState.truncated) {
    return false;
  }
  var res = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(CONFIG.TARGET_BRANCH),
    null,
    [200, 404]
  );
  if (res.code === 200) {
    existingState.paths[repoPath] = true;
    return true;
  }
  return false;
}

function putFileToGitHub_(token, repoPath, base64Content, commitMessage) {
  assertNotMainBranch_(CONFIG.TARGET_BRANCH);

  var check = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(CONFIG.TARGET_BRANCH),
    null,
    [200, 404]
  );
  if (check.code === 200) {
    Logger.log('Already exists on GitHub, skipping: ' + repoPath);
    return true;
  }

  var res = githubApi_(
    token,
    'put',
    '/contents/' + encodeRepoPath_(repoPath),
    {
      message: commitMessage,
      content: base64Content,
      branch: CONFIG.TARGET_BRANCH
    },
    [200, 201, 409, 422]
  );
  if (res.code === 200 || res.code === 201) {
    return true;
  }
  Logger.log('WARNING: Could not upload ' + repoPath + ' (HTTP ' + res.code + ').');
  return false;
}

function encodeBranchPath_(branchName) {
  return branchName.split('/').map(encodeURIComponent).join('/');
}

function encodeRepoPath_(repoPath) {
  return repoPath.split('/').map(encodeURIComponent).join('/');
}

// ============================================================================
// TIMER & RESUME HELPERS
// ============================================================================

function isTimeAlmostUp_(startMs) {
  return (Date.now() - startMs) >= CONFIG.MAX_RUN_MS;
}

function loadResumeState_(props) {
  var raw = props.getProperty(CONFIG.PROP_RESUME_STATE);
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch (e) {
    props.deleteProperty(CONFIG.PROP_RESUME_STATE);
    return null;
  }
}

function saveResumeState_(props, stateObj) {
  props.setProperty(CONFIG.PROP_RESUME_STATE, JSON.stringify(stateObj));
}

function scheduleResumeTrigger_(props) {
  cleanupOneShotResumeTriggers_(props);
  var trigger = ScriptApp.newTrigger('syncApprovedModels')
    .timeBased()
    .after(CONFIG.RESUME_DELAY_MS)
    .create();
  props.setProperty(CONFIG.PROP_RESUME_TRIGGER_ID, trigger.getUniqueId());
}

function cleanupOneShotResumeTriggers_(props) {
  var savedId = props.getProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
  if (!savedId) return;
  var triggers = ScriptApp.getProjectTriggers();
  for (var i = 0; i < triggers.length; i++) {
    if (triggers[i].getUniqueId() === savedId) {
      ScriptApp.deleteTrigger(triggers[i]);
    }
  }
  props.deleteProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
}
