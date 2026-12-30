/**
 * Syncity Unlimited — Google Drive -> GitHub Approved Model Sync
 *
 * Copies ONLY Safar-approved 3D models from Google Drive
 * ("Syncity queue" -> "Results" and "Results 2") directly to GitHub
 * as exact binary (base64) via the GitHub REST API.
 *
 * Rules enforced in code:
 * - No AI in the loop; reads docs/APPROVED-MODELS.md live at every run from
 *   "main" and (while unmerged) from "gemini/verdicts".
 * - Imports what docs/APPROVED-MODELS.md approves, never what it rejects.
 * - Target branch is "drive/models" (created from "claude/playtest" if missing).
 * - NEVER touches "main" (hard-blocked for writes).
 * - Skips any model already present on "drive/models", "claude/playtest",
 *   "oc/approved-extras", or "oc/approved-buildings-b", whatever folder it is in.
 * - Writes small <id>.model.json files for zone buildings per docs/MODEL-CATALOGUE.md
 *   (only when both <id>_near.glb and <id>_far.glb are present in that folder).
 * - Reads the GitHub key from Script Properties ("GITHUB_TOKEN"), never from code.
 * - Resumable Drive scan AND resumable upload/metadata phases before Google's 6-min limit.
 * - Retries every GitHub API request with backoff on network errors, 429, and 5xx.
 * - Crash-safe: any error schedules a retry trigger while keeping the hourly trigger alive.
 */

var CONFIG = {
  GITHUB_OWNER: 'farshaikh17',
  GITHUB_REPO: 'syncity-unlimited',
  BASE_BRANCH: 'claude/playtest',
  TARGET_BRANCH: 'drive/models',
  DEST_ROOT: 'assets/models/owner',

  // Live approval document read at every run (in order: main, then unmerged verdicts PR).
  APPROVAL_DOC_PATH: 'docs/APPROVED-MODELS.md',
  APPROVAL_SOURCES: [
    { branch: 'main', required: true },
    { branch: 'gemini/verdicts', required: false }
  ],

  // Skip any model already present on any of these branches, whatever folder it is in.
  // Missing branches (404, e.g. after a PR is merged and deleted) are skipped cleanly.
  DEDUP_BRANCHES: [
    'drive/models',
    'claude/playtest',
    'oc/approved-extras',
    'oc/approved-buildings-b'
  ],

  DRIVE_QUEUE_FOLDER_NAME: 'Syncity queue',
  DRIVE_RESULTS_FOLDERS: ['Results', 'Results 2'],

  // Stop after 4.5 minutes (Google Apps Script hard limit is 6 minutes).
  MAX_RUN_MS: 270000,
  // Delay before automatic continuation run when pausing for time limit.
  RESUME_DELAY_MS: 60000,
  // Delay before automatic retry run after an unexpected error or network outage.
  ERROR_RETRY_DELAY_MS: 120000,
  // GitHub API retry settings (network errors like "Address unavailable", HTTP 429, and 5xx).
  GITHUB_MAX_RETRIES: 4,
  GITHUB_RETRY_BASE_MS: 2000,
  // Safety cap for a single binary upload through UrlFetchApp (~35 MB raw -> ~47 MB base64).
  MAX_FILE_BYTES: 35 * 1024 * 1024,

  // Script Property keys
  PROP_TOKEN: 'GITHUB_TOKEN',
  PROP_QUEUE_FOLDER_ID: 'DRIVE_QUEUE_FOLDER_ID', // Optional override
  PROP_RESUME_STATE: 'SYNC_RESUME_STATE_V3',
  PROP_RESUME_TRIGGER_ID: 'SYNC_RESUME_TRIGGER_ID',
  PROP_HOURLY_ENABLED: 'SYNC_HOURLY_ENABLED'
};

/**
 * Metadata map for legacy prose entries already written in docs/APPROVED-MODELS.md
 * (28-29 Dec 2026). None of these are approved by default: an entry is ONLY enabled
 * if its proseToken actually appears in an Approved line of the live
 * docs/APPROVED-MODELS.md fetched from GitHub at runtime (and is not rejected).
 *
 * All future approvals use the fixed machine-readable line format in
 * docs/APPROVED-MODELS.md and need zero changes to Code.gs:
 *   - APPROVE: <pattern> | folder: <category> | catalogue: <json or none>
 *   - REJECT: <pattern>
 */
var LEGACY_PROSE_CATALOG = [
  // --- Homes (zone buildings) ---
  {
    id: 'mid_rise_apartments_v2',
    proseToken: /\bmid_rise_apartments_v2\b/i,
    fileMatch: /^mid_rise_apartments_v2_(near|mid|far)\.glb$/i,
    zipHints: ['mid_rise_apartments_v2'],
    category: 'homes',
    catalogue: { type: 'homes', density: 2, wealth: [1, 2] }
  },
  {
    id: 'mid_rise_apartments_v3_redo',
    proseToken: /\bmid_rise_apartments_v3_redo\b/i,
    fileMatch: /^mid_rise_apartments_v3_redo_(near|mid|far)\.glb$/i,
    zipHints: ['mid_rise_apartments_v3_redo'],
    category: 'homes',
    catalogue: { type: 'homes', density: 2, wealth: [1, 2] }
  },
  {
    id: 'villa_with_garden_v2',
    proseToken: /\bvilla_with_garden_v2\b/i,
    fileMatch: /^villa_with_garden_v2_(near|mid|far)\.glb$/i,
    zipHints: ['villa_with_garden_v2'],
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: 3 }
  },
  {
    id: 'brick_cottage_v3',
    proseToken: /\bbrick_cottage_v3\b/i,
    supersedes: ['brick_cottage_v2'],
    fileMatch: /^brick_cottage_v3_(near|mid|far)\.glb$/i,
    zipHints: ['brick_cottage_v3'],
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: 1 }
  },
  {
    id: 'w14_six_family_homes',
    proseToken: /\bw14_six_family_homes\b/i,
    folderMatch: /^w14_six_family_homes/i,
    fileMatch: /^(w14_[a-z0-9_]+)_(near|mid|far)\.glb$/i,
    zipHints: ['w14_six_family_homes', 'w14_'],
    category: 'homes',
    catalogue: { type: 'homes', density: 1, wealth: [1, 2] }
  },

  // --- Shops & offices (zone buildings) ---
  {
    id: 'shop_front_v3',
    proseToken: /\bshop_front_v3\b/i,
    fileMatch: /^shop_front_v3_(near|mid|far)\.glb$/i,
    zipHints: ['shop_front_v3'],
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'bakery_and_cafe_v3',
    proseToken: /\bbakery_and_cafe_v3\b/i,
    supersedes: ['bakery_and_cafe_v2'],
    fileMatch: /^bakery_and_cafe_v3_(near|mid|far)\.glb$/i,
    zipHints: ['bakery_and_cafe_v3'],
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'r14_bakery_and_cafe_redo',
    proseToken: /\br14_bakery_and_cafe_redo\b/i,
    fileMatch: /^r14_bakery_and_cafe_redo_(near|mid|far)\.glb$/i,
    zipHints: ['r14_bakery_and_cafe_redo'],
    category: 'shops',
    catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
  },
  {
    id: 'small_office_v3',
    proseToken: /\bsmall_office_v3\b/i,
    supersedes: ['small_office_v2'],
    fileMatch: /^small_office_v3_(near|mid|far)\.glb$/i,
    zipHints: ['small_office_v3'],
    category: 'shops',
    catalogue: { type: 'shops', density: 2, wealth: [1, 2], kinds: ['offices'] }
  },
  {
    id: 'b2_modern_downtown',
    proseToken: /\bb2_modern_downtown\b/i,
    folderMatch: /^b2_modern_downtown/i,
    fileMatch: /^b2_modern_downtown_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['b2_modern_downtown'],
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: [2, 3] }
  },
  {
    id: 'b2_downtown',
    proseToken: /\bb2_downtown\b/i,
    folderMatch: /^b2_downtown/i,
    fileMatch: /^b2_downtown_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['b2_downtown'],
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: [1, 2] }
  },
  {
    id: 'v15_nightlife_more',
    proseToken: /\bv15_nightlife_more\b/i,
    folderMatch: /^v15_more_nightlife/i,
    fileMatch: /^v15_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    excludeFileMatch: /cemeter/i,
    zipHints: ['v15_'],
    category: 'shops',
    catalogue: { type: 'shops', density: 2, wealth: [2, 3] }
  },
  {
    id: 'x8_future_buildings',
    proseToken: /\bx8_\*/i,
    folderMatch: /^x8_future_buildings/i,
    fileMatch: /^x8_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['x8_'],
    category: 'shops',
    catalogue: { type: 'shops', density: 3, wealth: 3 }
  },

  // --- Industry & farms (zone buildings) ---
  {
    id: 'warehouse_v3',
    proseToken: /\bwarehouse_v3\b/i,
    supersedes: ['warehouse_v2'],
    fileMatch: /^warehouse_v3_(near|mid|far)\.glb$/i,
    zipHints: ['warehouse_v3'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'winery_v3',
    proseToken: /\bwinery_v3\b/i,
    supersedes: ['winery_v2'],
    fileMatch: /^winery_v3_(near|mid|far)\.glb$/i,
    zipHints: ['winery_v3'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [2, 3] }
  },
  {
    id: 'wheat_field_v3',
    proseToken: /\bwheat_field_v3\b/i,
    supersedes: ['wheat_field_v2'],
    fileMatch: /^wheat_field_v3_(near|mid|far)\.glb$/i,
    zipHints: ['wheat_field_v3'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'w12_farm_buildings',
    proseToken: /\bw12_farm_buildings\b/i,
    folderMatch: /^w12_farm_buildings/i,
    fileMatch: /^w12_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['w12_'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'w13_dairy_orchard_vineyard',
    proseToken: /\bw13_dairy_orchard_vineyard\b/i,
    folderMatch: /^w13_dairy_orchard_vineyard/i,
    fileMatch: /^w13_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['w13_'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
  },
  {
    id: 'farm_flower_farm',
    proseToken: /\bflower farm\b/i,
    fileMatch: /^farm_flower_farm_(near|mid|far)\.glb$/i,
    zipHints: ['farm_flower_farm', 'flower_farm'],
    category: 'industry',
    catalogue: { type: 'industry', density: 1, wealth: [2, 3] }
  },

  // --- Services, parks, bridges, civic (non-zone: NO .model.json) ---
  {
    id: 'b7_sports_grounds',
    proseToken: /\bb7_sports_grounds\b/i,
    fileMatch: /^b7_sports_grounds[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['b7_sports'],
    category: 'parks',
    catalogue: null
  },
  {
    id: 'softball_ground_v1',
    proseToken: /\bsoftball ground v1\b/i,
    fileMatch: /^softball_ground_v1_(near|mid|far)\.glb$/i,
    zipHints: ['softball_ground_v1'],
    category: 'parks',
    catalogue: null
  },
  {
    id: 'b17_bridges',
    proseToken: /\bb17_bridges\b/i,
    fileMatch: /^(b17_bridges[a-z0-9_]*|cable_stayed_bridge_v2|stone_arch_bridge_v2|viaduct_v2)_(near|mid|far)\.glb$/i,
    zipHints: ['b17_bridges', 'cable_stayed_bridge_v2', 'stone_arch_bridge_v2', 'viaduct_v2'],
    category: 'street_items',
    catalogue: null
  },
  {
    id: 'b6_places_of_worship',
    proseToken: /\bb6_places_of_worship\b/i,
    fileMatch: /^b6_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['b6_'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'b11_schools',
    proseToken: /\bb11 schools\b/i,
    fileMatch: /^b11_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['b11_'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'job4_benches',
    proseToken: /\bjob4 benches\b/i,
    fileMatch: /^job4_[a-z0-9_]*bench[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['job4_'],
    category: 'street_items',
    catalogue: null
  },
  {
    id: 'wind_turbine',
    proseToken: /\bwind turbine\b/i,
    fileMatch: /^wind_turbine[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['wind_turbine'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'r11_cemeteries_redo',
    proseToken: /\br11_cemeteries_redo\b/i,
    fileMatch: /^r11_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['r11_cemeteries_redo', 'r11_'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'r15_passenger_station_redo',
    proseToken: /\br15_passenger_station_redo\b/i,
    fileMatch: /^r15_passenger_station_redo[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['r15_passenger_station_redo'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'x2_power_stations_v3_redo_approved_only',
    proseToken: /\bx2_power_stations_v3_redo\b/i,
    fileMatch: /^x2_[a-z0-9_]*(coal|oil|gas|nuclear)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    excludeFileMatch: /(hydro|solar)/i,
    zipHints: ['x2_power_stations_v3_redo'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'x6_hydro_and_solar_redo',
    proseToken: /\bx6_\*/i,
    folderMatch: /^x6_hydro_and_solar_redo/i,
    fileMatch: /^x6_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['x6_'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'utility_coal_mine',
    proseToken: /\bcoal mine\b/i,
    fileMatch: /^utility_coal_mine_(near|mid|far)\.glb$/i,
    zipHints: ['utility_coal_mine', 'coal_mine'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'sc86_data_center_campus',
    proseToken: /\bSC[-_]?86\b/i,
    fileMatch: /^(sc[-_]?86|data_center_campus)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['sc86', 'sc-86', 'sc_86', 'data_center'],
    category: 'services',
    catalogue: null
  },
  {
    id: 'sc64_electric_car_charging_hub',
    proseToken: /\bSC[-_]?64\b/i,
    fileMatch: /^(sc[-_]?64|electric_car_charging|ev_charging|ev_supercharging)[a-z0-9_]*_(near|mid|far)\.glb$/i,
    zipHints: ['sc64', 'sc-64', 'sc_64', 'ev_charging', 'ev_supercharging', 'electric_car_charging'],
    category: 'services',
    catalogue: null
  },

  // --- Vehicles (non-zone: NO .model.json) ---
  {
    id: 'x7_commercial_vehicles_v2',
    proseToken: /\bx7_\*/i,
    folderMatch: /^x7_commercial_vehicles_v2/i,
    fileMatch: /^x7_[a-z0-9_]+_(near|mid|far)\.glb$/i,
    zipHints: ['x7_'],
    category: 'vehicles',
    catalogue: null
  }
];

/**
 * Legacy prose rejection patterns: ONLY activated if their proseToken appears
 * in a Rejected / Failed / Not-approved line of the live docs/APPROVED-MODELS.md.
 */
var LEGACY_PROSE_REJECTIONS = [
  { proseToken: /\bmid_rise_apartments_v3\b/i, rejectRegex: /mid_rise_apartments_v3(?!_redo)/i },
  { proseToken: /\bvilla_with_garden_v3\b/i, rejectRegex: /villa_with_garden_v3(?!_redo)/i },
  { proseToken: /\bx4_side_menu_3d_icons\b/i, rejectRegex: /x4_side_menu_3d_icons/i },
  { proseToken: /\bcommercial_vehicles_redo\b/i, rejectRegex: /commercial_vehicles_redo/i },
  { proseToken: /\bfuture_buildings_redo\b/i, rejectRegex: /future_buildings_redo/i },
  { proseToken: /\bpower stations redo\b/i, rejectRegex: /power_stations_redo/i },
  { proseToken: /\bsewage and water works\b/i, rejectRegex: /sewage_and_water_works/i },
  { proseToken: /\bSC[-_]?85\b/i, rejectRegex: /(lotus_conservatory|\bsc[-_]?85\b)(?!.*redo)/i },
  { proseToken: /\bL5[-_]?23\b/i, rejectRegex: /\bl5[-_]?23\b(?!.*redo)/i },
  { proseToken: /\bL2[-_]?14\b/i, rejectRegex: /\bl2[-_]?14\b(?!.*redo)/i },
  { proseToken: /\bL2[-_]?16\b/i, rejectRegex: /\bl2[-_]?16\b(?!.*redo)/i },
  { proseToken: /\bcurved tile roof\b/i, rejectRegex: /curved_tile_roof(?!.*redo)/i },
  { proseToken: /\bpainted plaster wall\b/i, rejectRegex: /painted_plaster_wall(?!.*redo)/i },
  { proseToken: /\bclock tower\b/i, rejectRegex: /clock_tower(?!.*redo)/i }
];

// ============================================================================
// PUBLIC ENTRY POINTS (run these from the Apps Script toolbar or timer)
// ============================================================================

/**
 * Main sync function. Safe to run manually or on a time-based trigger.
 * Automatically pauses and schedules a continuation if nearing Google's 6-min limit,
 * and schedules a retry if an unexpected error occurs (keeping the hourly trigger alive).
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
 * Installs a recurring hourly timer for syncApprovedModels() without deleting
 * any active one-shot resume trigger, and marks hourly sync as enabled so it
 * self-heals if ever removed unexpectedly.
 */
function installHourlyTrigger() {
  var props = PropertiesService.getScriptProperties();
  props.setProperty(CONFIG.PROP_HOURLY_ENABLED, 'true');

  var resumeId = props.getProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
  var triggers = ScriptApp.getProjectTriggers();
  var removed = 0;
  for (var i = 0; i < triggers.length; i++) {
    if (triggers[i].getUniqueId() !== resumeId) {
      ScriptApp.deleteTrigger(triggers[i]);
      removed++;
    }
  }

  ScriptApp.newTrigger('syncApprovedModels')
    .timeBased()
    .everyHours(1)
    .create();
  Logger.log('Installed hourly trigger for syncApprovedModels() (replaced ' + removed + ' old recurring trigger(s)).');
}

/**
 * Removes all triggers (recurring and one-shot resume triggers) for this script
 * and disables automatic hourly self-healing.
 */
function removeAllTriggers() {
  var props = PropertiesService.getScriptProperties();
  props.setProperty(CONFIG.PROP_HOURLY_ENABLED, 'false');
  var triggers = ScriptApp.getProjectTriggers();
  for (var i = 0; i < triggers.length; i++) {
    ScriptApp.deleteTrigger(triggers[i]);
  }
  props.deleteProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
  Logger.log('Removed ' + triggers.length + ' trigger(s) and disabled hourly sync.');
}

/**
 * Clears any saved resume cursor (both scan and upload phases) so the next run
 * starts a fresh scan from the beginning.
 */
function resetResumeState() {
  var props = PropertiesService.getScriptProperties();
  clearResumeState_(props);
  cleanupOneShotResumeTriggers_(props);
  Logger.log('Cleared saved resume state.');
}

// ============================================================================
// CORE SYNC ENGINE (RESUMABLE SCAN + RESUMABLE UPLOAD + CRASH-SAFE CHAIN)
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

  var props = PropertiesService.getScriptProperties();

  try {
    if (!dryRun) {
      ensureHourlyTriggerAlive_(props);
    }

    var token = getGitHubToken_();
    var stats = {
      dryRun: dryRun,
      approvalSourcesRead: [],
      dedupBranchesScanned: [],
      activeApproveRules: 0,
      activeRejectRules: 0,
      foldersScanned: 0,
      zipsInspected: 0,
      uploadedGlbs: 0,
      uploadedMeta: 0,
      skippedExisting: 0,
      skippedRejected: 0,
      skippedTooLarge: 0,
      skippedIncompleteZone: 0,
      errors: 0,
      pausedForTimeLimit: false,
      pausedPhase: null
    };

    // 1. Load live approval & rejection rules from docs/APPROVED-MODELS.md
    //    on main (required) and gemini/verdicts (optional while unmerged).
    var rules = loadLiveApprovalRules_(token, startMs);
    stats.approvalSourcesRead = rules.sourcesRead;
    stats.activeApproveRules = rules.approveRules.length;
    stats.activeRejectRules = rules.rejectRules.length;
    Logger.log(
      'Loaded live rules from [' + rules.sourcesRead.join(', ') + ']: ' +
      rules.approveRules.length + ' approve rule(s), ' +
      rules.rejectRules.length + ' reject rule(s).'
    );

    if (rules.approveRules.length === 0) {
      Logger.log('No active approval rules found in docs/APPROVED-MODELS.md. Nothing to import.');
      if (!dryRun) {
        clearResumeState_(props);
        cleanupOneShotResumeTriggers_(props);
      }
      return stats;
    }

    // 2. Ensure target branch drive/models exists (created from claude/playtest).
    var branchSha = ensureTargetBranch_(token, dryRun, startMs);

    // 3. Build cross-branch deduplication inventory (folder-agnostic across
    //    drive/models, claude/playtest, oc/approved-extras, oc/approved-buildings-b).
    var existingState = fetchCrossBranchInventory_(token, branchSha, startMs);
    stats.dedupBranchesScanned = existingState.branchesScanned;
    Logger.log(
      'Cross-branch dedup inventory ready from [' + existingState.branchesScanned.join(', ') + ']: ' +
      Object.keys(existingState.glbBasenames).length + ' existing .glb file(s), ' +
      Object.keys(existingState.metaBasenames).length + ' existing .model.json file(s).'
    );

    // 4. Load saved resume state (scan phase OR upload phase) or initialize a fresh scan.
    var state = dryRun ? null : loadResumeState_(props);
    if (!state || !state.phase) {
      state = initScanState_();
      Logger.log('Starting fresh Drive scan across ' + state.pendingFolders.length + ' root Results folder(s).');
    } else if (state.phase === 'scan') {
      Logger.log(
        'Resuming Drive scan: ' + state.pendingFolders.length + ' folder(s) left, ' +
        state.items.length + ' candidate item(s) found so far.'
      );
    } else if (state.phase === 'upload') {
      Logger.log(
        'Resuming upload phase at item ' + (state.nextIndex || 0) + ' of ' + state.items.length + '.'
      );
    }

    // PHASE A: Resumable Drive scan (saves exact folder + file cursor on time limit).
    if (state.phase === 'scan') {
      var scanFinished = advanceDriveScan_(state, rules, existingState, stats, startMs);
      if (!scanFinished) {
        stats.pausedForTimeLimit = true;
        stats.pausedPhase = 'scan';
        if (!dryRun) {
          saveResumeState_(props, state);
          scheduleResumeTrigger_(props, CONFIG.RESUME_DELAY_MS);
        }
        Logger.log(
          'Approaching time limit during Drive scan (' + state.pendingFolders.length +
          ' folder(s) remaining, ' + state.items.length + ' candidate(s) found, ' +
          stats.zipsInspected + ' zip(s) inspected). Saved scan position and scheduled resume.'
        );
        return stats;
      }

      // Deterministic sort before transitioning to upload phase.
      state.items.sort(function (a, b) {
        return a.destPath < b.destPath ? -1 : (a.destPath > b.destPath ? 1 : 0);
      });
      state.phase = 'upload';
      state.nextIndex = 0;
      delete state.pendingFolders;
      delete state.scannedFileIds;
      Logger.log(
        'Drive scan complete (' + stats.foldersScanned + ' folder(s), ' +
        stats.zipsInspected + ' zip(s) inspected): ' +
        state.items.length + ' approved candidate file(s) queued.'
      );
    }

    var workItems = state.items || [];
    var cursorIndex = state.nextIndex || 0;

    // Collect all zone building candidates across the full queue.
    var zoneModelCandidates = {};
    for (var z = 0; z < workItems.length; z++) {
      if (workItems[z].catalogue) {
        registerZoneCandidate_(zoneModelCandidates, workItems[z]);
      }
    }

    // PHASE B: Upload missing approved GLBs.
    for (var i = cursorIndex; i < workItems.length; i++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        stats.pausedPhase = 'upload';
        if (!dryRun) {
          state.nextIndex = i;
          saveResumeState_(props, state);
          scheduleResumeTrigger_(props, CONFIG.RESUME_DELAY_MS);
        }
        Logger.log(
          'Approaching Google time limit at item ' + i + '/' + workItems.length +
          '. Saved progress and scheduled resume.'
        );
        return stats;
      }

      var item = workItems[i];
      var destPath = item.destPath;

      // Re-check live rejection rules even on resumed slices so newly rejected items never upload.
      if (isRejectedByRules_(rules, item.sourceFolder || '', item.fileName)) {
        stats.skippedRejected++;
        Logger.log('SKIP (rejected by live docs/APPROVED-MODELS.md): ' + item.fileName);
        continue;
      }

      // Cross-branch, folder-agnostic dedup check.
      var existingMatch = findExistingGlb_(token, existingState, destPath, item.fileName, startMs);
      if (existingMatch) {
        stats.skippedExisting++;
        if (dryRun) {
          Logger.log('[DRY RUN] SKIP (already on ' + existingMatch + '): ' + item.fileName);
        }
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
        markUploadedGlb_(existingState, destPath, item.fileName);
        continue;
      }

      var base64Content = Utilities.base64Encode(bytes);
      var ok = putFileToGitHub_(
        token,
        destPath,
        base64Content,
        'Add approved model ' + item.fileName + ' from Google Drive',
        startMs
      );
      if (ok) {
        stats.uploadedGlbs++;
        markUploadedGlb_(existingState, destPath, item.fileName);
        Logger.log('Uploaded: ' + destPath);
      } else {
        stats.errors++;
      }
    }

    // PHASE C: Write <id>.model.json description files for approved zone buildings
    // (only if not already on ANY dedup branch and both near & far GLBs exist on drive/models).
    var modelKeys = Object.keys(zoneModelCandidates);
    for (var m = 0; m < modelKeys.length; m++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        stats.pausedPhase = 'meta';
        if (!dryRun) {
          state.nextIndex = workItems.length;
          saveResumeState_(props, state);
          scheduleResumeTrigger_(props, CONFIG.RESUME_DELAY_MS);
        }
        Logger.log('Approaching time limit while writing .model.json files. Scheduled resume.');
        return stats;
      }

      var cand = zoneModelCandidates[modelKeys[m]];
      var metaFileName = cand.modelId + '.model.json';
      var metaPath = cand.folderPath + '/' + metaFileName;

      if (isRejectedByRules_(rules, '', cand.modelId + '_near.glb')) {
        continue;
      }

      if (findExistingMeta_(token, existingState, metaPath, metaFileName, startMs)) {
        continue;
      }

      var nearPath = cand.folderPath + '/' + cand.modelId + '_near.glb';
      var farPath = cand.folderPath + '/' + cand.modelId + '_far.glb';
      var hasNear = pathExistsOnTargetBranch_(token, existingState, nearPath, startMs);
      var hasFar = pathExistsOnTargetBranch_(token, existingState, farPath, startMs);

      if (!hasNear || !hasFar) {
        var nearElsewhere = existingState.glbBasenames[(cand.modelId + '_near.glb').toLowerCase()];
        if (!nearElsewhere) {
          stats.skippedIncompleteZone++;
          Logger.log(
            'SKIP .model.json (missing near or far GLB): ' + metaPath +
            ' (near=' + hasNear + ', far=' + hasFar + ')'
          );
        }
        continue;
      }

      validateCatalogueJson_(cand.catalogue);
      var jsonText = JSON.stringify(cand.catalogue, null, 2) + '\n';

      if (dryRun) {
        Logger.log('[DRY RUN] Would create catalogue file: ' + metaPath + ' -> ' + JSON.stringify(cand.catalogue));
        stats.uploadedMeta++;
        markUploadedMeta_(existingState, metaPath, metaFileName);
        continue;
      }

      var metaBase64 = Utilities.base64Encode(Utilities.newBlob(jsonText, 'application/json').getBytes());
      var metaOk = putFileToGitHub_(
        token,
        metaPath,
        metaBase64,
        'Add catalogue description ' + metaFileName,
        startMs
      );
      if (metaOk) {
        stats.uploadedMeta++;
        markUploadedMeta_(existingState, metaPath, metaFileName);
        Logger.log('Created: ' + metaPath);
      } else {
        stats.errors++;
      }
    }

    // Completed full pass cleanly — clear resume state and any one-shot resume trigger
    // (leaving the recurring hourly trigger intact).
    if (!dryRun) {
      clearResumeState_(props);
      cleanupOneShotResumeTriggers_(props);
      ensureHourlyTriggerAlive_(props);
    }

    Logger.log('Sync complete: ' + JSON.stringify(stats));
    return stats;
  } catch (err) {
    Logger.log('ERROR in runSync_: ' + (err && err.stack ? err.stack : err));
    if (!dryRun) {
      // Never let a crash end the chain: keep saved resume state, schedule a retry,
      // and ensure the recurring hourly trigger is still alive.
      try {
        scheduleResumeTrigger_(props, CONFIG.ERROR_RETRY_DELAY_MS);
        ensureHourlyTriggerAlive_(props);
        Logger.log(
          'Scheduled automatic retry in ' + Math.round(CONFIG.ERROR_RETRY_DELAY_MS / 1000) +
          's after error; hourly trigger kept alive.'
        );
      } catch (schedErr) {
        Logger.log('WARNING: Could not schedule retry trigger after error: ' + schedErr);
      }
    }
    throw err;
  } finally {
    lock.releaseLock();
  }
}

// ============================================================================
// LIVE APPROVAL DOCUMENT FETCHER & PARSER (docs/APPROVED-MODELS.md)
// ============================================================================

function loadLiveApprovalRules_(token, startMs) {
  var docs = [];
  var sourcesRead = [];

  for (var i = 0; i < CONFIG.APPROVAL_SOURCES.length; i++) {
    var src = CONFIG.APPROVAL_SOURCES[i];
    var content = fetchRepoTextFile_(token, CONFIG.APPROVAL_DOC_PATH, src.branch, !src.required, startMs);
    if (content !== null) {
      docs.push({ branch: src.branch, text: content });
      sourcesRead.push(src.branch);
    } else {
      Logger.log('Optional approval branch "' + src.branch + '" not found (404), skipping.');
    }
  }

  var parsed = parseApprovalDocuments_(docs);
  parsed.sourcesRead = sourcesRead;
  return parsed;
}

function parseApprovalDocuments_(docs) {
  var approveRules = [];
  var rejectRules = [];
  var seenApproveIds = {};
  var approvedProseLines = [];
  var rejectedProseLines = [];

  for (var d = 0; d < docs.length; d++) {
    var text = String(docs[d].text || '');
    var lines = text.split(/\r?\n/);
    var inRejectedSection = false;

    for (var i = 0; i < lines.length; i++) {
      var rawLine = lines[i];
      var trimmed = rawLine.trim();
      if (!trimmed) continue;

      if (/^#{1,6}\s+/.test(trimmed)) {
        inRejectedSection = /(rejected|failed|not approved|do not import)/i.test(trimmed);
        continue;
      }

      var approveMatch = trimmed.match(/^(?:[-*]\s+)?APPROVE\s*:\s*(.+)$/i);
      if (approveMatch) {
        var structuredApprove = parseStructuredApproveLine_(approveMatch[1]);
        if (structuredApprove) {
          var key = 'structured:' + structuredApprove.id;
          if (!seenApproveIds[key]) {
            seenApproveIds[key] = true;
            approveRules.push(structuredApprove);
          }
        }
        continue;
      }

      var rejectMatch = trimmed.match(/^(?:[-*]\s+)?REJECT\s*:\s*(.+)$/i);
      if (rejectMatch) {
        var structuredReject = parseStructuredRejectLine_(rejectMatch[1]);
        if (structuredReject) {
          rejectRules.push(structuredReject);
        }
        continue;
      }

      var isRejectedLead = /^(?:[-*]\s+)?(rejected|failed|not approved|do not import)\b/i.test(trimmed);
      if (inRejectedSection || isRejectedLead) {
        rejectedProseLines.push(trimmed);
      } else {
        approvedProseLines.push(trimmed);
      }
    }
  }

  var approvedProse = approvedProseLines.join('\n');
  var rejectedProse = rejectedProseLines.join('\n');

  for (var c = 0; c < LEGACY_PROSE_CATALOG.length; c++) {
    var entry = LEGACY_PROSE_CATALOG[c];
    if (entry.proseToken.test(approvedProse)) {
      var legacyKey = 'legacy:' + entry.id;
      if (!seenApproveIds[legacyKey]) {
        seenApproveIds[legacyKey] = true;
        approveRules.push({
          id: entry.id,
          source: 'legacy',
          folderMatch: entry.folderMatch || null,
          fileMatch: entry.fileMatch,
          excludeFileMatch: entry.excludeFileMatch || null,
          zipHints: entry.zipHints || [entry.id],
          category: entry.category,
          catalogue: entry.catalogue
        });
      }
      if (entry.supersedes) {
        for (var s = 0; s < entry.supersedes.length; s++) {
          rejectRules.push(buildStemRejectRule_(entry.supersedes[s]));
        }
      }
    }
  }

  for (var r = 0; r < LEGACY_PROSE_REJECTIONS.length; r++) {
    var rej = LEGACY_PROSE_REJECTIONS[r];
    if (rej.proseToken.test(rejectedProse)) {
      rejectRules.push({
        pattern: rej.proseToken.source,
        test: function (regex) {
          return function (folderName, fileName) {
            return regex.test(folderName || '') || regex.test(fileName || '');
          };
        }(rej.rejectRegex)
      });
    }
  }

  return {
    approveRules: approveRules,
    rejectRules: rejectRules
  };
}

function stripTicks_(str) {
  return String(str || '').trim().replace(/^`+|`+$/g, '').trim();
}

function parseStructuredApproveLine_(body) {
  var parts = body.split('|');
  var pattern = stripTicks_(parts[0]);
  if (!pattern) {
    Logger.log('WARNING: Ignoring empty APPROVE line.');
    return null;
  }

  var category = null;
  var catalogue = null;
  var excludePatterns = [];
  var folderMatchPattern = null;

  for (var i = 1; i < parts.length; i++) {
    var seg = parts[i].trim();
    if (!seg) continue;
    var colonIdx = seg.indexOf(':');
    if (colonIdx === -1) continue;

    var key = seg.slice(0, colonIdx).trim().toLowerCase();
    var val = stripTicks_(seg.slice(colonIdx + 1));

    if (key === 'folder' || key === 'category') {
      category = val.toLowerCase();
    } else if (key === 'catalogue' || key === 'catalog') {
      if (!val || /^none$/i.test(val) || /^null$/i.test(val)) {
        catalogue = null;
      } else {
        try {
          var parsedCat = JSON.parse(val);
          validateCatalogueJson_(parsedCat);
          catalogue = parsedCat;
        } catch (e) {
          Logger.log('WARNING: Ignoring APPROVE "' + pattern + '" due to invalid catalogue JSON: ' + e.message);
          return null;
        }
      }
    } else if (key === 'exclude') {
      var exList = val.split(',');
      for (var eIdx = 0; eIdx < exList.length; eIdx++) {
        var ex = stripTicks_(exList[eIdx]);
        if (ex) excludePatterns.push(ex);
      }
    } else if (key === 'drive_folder') {
      folderMatchPattern = val;
    }
  }

  if (!category || !/^[a-z0-9_-]+$/.test(category)) {
    Logger.log('WARNING: Ignoring APPROVE "' + pattern + '" due to missing/invalid folder: "' + category + '".');
    return null;
  }

  var fileMatch = globPatternToGlbRegex_(pattern);
  var excludeFileMatch = null;
  if (excludePatterns.length > 0) {
    var exParts = excludePatterns.map(function (p) {
      return escapeRegex_(p).replace(/\\\*/g, '.*');
    });
    excludeFileMatch = new RegExp('(' + exParts.join('|') + ')', 'i');
  }

  var folderMatch = folderMatchPattern ? globPatternToFolderRegex_(folderMatchPattern) : null;
  var zipHints = deriveZipHintsFromPattern_(pattern);

  return {
    id: pattern.toLowerCase(),
    source: 'structured',
    folderMatch: folderMatch,
    fileMatch: fileMatch,
    excludeFileMatch: excludeFileMatch,
    zipHints: zipHints,
    category: category,
    catalogue: catalogue
  };
}

function parseStructuredRejectLine_(body) {
  var pattern = stripTicks_(body.split('|')[0]);
  if (!pattern) return null;

  if (pattern.indexOf('*') !== -1) {
    var globRe = new RegExp('^' + escapeRegex_(pattern).replace(/\\\*/g, '.*') + '$', 'i');
    var subRe = new RegExp(escapeRegex_(pattern).replace(/\\\*/g, '.*'), 'i');
    return {
      pattern: pattern,
      test: function (folderName, fileName) {
        var stem = extractModelStem_(fileName);
        if (stem && globRe.test(stem)) return true;
        if (fileName && subRe.test(fileName)) return true;
        if (folderName && subRe.test(folderName)) return true;
        return false;
      }
    };
  }

  return buildStemRejectRule_(pattern);
}

function buildStemRejectRule_(exactName) {
  var norm = String(exactName || '').trim().toLowerCase();
  var escaped = escapeRegex_(norm);
  var exactGlbRe = new RegExp('^' + escaped + '_(near|mid|far)\\.glb$', 'i');
  var exactFolderRe = new RegExp('^' + escaped + '$', 'i');
  return {
    pattern: norm,
    test: function (folderName, fileName) {
      var fn = String(fileName || '').trim();
      var stem = extractModelStem_(fn);
      if (stem && stem.toLowerCase() === norm) return true;
      if (fn && exactGlbRe.test(fn)) return true;
      if (folderName && exactFolderRe.test(String(folderName).trim())) return true;
      return false;
    }
  };
}

function globPatternToGlbRegex_(pattern) {
  var clean = pattern.replace(/\.glb$/i, '').replace(/_(near|mid|far)$/i, '');
  var escaped = escapeRegex_(clean).replace(/\\\*/g, '[^/]*');
  return new RegExp('^' + escaped + '_(near|mid|far)\\.glb$', 'i');
}

function globPatternToFolderRegex_(pattern) {
  var escaped = escapeRegex_(pattern).replace(/\\\*/g, '.*');
  return new RegExp('^' + escaped + '$', 'i');
}

function deriveZipHintsFromPattern_(pattern) {
  var clean = pattern.replace(/\.glb$/i, '').replace(/_(near|mid|far)$/i, '');
  var prefix = clean.split('*')[0].replace(/[-_]+$/, '');
  var hints = [];
  if (prefix.length >= 2) {
    hints.push(prefix.toLowerCase());
    if (prefix.indexOf('_') !== -1) {
      hints.push(prefix.replace(/_/g, '-').toLowerCase());
    }
    if (prefix.indexOf('-') !== -1) {
      hints.push(prefix.replace(/-/g, '_').toLowerCase());
    }
  }
  return hints;
}

function escapeRegex_(str) {
  return String(str).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function extractModelStem_(fileName) {
  var m = String(fileName || '').match(/^(.+)_(near|mid|far)\.glb$/i);
  return m ? m[1] : null;
}

// ============================================================================
// RESUMABLE DRIVE DISCOVERY & RULE MATCHING
// ============================================================================

/**
 * Initializes a serializable BFS scan state starting at Syncity queue ->
 * Results and Results 2.
 */
function initScanState_() {
  var queueFolder = findQueueFolder_();
  var pendingFolders = [];

  for (var i = 0; i < CONFIG.DRIVE_RESULTS_FOLDERS.length; i++) {
    var resultsName = CONFIG.DRIVE_RESULTS_FOLDERS[i];
    var folders = queueFolder.getFoldersByName(resultsName);
    while (folders.hasNext()) {
      var rf = folders.next();
      pendingFolders.push({
        id: rf.getId(),
        name: ''
      });
    }
  }

  return {
    phase: 'scan',
    pendingFolders: pendingFolders,
    scannedFileIds: {},
    items: [],
    nextIndex: 0
  };
}

/**
 * Advances the Drive scan from its saved folder/file cursor until either all
 * pending folders are finished (returns true) or MAX_RUN_MS is approached
 * (returns false, preserving state for the next resume slice).
 */
function advanceDriveScan_(state, rules, existingState, stats, startMs) {
  var seenDestPaths = {};
  for (var k = 0; k < state.items.length; k++) {
    seenDestPaths[state.items[k].destPath] = true;
  }

  while (state.pendingFolders.length > 0) {
    if (isTimeAlmostUp_(startMs)) return false;

    var cur = state.pendingFolders[0];
    var folder = DriveApp.getFolderById(cur.id);
    var folderName = cur.name || folder.getName();

    // 1. Inspect files directly inside this folder (skipping files already scanned in an earlier slice).
    var files = folder.getFiles();
    while (files.hasNext()) {
      if (isTimeAlmostUp_(startMs)) return false;

      var file = files.next();
      var fileId = file.getId();
      if (state.scannedFileIds[fileId]) {
        continue;
      }

      var fileName = file.getName();
      if (/\.glb$/i.test(fileName)) {
        var rule = matchApprovedRule_(rules, folderName, fileName);
        if (rule) {
          maybeAddWorkItem_(state.items, seenDestPaths, existingState, {
            sourceType: 'file',
            sourceFolder: folderName,
            fileId: fileId,
            zipEntryName: null,
            fileName: fileName,
            category: rule.category,
            catalogue: rule.catalogue,
            destPath: CONFIG.DEST_ROOT + '/' + rule.category + '/' + fileName
          });
        }
      } else if (/\.zip$/i.test(fileName)) {
        if (!isRejectedByRules_(rules, folderName, fileName) &&
            zipMayContainApproved_(rules, folderName, fileName)) {
          if (isTimeAlmostUp_(startMs)) return false;
          stats.zipsInspected++;
          try {
            var unzipped = Utilities.unzip(file.getBlob());
            for (var z = 0; z < unzipped.length; z++) {
              var entryBlob = unzipped[z];
              var entryPath = entryBlob.getName();
              var baseName = entryPath.split('/').pop();
              if (!/\.glb$/i.test(baseName)) continue;

              var zipRule = matchApprovedRule_(rules, folderName, baseName);
              if (zipRule) {
                maybeAddWorkItem_(state.items, seenDestPaths, existingState, {
                  sourceType: 'zip',
                  sourceFolder: folderName,
                  fileId: fileId,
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

      state.scannedFileIds[fileId] = true;
    }

    // 2. Queue non-rejected subfolders, then mark this folder complete.
    var subFolders = folder.getFolders();
    while (subFolders.hasNext()) {
      var sub = subFolders.next();
      if (isRejectedByRules_(rules, sub.getName(), '')) continue;
      state.pendingFolders.push({
        id: sub.getId(),
        name: sub.getName()
      });
    }

    state.pendingFolders.shift();
    state.scannedFileIds = {}; // Reset per-folder file cursor so saved state stays compact.
    stats.foldersScanned++;
  }

  return true;
}

function maybeAddWorkItem_(items, seenDestPaths, existingState, item) {
  if (seenDestPaths[item.destPath]) return;

  // Keep the saved queue compact: if the GLB already exists on ANY dedup branch
  // AND (either it needs no .model.json or its .model.json also already exists),
  // skip queueing it at all.
  var glbLower = String(item.fileName || '').toLowerCase();
  var glbExistsAnywhere = Boolean(existingState.glbBasenames[glbLower]);
  if (glbExistsAnywhere) {
    if (!item.catalogue) {
      return;
    }
    var stem = extractModelStem_(item.fileName);
    var metaLower = stem ? (stem + '.model.json').toLowerCase() : '';
    var metaExistsAnywhere = metaLower ? Boolean(existingState.metaBasenames[metaLower]) : false;
    var glbOnTarget = Boolean(existingState.targetPaths[item.destPath]);
    // If .model.json already exists anywhere OR the GLB lives only on another branch (not drive/models),
    // we will neither upload the GLB nor create an orphaned .model.json.
    if (metaExistsAnywhere || !glbOnTarget) {
      return;
    }
  }

  seenDestPaths[item.destPath] = true;
  items.push(item);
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

function isRejectedByRules_(rules, folderName, fileName) {
  for (var i = 0; i < rules.rejectRules.length; i++) {
    if (rules.rejectRules[i].test(folderName, fileName)) {
      return true;
    }
  }
  return false;
}

function matchApprovedRule_(rules, folderName, fileName) {
  if (isRejectedByRules_(rules, folderName, fileName)) {
    return null;
  }

  for (var i = 0; i < rules.approveRules.length; i++) {
    var rule = rules.approveRules[i];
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

function zipMayContainApproved_(rules, folderName, zipName) {
  if (isRejectedByRules_(rules, folderName, zipName)) return false;
  var combined = (folderName + '/' + zipName).toLowerCase();

  for (var i = 0; i < rules.approveRules.length; i++) {
    var hints = rules.approveRules[i].zipHints || [];
    for (var h = 0; h < hints.length; h++) {
      if (hints[h] && combined.indexOf(hints[h]) !== -1) {
        return true;
      }
    }
  }
  return false;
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
  var modelId = extractModelStem_(item.fileName);
  if (!modelId) return;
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

function validateCatalogueJson_(obj) {
  if (!obj || typeof obj !== 'object' || Array.isArray(obj)) {
    throw new Error('Catalogue .model.json must be a JSON object.');
  }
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
// GITHUB REST API HELPERS (WITH RETRY) & CROSS-BRANCH DEDUPLICATION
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

/**
 * Calls the GitHub REST API with automatic retries and exponential backoff on
 * transient network errors (e.g., "Address unavailable", DNS/timeout) and HTTP 429 / 5xx.
 */
function githubApi_(token, method, endpoint, payloadObj, allowStatusCodes, startMs) {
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

  var allowed = allowStatusCodes || [200, 201];
  var maxRetries = CONFIG.GITHUB_MAX_RETRIES || 4;
  var baseDelayMs = CONFIG.GITHUB_RETRY_BASE_MS || 2000;
  var lastErr = null;

  for (var attempt = 0; attempt <= maxRetries; attempt++) {
    var resp = null;
    try {
      resp = UrlFetchApp.fetch(url, opts);
    } catch (fetchErr) {
      lastErr = fetchErr;
      var canRetryNet = (attempt < maxRetries) && (!startMs || !isTimeAlmostUp_(startMs));
      if (canRetryNet) {
        var netDelay = baseDelayMs * Math.pow(2, attempt);
        Logger.log(
          'GitHub network error on ' + method.toUpperCase() + ' ' + endpoint +
          ' (attempt ' + (attempt + 1) + '/' + (maxRetries + 1) + '): ' + fetchErr.message +
          '. Retrying in ' + Math.round(netDelay / 1000) + 's...'
        );
        Utilities.sleep(netDelay);
        continue;
      }
      throw new Error(
        'GitHub network error on ' + method.toUpperCase() + ' ' + endpoint +
        ' after ' + (attempt + 1) + ' attempt(s): ' + fetchErr.message
      );
    }

    var code = resp.getResponseCode();
    var text = resp.getContentText();

    if (allowed.indexOf(code) !== -1) {
      return {
        code: code,
        json: text ? JSON.parse(text) : null
      };
    }

    var isTransientHttp = (code >= 500 && code < 600) || code === 429;
    var canRetryHttp = isTransientHttp && (attempt < maxRetries) && (!startMs || !isTimeAlmostUp_(startMs));
    if (canRetryHttp) {
      var httpDelay = baseDelayMs * Math.pow(2, attempt);
      Logger.log(
        'GitHub transient HTTP ' + code + ' on ' + method.toUpperCase() + ' ' + endpoint +
        ' (attempt ' + (attempt + 1) + '/' + (maxRetries + 1) + '). Retrying in ' +
        Math.round(httpDelay / 1000) + 's...'
      );
      Utilities.sleep(httpDelay);
      continue;
    }

    throw new Error('GitHub API ' + method + ' ' + endpoint + ' failed (' + code + '): ' + text);
  }

  throw lastErr || new Error('GitHub API ' + method + ' ' + endpoint + ' failed after retries.');
}

function fetchRepoTextFile_(token, repoPath, branchName, optional, startMs) {
  var res = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(branchName),
    null,
    optional ? [200, 404] : [200],
    startMs
  );
  if (res.code === 404) {
    return null;
  }
  var b64 = String((res.json && res.json.content) || '').replace(/\s+/g, '');
  var bytes = Utilities.base64Decode(b64);
  return Utilities.newBlob(bytes).getDataAsString('UTF-8');
}

function ensureTargetBranch_(token, dryRun, startMs) {
  assertNotMainBranch_(CONFIG.TARGET_BRANCH);

  var refRes = githubApi_(
    token,
    'get',
    '/git/ref/heads/' + encodeBranchPath_(CONFIG.TARGET_BRANCH),
    null,
    [200, 404],
    startMs
  );
  if (refRes.code === 200) {
    return refRes.json.object.sha;
  }

  var baseRes = githubApi_(
    token,
    'get',
    '/git/ref/heads/' + encodeBranchPath_(CONFIG.BASE_BRANCH),
    null,
    [200],
    startMs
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
    [201],
    startMs
  );
  Logger.log('Created branch "' + CONFIG.TARGET_BRANCH + '" from "' + CONFIG.BASE_BRANCH + '".');
  return baseSha;
}

function fetchCrossBranchInventory_(token, targetBranchSha, startMs) {
  var inventory = {
    branchesScanned: [],
    targetPaths: {},
    anyBranchPaths: {},
    glbBasenames: {},
    metaBasenames: {},
    targetTruncated: false
  };

  for (var i = 0; i < CONFIG.DEDUP_BRANCHES.length; i++) {
    var branch = CONFIG.DEDUP_BRANCHES[i];
    var commitSha = null;

    if (branch === CONFIG.TARGET_BRANCH) {
      commitSha = targetBranchSha;
    } else {
      var refRes = githubApi_(
        token,
        'get',
        '/git/ref/heads/' + encodeBranchPath_(branch),
        null,
        [200, 404],
        startMs
      );
      if (refRes.code === 404) {
        Logger.log('Dedup branch "' + branch + '" not found (404), skipping.');
        continue;
      }
      commitSha = refRes.json.object.sha;
    }

    var commitRes = githubApi_(token, 'get', '/git/commits/' + commitSha, null, [200], startMs);
    var treeSha = commitRes.json.tree.sha;
    var treeRes = githubApi_(token, 'get', '/git/trees/' + treeSha + '?recursive=1', null, [200], startMs);

    inventory.branchesScanned.push(branch);
    if (branch === CONFIG.TARGET_BRANCH && treeRes.json.truncated) {
      inventory.targetTruncated = true;
    }

    var tree = treeRes.json.tree || [];
    for (var t = 0; t < tree.length; t++) {
      if (tree[t].type !== 'blob') continue;
      var p = tree[t].path;
      var loc = branch + ':' + p;

      if (branch === CONFIG.TARGET_BRANCH) {
        inventory.targetPaths[p] = true;
      }
      if (!inventory.anyBranchPaths[p]) {
        inventory.anyBranchPaths[p] = loc;
      }

      var baseName = p.split('/').pop().toLowerCase();
      if (/\.glb$/i.test(baseName)) {
        if (!inventory.glbBasenames[baseName]) {
          inventory.glbBasenames[baseName] = loc;
        }
      } else if (/\.model\.json$/i.test(baseName)) {
        if (!inventory.metaBasenames[baseName]) {
          inventory.metaBasenames[baseName] = loc;
        }
      }
    }
  }

  return inventory;
}

function findExistingGlb_(token, inventory, destPath, fileName, startMs) {
  if (inventory.anyBranchPaths[destPath]) {
    return inventory.anyBranchPaths[destPath];
  }
  var baseLower = String(fileName || '').toLowerCase();
  if (inventory.glbBasenames[baseLower]) {
    return inventory.glbBasenames[baseLower];
  }
  if (pathExistsOnTargetBranch_(token, inventory, destPath, startMs)) {
    return CONFIG.TARGET_BRANCH + ':' + destPath;
  }
  return null;
}

function findExistingMeta_(token, inventory, metaPath, metaFileName, startMs) {
  if (inventory.anyBranchPaths[metaPath]) {
    return inventory.anyBranchPaths[metaPath];
  }
  var baseLower = String(metaFileName || '').toLowerCase();
  if (inventory.metaBasenames[baseLower]) {
    return inventory.metaBasenames[baseLower];
  }
  if (pathExistsOnTargetBranch_(token, inventory, metaPath, startMs)) {
    return CONFIG.TARGET_BRANCH + ':' + metaPath;
  }
  return null;
}

function pathExistsOnTargetBranch_(token, inventory, repoPath, startMs) {
  if (inventory.targetPaths[repoPath]) {
    return true;
  }
  if (!inventory.targetTruncated) {
    return false;
  }
  var res = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(CONFIG.TARGET_BRANCH),
    null,
    [200, 404],
    startMs
  );
  if (res.code === 200) {
    inventory.targetPaths[repoPath] = true;
    return true;
  }
  return false;
}

function markUploadedGlb_(inventory, destPath, fileName) {
  var loc = CONFIG.TARGET_BRANCH + ':' + destPath;
  inventory.targetPaths[destPath] = true;
  inventory.anyBranchPaths[destPath] = loc;
  inventory.glbBasenames[String(fileName || '').toLowerCase()] = loc;
}

function markUploadedMeta_(inventory, metaPath, metaFileName) {
  var loc = CONFIG.TARGET_BRANCH + ':' + metaPath;
  inventory.targetPaths[metaPath] = true;
  inventory.anyBranchPaths[metaPath] = loc;
  inventory.metaBasenames[String(metaFileName || '').toLowerCase()] = loc;
}

function putFileToGitHub_(token, repoPath, base64Content, commitMessage, startMs) {
  assertNotMainBranch_(CONFIG.TARGET_BRANCH);

  var check = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(CONFIG.TARGET_BRANCH),
    null,
    [200, 404],
    startMs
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
    [200, 201, 409, 422],
    startMs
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
// TIMER, RESUME & TRIGGER SELF-HEALING HELPERS
// ============================================================================

function isTimeAlmostUp_(startMs) {
  return (Date.now() - startMs) >= CONFIG.MAX_RUN_MS;
}

function loadResumeState_(props) {
  var countStr = props.getProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  if (!countStr) {
    var legacy = props.getProperty(CONFIG.PROP_RESUME_STATE);
    if (!legacy) return null;
    try {
      return JSON.parse(legacy);
    } catch (e) {
      clearResumeState_(props);
      return null;
    }
  }
  var count = parseInt(countStr, 10);
  if (!count || count < 1) return null;
  var parts = [];
  for (var i = 0; i < count; i++) {
    var chunk = props.getProperty(CONFIG.PROP_RESUME_STATE + '_' + i);
    if (chunk === null || chunk === undefined) {
      clearResumeState_(props);
      return null;
    }
    parts.push(chunk);
  }
  try {
    return JSON.parse(parts.join(''));
  } catch (e) {
    clearResumeState_(props);
    return null;
  }
}

function saveResumeState_(props, stateObj) {
  clearResumeState_(props);
  var raw = JSON.stringify(stateObj);
  var chunkSize = 8000; // Google Apps Script per-property limit is 9 KB
  var count = Math.ceil(raw.length / chunkSize);
  for (var i = 0; i < count; i++) {
    props.setProperty(CONFIG.PROP_RESUME_STATE + '_' + i, raw.slice(i * chunkSize, (i + 1) * chunkSize));
  }
  props.setProperty(CONFIG.PROP_RESUME_STATE + '_COUNT', String(count));
}

function clearResumeState_(props) {
  var countStr = props.getProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  var count = parseInt(countStr || '0', 10);
  for (var i = 0; i < count; i++) {
    props.deleteProperty(CONFIG.PROP_RESUME_STATE + '_' + i);
  }
  props.deleteProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  props.deleteProperty(CONFIG.PROP_RESUME_STATE);
}

function scheduleResumeTrigger_(props, delayMs) {
  cleanupOneShotResumeTriggers_(props);
  var waitMs = delayMs || CONFIG.RESUME_DELAY_MS;
  var trigger = ScriptApp.newTrigger('syncApprovedModels')
    .timeBased()
    .after(waitMs)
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

/**
 * If hourly sync was enabled via installHourlyTrigger(), guarantees a recurring
 * hourly trigger for syncApprovedModels still exists (separate from any one-shot
 * resume trigger).
 */
function ensureHourlyTriggerAlive_(props) {
  if (props.getProperty(CONFIG.PROP_HOURLY_ENABLED) !== 'true') {
    return;
  }
  var resumeId = props.getProperty(CONFIG.PROP_RESUME_TRIGGER_ID);
  var triggers = ScriptApp.getProjectTriggers();
  for (var i = 0; i < triggers.length; i++) {
    var t = triggers[i];
    if (t.getUniqueId() !== resumeId &&
        typeof t.getHandlerFunction === 'function' &&
        t.getHandlerFunction() === 'syncApprovedModels') {
      return; // Hourly trigger is already alive.
    }
  }
  ScriptApp.newTrigger('syncApprovedModels')
    .timeBased()
    .everyHours(1)
    .create();
  Logger.log('Restored missing hourly trigger for syncApprovedModels().');
}
