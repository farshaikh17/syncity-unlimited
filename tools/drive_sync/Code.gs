/**
 * Syncity Unlimited — Google Drive -> GitHub Approved Model Sync
 *
 * Copies ONLY Safar-approved 3D models from Google Drive
 * ("Syncity queue" -> "Results" and "Results 2") directly to GitHub
 * as exact binary (base64) via the GitHub REST API.
 *
 * Rules enforced in code:
 * - At the start of every run, reads Drive doc "PENDING VERDICTS" (inside
 *   "Syncity queue") and appends any new APPROVE:/REJECT: lines to
 *   docs/APPROVED-MODELS.md on "gemini/verdicts" in one commit (never
 *   removing or editing existing lines; if this step fails, copying still runs).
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
 * - Can run on a timer and automatically pauses + resumes before Google's 6-minute limit.
 * - Drive scan is RESUMABLE: saves its folder-queue cursor and partial items so
 *   a long scan can complete across multiple 4.5-minute runs.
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
  PENDING_VERDICTS_DOC_NAME: 'PENDING VERDICTS',
  VERDICTS_BRANCH: 'gemini/verdicts',


  // Stop after 4.5 minutes (Google Apps Script hard limit is 6 minutes).
  MAX_RUN_MS: 270000,
  // Delay before automatic continuation run when pausing for time limit.
  RESUME_DELAY_MS: 60000,
  // Safety cap for a single binary upload through UrlFetchApp (~35 MB raw -> ~47 MB base64).
  MAX_FILE_BYTES: 35 * 1024 * 1024,


  // Script Property keys
  PROP_TOKEN: 'GITHUB_TOKEN',
  PROP_QUEUE_FOLDER_ID: 'DRIVE_QUEUE_FOLDER_ID', // Optional override
  PROP_RESUME_STATE: 'SYNC_RESUME_STATE_V2',
  PROP_RESUME_TRIGGER_ID: 'SYNC_RESUME_TRIGGER_ID'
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
  clearResumeState_(props);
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
      pendingVerdictsAdded: 0,
      pendingVerdictsSkippedUnparsed: 0,
      pendingVerdictsFailed: false,
      approvalSourcesRead: [],
      dedupBranchesScanned: [],
      activeApproveRules: 0,
      activeRejectRules: 0,
      uploadedGlbs: 0,
      uploadedMeta: 0,
      skippedExisting: 0,
      skippedRejected: 0,
      skippedTooLarge: 0,
      skippedIncompleteZone: 0,
      errors: 0,
      pausedForTimeLimit: false
    };


    // 0. Sync any new verdicts from Drive doc "PENDING VERDICTS" into
    //    docs/APPROVED-MODELS.md on gemini/verdicts in one commit.
    //    If this step fails for any reason, log and continue normal copying.
    try {
      var pendingResult = syncPendingVerdicts_(token, dryRun);
      stats.pendingVerdictsAdded = pendingResult.added;
      stats.pendingVerdictsSkippedUnparsed = pendingResult.skippedUnparsed;
      if (pendingResult.failed) {
        stats.pendingVerdictsFailed = true;
      }
    } catch (e) {
      stats.pendingVerdictsFailed = true;
      Logger.log(
        'WARNING: Pending verdicts sync failed (continuing with normal model copy): ' +
        redactToken_(e && e.message ? e.message : String(e), token)
      );
    }


    // 1. Load live approval & rejection rules from docs/APPROVED-MODELS.md
    //    on main (required) and gemini/verdicts (optional while unmerged).
    var rules = loadLiveApprovalRules_(token);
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
      return stats;
    }


    // 2. Ensure target branch drive/models exists (created from claude/playtest).
    var branchSha = ensureTargetBranch_(token, dryRun);


    // 3. Build cross-branch deduplication inventory (folder-agnostic across
    //    drive/models, claude/playtest, oc/approved-extras, oc/approved-buildings-b).
    var existingState = fetchCrossBranchInventory_(token, branchSha);
    stats.dedupBranchesScanned = existingState.branchesScanned;
    Logger.log(
      'Cross-branch dedup inventory ready from [' + existingState.branchesScanned.join(', ') + ']: ' +
      Object.keys(existingState.glbBasenames).length + ' existing .glb file(s), ' +
      Object.keys(existingState.metaBasenames).length + ' existing .model.json file(s).'
    );


    // 4. Load resume queue or build a fresh list of approved Drive items.
    //    This now supports RESUMABLE DISCOVERY: if the Drive scan times out,
    //    it saves its folder-queue cursor and partial items, then continues
    //    on the next run.
    var props = PropertiesService.getScriptProperties();
    var resumeState = dryRun ? null : loadResumeState_(props);
    var workItems;
    var cursorIndex = 0;
    var discoveryComplete = false;


    if (resumeState && resumeState.phase === 'discovery' && Array.isArray(resumeState.items)) {
      // Resume a previously interrupted Drive scan.
      var discoveryResult = discoverApprovedWorkItemsResumable_(rules, startMs, resumeState);
      workItems = discoveryResult.items;
      discoveryComplete = discoveryResult.complete;
      if (!discoveryComplete) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            phase: 'discovery',
            items: workItems,
            folderQueue: discoveryResult.folderQueue,
            queueIndex: discoveryResult.queueIndex,
            resultsFolderIndex: discoveryResult.resultsFolderIndex,
            seenDestPaths: discoveryResult.seenDestPaths,
            savedAt: new Date().toISOString()
          });
          scheduleResumeTrigger_(props);
        }
        Logger.log(
          'Time limit approached during Drive scan (resumed). ' +
          'Progress: ' + discoveryResult.queueIndex + '/' + discoveryResult.folderQueue.length +
          ' folders. Saved and scheduled retry.'
        );
        return stats;
      }
      Logger.log('Resumed Drive scan completed. Discovered ' + workItems.length + ' approved candidate file(s).');
    } else if (resumeState && Array.isArray(resumeState.items)) {
      // Legacy resume state (upload/metadata phase only) - use as-is.
      workItems = resumeState.items;
      cursorIndex = resumeState.nextIndex || 0;
      discoveryComplete = true;
      Logger.log('Resuming previous run at item ' + cursorIndex + ' of ' + workItems.length + '.');
    } else {
      // Fresh run: start discovery from scratch.
      var discoveryResult = discoverApprovedWorkItemsResumable_(rules, startMs, null);
      workItems = discoveryResult.items;
      discoveryComplete = discoveryResult.complete;
      if (!discoveryComplete) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            phase: 'discovery',
            items: workItems,
            folderQueue: discoveryResult.folderQueue,
            queueIndex: discoveryResult.queueIndex,
            resultsFolderIndex: discoveryResult.resultsFolderIndex,
            seenDestPaths: discoveryResult.seenDestPaths,
            savedAt: new Date().toISOString()
          });
          scheduleResumeTrigger_(props);
        }
        Logger.log(
          'Time limit approached during initial Drive scan. ' +
          'Progress: ' + discoveryResult.queueIndex + '/' + discoveryResult.folderQueue.length +
          ' folders. Saved progress and scheduled resume.'
        );
        return stats;
      }
      Logger.log('Discovered ' + workItems.length + ' approved candidate file(s) in Drive.');
    }


    // Collect all zone building candidates across the full queue.
    var zoneModelCandidates = {};
    for (var z = 0; z < workItems.length; z++) {
      if (workItems[z].catalogue) {
        registerZoneCandidate_(zoneModelCandidates, workItems[z]);
      }
    }


    // UPLOAD PHASE: iterate through workItems from cursorIndex.
    for (var i = cursorIndex; i < workItems.length; i++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            phase: 'upload',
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


      // Re-check live rejection rules even on resumed slices so newly rejected items never upload.
      if (isRejectedByRules_(rules, item.sourceFolder || '', item.fileName)) {
        stats.skippedRejected++;
        Logger.log('SKIP (rejected by live docs/APPROVED-MODELS.md): ' + item.fileName);
        continue;
      }


      // Cross-branch, folder-agnostic dedup check.
      var existingMatch = findExistingGlb_(token, existingState, destPath, item.fileName);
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
        'Add approved model ' + item.fileName + ' from Google Drive'
      );
      if (ok) {
        stats.uploadedGlbs++;
        markUploadedGlb_(existingState, destPath, item.fileName);
        Logger.log('Uploaded: ' + destPath);
      } else {
        stats.errors++;
      }
    }


    // 5. Write <id>.model.json description files for approved zone buildings
    //    (only if not already on ANY dedup branch and both near & far GLBs exist on drive/models).
    var modelKeys = Object.keys(zoneModelCandidates);
    for (var m = 0; m < modelKeys.length; m++) {
      if (isTimeAlmostUp_(startMs)) {
        stats.pausedForTimeLimit = true;
        if (!dryRun) {
          saveResumeState_(props, {
            phase: 'metadata',
            items: workItems,
            nextIndex: workItems.length,
            metaIndex: m,
            savedAt: new Date().toISOString()
          });
          scheduleResumeTrigger_(props);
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


      if (findExistingMeta_(token, existingState, metaPath, metaFileName)) {
        continue;
      }


      var nearPath = cand.folderPath + '/' + cand.modelId + '_near.glb';
      var farPath = cand.folderPath + '/' + cand.modelId + '_far.glb';
      var hasNear = pathExistsOnTargetBranch_(token, existingState, nearPath);
      var hasFar = pathExistsOnTargetBranch_(token, existingState, farPath);


      if (!hasNear || !hasFar) {
        // Do not emit an orphaned .model.json if GLBs were skipped (already on another branch)
        // or if near/far pair is incomplete on drive/models.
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
        'Add catalogue description ' + metaFileName
      );
      if (metaOk) {
        stats.uploadedMeta++;
        markUploadedMeta_(existingState, metaPath, metaFileName);
        Logger.log('Created: ' + metaPath);
      } else {
        stats.errors++;
      }
    }


    // Completed full pass cleanly — clear resume state and any one-shot resume trigger.
    if (!dryRun) {
      clearResumeState_(props);
      cleanupOneShotResumeTriggers_(props);
    }


    Logger.log('Sync complete: ' + JSON.stringify(stats));
    return stats;
  } finally {
    lock.releaseLock();
  }
}


// ============================================================================
// PENDING VERDICTS SYNC (Drive "PENDING VERDICTS" -> gemini/verdicts)
// ============================================================================


/**
 * Reads Drive doc "PENDING VERDICTS" (inside "Syncity queue") and appends any
 * valid APPROVE:/REJECT: lines not yet in docs/APPROVED-MODELS.md on
 * gemini/verdicts, in a single commit. Never removes or modifies existing lines.
 */
function syncPendingVerdicts_(token, dryRun) {
  assertNotMainBranch_(CONFIG.VERDICTS_BRANCH);


  var pendingText = readPendingVerdictsDocText_();
  if (pendingText === null) {
    Logger.log(
      'Pending verdicts sync: "' + CONFIG.PENDING_VERDICTS_DOC_NAME +
      '" not found in "' + CONFIG.DRIVE_QUEUE_FOLDER_NAME + '". Continuing with normal copy.'
    );
    return { added: 0, skippedUnparsed: 0, failed: false };
  }


  var existingFile = fetchRepoTextFileWithSha_(
    token,
    CONFIG.APPROVAL_DOC_PATH,
    CONFIG.VERDICTS_BRANCH,
    true
  );
  if (!existingFile) {
    Logger.log(
      'WARNING: Pending verdicts sync: "' + CONFIG.APPROVAL_DOC_PATH +
      '" not found on branch "' + CONFIG.VERDICTS_BRANCH + '" (404). Continuing with normal copy.'
    );
    return { added: 0, skippedUnparsed: 0, failed: true };
  }


  var plan = computePendingVerdictAdditions_(pendingText, existingFile.text);


  for (var u = 0; u < plan.skippedUnparsed.length; u++) {
    var bad = plan.skippedUnparsed[u];
    Logger.log(
      'Pending verdicts SKIP (line ' + bad.lineNumber + ', ' + bad.reason + '): ' +
      truncateForLog_(bad.text, 160)
    );
  }


  if (plan.linesToAdd.length === 0) {
    Logger.log(
      'Pending verdicts sync: 0 new line(s) to add to ' + CONFIG.APPROVAL_DOC_PATH +
      ' on ' + CONFIG.VERDICTS_BRANCH + ' (' + plan.skippedExisting +
      ' already present, ' + plan.skippedUnparsed.length + ' skipped/ununderstood).'
    );
    return { added: 0, skippedUnparsed: plan.skippedUnparsed.length, failed: false };
  }


  if (dryRun) {
    Logger.log(
      '[DRY RUN] Pending verdicts sync: would commit ' + plan.linesToAdd.length +
      ' new line(s) (' + plan.approveAdded + ' APPROVE, ' + plan.rejectAdded +
      ' REJECT) to ' + CONFIG.APPROVAL_DOC_PATH + ' on ' + CONFIG.VERDICTS_BRANCH +
      ' in one commit (' + plan.skippedExisting + ' already present, ' +
      plan.skippedUnparsed.length + ' skipped/ununderstood).'
    );
    return { added: plan.linesToAdd.length, skippedUnparsed: plan.skippedUnparsed.length, failed: false };
  }


  var updatedText = appendPendingVerdictLines_(existingFile.text, plan.linesToAdd);
  if (existingFile.text.length > 0 && updatedText.indexOf(existingFile.text) !== 0) {
    throw new Error('SAFETY STOP: Refusing to modify existing lines in ' + CONFIG.APPROVAL_DOC_PATH + '.');
  }


  var commitMsg =
    'Sync ' + plan.linesToAdd.length + ' pending verdict(s) from Drive ' +
    CONFIG.PENDING_VERDICTS_DOC_NAME + ' (' + plan.approveAdded +
    ' approve, ' + plan.rejectAdded + ' reject)';


  updateRepoTextFile_(
    token,
    CONFIG.APPROVAL_DOC_PATH,
    CONFIG.VERDICTS_BRANCH,
    existingFile.sha,
    updatedText,
    commitMsg
  );


  Logger.log(
    'Pending verdicts sync: committed ' + plan.linesToAdd.length +
    ' new line(s) (' + plan.approveAdded + ' APPROVE, ' + plan.rejectAdded +
    ' REJECT) to ' + CONFIG.APPROVAL_DOC_PATH + ' on ' + CONFIG.VERDICTS_BRANCH +
    ' in one commit (' + plan.skippedExisting + ' already present, ' +
    plan.skippedUnparsed.length + ' skipped/ununderstood).'
  );


  return { added: plan.linesToAdd.length, skippedUnparsed: plan.skippedUnparsed.length, failed: false };
}


function readPendingVerdictsDocText_() {
  var queueFolder = findQueueFolder_();
  var files = queueFolder.getFilesByName(CONFIG.PENDING_VERDICTS_DOC_NAME);
  if (!files.hasNext()) {
    return null;
  }
  var file = files.next();
  if (file.getMimeType() === MimeType.GOOGLE_DOCS) {
    var exportUrl =
      'https://www.googleapis.com/drive/v3/files/' +
      encodeURIComponent(file.getId()) +
      '/export?mimeType=text%2Fplain';
    var resp = UrlFetchApp.fetch(exportUrl, {
      method: 'get',
      headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() },
      muteHttpExceptions: true
    });
    var code = resp.getResponseCode();
    if (code < 200 || code >= 300) {
      throw new Error('Drive export of "' + CONFIG.PENDING_VERDICTS_DOC_NAME + '" failed (HTTP ' + code + ').');
    }
    return resp.getContentText('UTF-8').replace(/^\uFEFF/, '');
  }
  return file.getBlob().getDataAsString('UTF-8').replace(/^\uFEFF/, '');
}


/**
 * Pure planner: compares Drive PENDING VERDICTS text against existing
 * docs/APPROVED-MODELS.md text and returns only the canonical lines to append.
 *
 * Rules:
 * - Accepts lines with or without a leading dash/bullet, and names with escaped underscores.
 * - Never removes or alters existing lines.
 * - A later REJECT of the same name wins (both within PENDING VERDICTS and over an
 *   existing APPROVE in docs/APPROVED-MODELS.md).
 * - Never invents a verdict or missing folder/catalogue metadata.
 * - Skips and records any line it cannot understand.
 */
function computePendingVerdictAdditions_(pendingText, existingDocText) {
  var existingSets = collectExistingVerdictKeys_(existingDocText);
  var pendingLines = String(pendingText || '').split(/\r?\n/);


  var pendingByKey = {};
  var pendingOrder = [];
  var skippedUnparsed = [];


  for (var i = 0; i < pendingLines.length; i++) {
    var trimmed = pendingLines[i].trim();
    if (!trimmed) continue;


    // Strip optional leading bullet (-, *, bullet dot, en/em dash) + spaces.
    var stripped = trimmed.replace(/^[-*\u2022\u2013\u2014]\s+/, '').trim();
    var verdictMatch = stripped.match(/^(APPROVE|REJECT)\s*:\s*(.*)$/i);


    if (!verdictMatch) {
      if (isIgnorablePendingHeading_(stripped)) {
        continue;
      }
      skippedUnparsed.push({
        lineNumber: i + 1,
        text: trimmed,
        reason: 'not an APPROVE or REJECT line'
      });
      continue;
    }


    var parsed = parsePendingVerdictLine_(verdictMatch[1].toUpperCase(), verdictMatch[2]);
    if (!parsed.ok) {
      skippedUnparsed.push({
        lineNumber: i + 1,
        text: trimmed,
        reason: parsed.reason
      });
      continue;
    }


    var key = parsed.key;
    if (!pendingByKey[key]) {
      pendingByKey[key] = parsed;
      pendingOrder.push(key);
    } else if (parsed.type === 'REJECT') {
      // A later REJECT of the same name always wins.
      pendingByKey[key] = parsed;
    }
    // If an earlier REJECT exists and a later APPROVE appears, keep REJECT
    // (REJECT always wins in Code.gs). If duplicate APPROVE, keep first.
  }


  var linesToAdd = [];
  var approveAdded = 0;
  var rejectAdded = 0;
  var skippedExisting = 0;


  for (var k = 0; k < pendingOrder.length; k++) {
    var entry = pendingByKey[pendingOrder[k]];
    if (entry.type === 'APPROVE') {
      if (existingSets.approved[entry.key] || existingSets.rejected[entry.key]) {
        skippedExisting++;
        continue;
      }
      linesToAdd.push(entry.line);
      approveAdded++;
    } else if (entry.type === 'REJECT') {
      if (existingSets.rejected[entry.key]) {
        skippedExisting++;
        continue;
      }
      // Even if existingSets.approved[entry.key] is true, append REJECT so it wins
      // without removing or changing the existing APPROVE line.
      linesToAdd.push(entry.line);
      rejectAdded++;
    }
  }


  return {
    linesToAdd: linesToAdd,
    approveAdded: approveAdded,
    rejectAdded: rejectAdded,
    skippedExisting: skippedExisting,
    skippedUnparsed: skippedUnparsed
  };
}


function collectExistingVerdictKeys_(existingDocText) {
  var approved = {};
  var rejected = {};
  var lines = String(existingDocText || '').split(/\r?\n/);


  for (var i = 0; i < lines.length; i++) {
    var trimmed = lines[i].trim();
    if (!trimmed) continue;


    var stripped = trimmed.replace(/^[-*\u2022\u2013\u2014]\s+/, '').trim();
    var m = stripped.match(/^(APPROVE|REJECT)\s*:\s*(.+)$/i);
    if (!m) continue;


    var kind = m[1].toUpperCase();
    var pattern = unescapeMarkdownToken_(stripTicks_(m[2].split('|')[0]));
    if (!pattern) continue;


    var key = pattern.toLowerCase();
    if (kind === 'APPROVE') {
      approved[key] = true;
    } else if (kind === 'REJECT') {
      rejected[key] = true;
    }
  }


  return { approved: approved, rejected: rejected };
}


function isIgnorablePendingHeading_(line) {
  if (/^#{1,6}\s+/.test(line)) return true;
  if (/^Batch\s+\d+\b/i.test(line)) return true;
  if (/^(?:Safar'?s|Pending)\s+verdicts\b/i.test(line)) return true;
  return false;
}


function parsePendingVerdictLine_(verdictType, body) {
  var parts = String(body || '').split('|');
  var pattern = unescapeMarkdownToken_(stripTicks_(parts[0]));


  if (!pattern || !/^[a-z0-9][a-z0-9_.*-]*$/i.test(pattern)) {
    return { ok: false, reason: 'missing or invalid model name' };
  }


  if (verdictType === 'REJECT') {
    var extraNotes = [];
    for (var r = 1; r < parts.length; r++) {
      var noteSeg = unescapeMarkdownToken_(parts[r].trim());
      if (noteSeg) extraNotes.push(noteSeg);
    }
    var rejectLine = '- REJECT: ' + pattern + (extraNotes.length ? ' | ' + extraNotes.join(' | ') : '');
    return {
      ok: true,
      type: 'REJECT',
      key: pattern.toLowerCase(),
      pattern: pattern,
      line: rejectLine
    };
  }


  // APPROVE: require explicit valid folder and explicit valid catalogue (none or valid JSON).
  var category = null;
  var hasCatalogue = false;
  var catalogueStr = null;
  var excludePatterns = [];
  var driveFolder = null;


  for (var i = 1; i < parts.length; i++) {
    var seg = parts[i].trim();
    if (!seg) continue;
    var colonIdx = seg.indexOf(':');
    if (colonIdx === -1) {
      return { ok: false, reason: 'unrecognized segment "' + seg + '"' };
    }


    var key = seg.slice(0, colonIdx).trim().toLowerCase();
    var val = stripTicks_(seg.slice(colonIdx + 1));


    if (key === 'folder' || key === 'category') {
      category = unescapeMarkdownToken_(val).toLowerCase();
    } else if (key === 'catalogue' || key === 'catalog') {
      hasCatalogue = true;
      if (!val) {
        return { ok: false, reason: 'empty catalogue value' };
      }
      if (/^none$/i.test(val) || /^null$/i.test(val)) {
        catalogueStr = 'none';
      } else {
        try {
          var parsedCat = JSON.parse(unescapeMarkdownJson_(val));
          validateCatalogueJson_(parsedCat);
          catalogueStr = JSON.stringify(parsedCat);
        } catch (e) {
          return { ok: false, reason: 'invalid catalogue JSON (' + e.message + ')' };
        }
      }
    } else if (key === 'exclude') {
      var exList = val.split(',');
      for (var eIdx = 0; eIdx < exList.length; eIdx++) {
        var ex = unescapeMarkdownToken_(stripTicks_(exList[eIdx]));
        if (ex) excludePatterns.push(ex);
      }
    } else if (key === 'drive_folder') {
      driveFolder = unescapeMarkdownToken_(val);
    } else {
      return { ok: false, reason: 'unknown field "' + key + '"' };
    }
  }


  if (!category || !/^[a-z0-9_-]+$/.test(category)) {
    return { ok: false, reason: 'missing or invalid folder' };
  }
  if (!hasCatalogue || !catalogueStr) {
    return { ok: false, reason: 'missing catalogue field' };
  }


  var approveLine = '- APPROVE: ' + pattern + ' | folder: ' + category + ' | catalogue: ' + catalogueStr;
  if (excludePatterns.length > 0) {
    approveLine += ' | exclude: ' + excludePatterns.join(', ');
  }
  if (driveFolder) {
    approveLine += ' | drive_folder: ' + driveFolder;
  }


  return {
    ok: true,
    type: 'APPROVE',
    key: pattern.toLowerCase(),
    pattern: pattern,
    line: approveLine
  };
}


function appendPendingVerdictLines_(existingText, linesToAdd) {
  var base = String(existingText || '');
  var sep = '';
  if (base.length > 0) {
    if (base.slice(-2) === '\n\n') {
      sep = '';
    } else if (base.slice(-1) === '\n') {
      sep = '\n';
    } else {
      sep = '\n\n';
    }
  }
  var dateStr = new Date().toISOString().slice(0, 10);
  var header = '## Pending verdicts synced from Drive (' + dateStr + ')\n\n';
  return base + sep + header + linesToAdd.join('\n') + '\n';
}


function truncateForLog_(str, maxLen) {
  var s = String(str || '');
  if (s.length <= maxLen) return s;
  return s.slice(0, maxLen) + '...';
}


function redactToken_(message, token) {
  var text = String(message || '');
  if (token && text.indexOf(token) !== -1) {
    return text.split(token).join('[REDACTED]');
  }
  return text;
}


// ============================================================================
// LIVE APPROVAL DOCUMENT FETCHER & PARSER (docs/APPROVED-MODELS.md)
// ============================================================================


/**
 * Fetches docs/APPROVED-MODELS.md from every configured branch (main + optional
 * gemini/verdicts) and parses both structured APPROVE:/REJECT: lines and legacy
 * prose entries into an active rule set.
 */
function loadLiveApprovalRules_(token) {
  var docs = [];
  var sourcesRead = [];


  for (var i = 0; i < CONFIG.APPROVAL_SOURCES.length; i++) {
    var src = CONFIG.APPROVAL_SOURCES[i];
    var content = fetchRepoTextFile_(token, CONFIG.APPROVAL_DOC_PATH, src.branch, !src.required);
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


/**
 * Pure parser for one or more docs/APPROVED-MODELS.md texts (ordered: main first,
 * then unmerged PR branches such as gemini/verdicts).
 *
 * Structured machine-readable lines (recommended for all new verdicts):
 *   - APPROVE: <pattern> | folder: <category> | catalogue: <json or none>
 *   - APPROVE: <pattern> | folder: <category> | catalogue: <json or none> | exclude: <word1, word2>
 *   - REJECT: <pattern>
 *
 * Precedence: REJECT rules ALWAYS win over APPROVE rules.
 */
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


      // Track markdown headings for legacy prose sections.
      if (/^#{1,6}\s+/.test(trimmed)) {
        inRejectedSection = /(rejected|failed|not approved|do not import)/i.test(trimmed);
        continue;
      }


      // 1. Structured machine-readable APPROVE line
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


      // 2. Structured machine-readable REJECT line
      var rejectMatch = trimmed.match(/^(?:[-*]\s+)?REJECT\s*:\s*(.+)$/i);
      if (rejectMatch) {
        var structuredReject = parseStructuredRejectLine_(rejectMatch[1]);
        if (structuredReject) {
          rejectRules.push(structuredReject);
        }
        continue;
      }


      // 3. Legacy prose lines (28-29 Dec format)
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


  // Activate legacy prose approvals ONLY when actually present in live approved prose.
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
      // If this v3 entry supersedes an older v2 entry, auto-reject the v2 version.
      if (entry.supersedes) {
        for (var s = 0; s < entry.supersedes.length; s++) {
          rejectRules.push(buildStemRejectRule_(entry.supersedes[s]));
        }
      }
    }
  }


  // Activate legacy prose rejections ONLY when present in live rejected prose.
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


function unescapeMarkdownToken_(str) {
  return String(str || '')
    .replace(/\\_/g, '_')
    .replace(/\\\*/g, '*');
}


function unescapeMarkdownJson_(str) {
  return String(str || '')
    .replace(/[\u201C\u201D]/g, '"')
    .replace(/\\_/g, '_')
    .replace(/\\\[/g, '[')
    .replace(/\\\]/g, ']');
}


function parseStructuredApproveLine_(body) {
  var parts = body.split('|');
  var pattern = unescapeMarkdownToken_(stripTicks_(parts[0]));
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
      category = unescapeMarkdownToken_(val).toLowerCase();
    } else if (key === 'catalogue' || key === 'catalog') {
      if (!val || /^none$/i.test(val) || /^null$/i.test(val)) {
        catalogue = null;
      } else {
        try {
          var parsedCat = JSON.parse(unescapeMarkdownJson_(val));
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
        var ex = unescapeMarkdownToken_(stripTicks_(exList[eIdx]));
        if (ex) excludePatterns.push(ex);
      }
    } else if (key === 'drive_folder') {
      folderMatchPattern = unescapeMarkdownToken_(val);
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
  // Allow optional "| reason: ..." trailing notes after the rejected pattern.
  var pattern = unescapeMarkdownToken_(stripTicks_(body.split('|')[0]));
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


/**
 * Exact-stem reject rule (no wildcard): rejecting "mid_rise_apartments_v3" blocks
 * "mid_rise_apartments_v3_near.glb" and folder "mid_rise_apartments_v3", without
 * falsely blocking "mid_rise_apartments_v3_redo_near.glb".
 */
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
  var escaped = escapeRegex_(clean).replace(/\\\*/g, '[a-z0-9_-]*');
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
// DRIVE DISCOVERY & RULE MATCHING (RESUMABLE)
// ============================================================================


/**
 * Resumable discovery of approved Drive items.
 * Uses an explicit folder queue (breadth-first) that can be serialized and
 * resumed across multiple 4.5-minute runs.
 *
 * @param {Object} rules - Parsed approval/rejection rules.
 * @param {number} startMs - Run start timestamp (for time limit checks).
 * @param {Object|null} resumeScanState - Previous scan state to resume, or null for fresh start.
 * @return {Object} { items: Array, folderQueue: Array, queueIndex: number, resultsFolderIndex: number, seenDestPaths: Object, complete: boolean }
 */
function discoverApprovedWorkItemsResumable_(rules, startMs, resumeScanState) {
  var queueFolder = findQueueFolder_();
  var items = [];
  var seenDestPaths = {};
  var folderQueue = [];
  var queueIndex = 0;
  var resultsFolderIndex = 0;


  if (resumeScanState) {
    // Resume from saved state.
    items = resumeScanState.items || [];
    seenDestPaths = resumeScanState.seenDestPaths || {};
    folderQueue = resumeScanState.folderQueue || [];
    queueIndex = resumeScanState.queueIndex || 0;
    resultsFolderIndex = resumeScanState.resultsFolderIndex || 0;
    Logger.log('Resuming Drive scan at folder ' + queueIndex + ' of ' + folderQueue.length + '.');
  } else {
    // Fresh start: build initial folder queue with the top-level Results folders.
    for (var i = 0; i < CONFIG.DRIVE_RESULTS_FOLDERS.length; i++) {
      var resultsName = CONFIG.DRIVE_RESULTS_FOLDERS[i];
      var folders = queueFolder.getFoldersByName(resultsName);
      while (folders.hasNext()) {
        var resultsFolder = folders.next();
        folderQueue.push({
          folderId: resultsFolder.getId(),
          folderName: resultsFolder.getName(),
          relFolderName: resultsFolder.getName()
        });
      }
    }
    Logger.log('Starting fresh Drive scan. Queue has ' + folderQueue.length + ' top-level Results folder(s).');
  }


  // Process folder queue breadth-first.
  while (queueIndex < folderQueue.length) {
    if (isTimeAlmostUp_(startMs)) {
      // Time's up - save progress and return partial results.
      return {
        items: items,
        folderQueue: folderQueue,
        queueIndex: queueIndex,
        resultsFolderIndex: resultsFolderIndex,
        seenDestPaths: seenDestPaths,
        complete: false
      };
    }


    var folderInfo = folderQueue[queueIndex];
    var folder = DriveApp.getFolderById(folderInfo.folderId);
    var relFolderName = folderInfo.relFolderName;


    // 1. Scan files in this folder.
    var files = folder.getFiles();
    while (files.hasNext()) {
      if (isTimeAlmostUp_(startMs)) {
        return {
          items: items,
          folderQueue: folderQueue,
          queueIndex: queueIndex,
          resultsFolderIndex: resultsFolderIndex,
          seenDestPaths: seenDestPaths,
          complete: false
        };
      }
      var file = files.next();
      var fileName = file.getName();


      if (/\.glb$/i.test(fileName)) {
        var rule = matchApprovedRule_(rules, relFolderName, fileName);
        if (rule) {
          addWorkItem_(items, seenDestPaths, {
            sourceType: 'file',
            sourceFolder: relFolderName,
            fileId: file.getId(),
            zipEntryName: null,
            fileName: fileName,
            category: rule.category,
            catalogue: rule.catalogue,
            destPath: CONFIG.DEST_ROOT + '/' + rule.category + '/' + fileName
          });
        }
      } else if (/\.zip$/i.test(fileName)) {
        if (isRejectedByRules_(rules, relFolderName, fileName)) continue;
        if (!zipMayContainApproved_(rules, relFolderName, fileName)) continue;


        try {
          var unzipped = Utilities.unzip(file.getBlob());
          for (var z = 0; z < unzipped.length; z++) {
            var entryBlob = unzipped[z];
            var entryPath = entryBlob.getName();
            var baseName = entryPath.split('/').pop();
            if (!/\.glb$/i.test(baseName)) continue;


            var zipRule = matchApprovedRule_(rules, relFolderName, baseName);
            if (zipRule) {
              addWorkItem_(items, seenDestPaths, {
                sourceType: 'zip',
                sourceFolder: relFolderName,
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


    // 2. Add subfolders to queue for later processing.
    var subFolders = folder.getFolders();
    var found = [];
    while (subFolders.hasNext()) {
      if (isTimeAlmostUp_(startMs)) {
        return {
          items: items,
          folderQueue: folderQueue,
          queueIndex: queueIndex,
          resultsFolderIndex: resultsFolderIndex,
          seenDestPaths: seenDestPaths,
          complete: false
        };
      }
      var sub = subFolders.next();
      var subFolderName = sub.getName();
      if (isRejectedByRules_(rules, subFolderName, '')) continue;
      found.push({
        folderId: sub.getId(),
        folderName: subFolderName,
        relFolderName: subFolderName
      });
    }
    Array.prototype.push.apply(folderQueue, found);


    queueIndex++;
  }


  // All folders processed - discovery complete.
  // Deterministic order so resume cursor stays stable for upload phase.
  items.sort(function (a, b) {
    return a.destPath < b.destPath ? -1 : (a.destPath > b.destPath ? 1 : 0);
  });


  return {
    items: items,
    folderQueue: folderQueue,
    queueIndex: queueIndex,
    resultsFolderIndex: resultsFolderIndex,
    seenDestPaths: seenDestPaths,
    complete: true
  };
}


// Legacy non-resumable function kept for reference/compatibility (not used).
function discoverApprovedWorkItems_(rules, startMs) {
  var result = discoverApprovedWorkItemsResumable_(rules, startMs, null);
  if (!result.complete) return null;
  return result.items;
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
  // Reject rules ALWAYS win over approve rules.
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


/**
 * Validates that a generated .model.json uses ONLY keys accepted by
 * docs/MODEL-CATALOGUE.md so Godot's tools/check_models.gd never rejects it.
 */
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
// GITHUB REST API HELPERS & CROSS-BRANCH DEDUPLICATION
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


function fetchRepoTextFile_(token, repoPath, branchName, optional) {
  var res = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(branchName),
    null,
    optional ? [200, 404] : [200]
  );
  if (res.code === 404) {
    return null;
  }
  var b64 = String((res.json && res.json.content) || '').replace(/\s+/g, '');
  var bytes = Utilities.base64Decode(b64);
  return Utilities.newBlob(bytes).getDataAsString('UTF-8');
}


function fetchRepoTextFileWithSha_(token, repoPath, branchName, optional) {
  var res = githubApi_(
    token,
    'get',
    '/contents/' + encodeRepoPath_(repoPath) + '?ref=' + encodeURIComponent(branchName),
    null,
    optional ? [200, 404] : [200]
  );
  if (res.code === 404) {
    return null;
  }
  var b64 = String((res.json && res.json.content) || '').replace(/\s+/g, '');
  var bytes = Utilities.base64Decode(b64);
  return {
    text: Utilities.newBlob(bytes).getDataAsString('UTF-8'),
    sha: res.json.sha
  };
}


function updateRepoTextFile_(token, repoPath, branchName, currentSha, newText, commitMessage) {
  assertNotMainBranch_(branchName);
  var base64Content = Utilities.base64Encode(Utilities.newBlob(newText, 'text/plain').getBytes());
  githubApi_(
    token,
    'put',
    '/contents/' + encodeRepoPath_(repoPath),
    {
      message: commitMessage,
      content: base64Content,
      sha: currentSha,
      branch: branchName
    },
    [200, 201]
  );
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


/**
 * Fetches recursive Git trees for every existing branch in CONFIG.DEDUP_BRANCHES
 * and builds folder-agnostic lookup maps so a model already on claude/playtest,
 * oc/approved-extras, oc/approved-buildings-b, or drive/models is NEVER added twice.
 */
function fetchCrossBranchInventory_(token, targetBranchSha) {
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
        [200, 404]
      );
      if (refRes.code === 404) {
        Logger.log('Dedup branch "' + branch + '" not found (404), skipping.');
        continue;
      }
      commitSha = refRes.json.object.sha;
    }


    var commitRes = githubApi_(token, 'get', '/git/commits/' + commitSha, null, [200]);
    var treeSha = commitRes.json.tree.sha;
    var treeRes = githubApi_(token, 'get', '/git/trees/' + treeSha + '?recursive=1', null, [200]);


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


function findExistingGlb_(token, inventory, destPath, fileName) {
  if (inventory.anyBranchPaths[destPath]) {
    return inventory.anyBranchPaths[destPath];
  }
  var baseLower = String(fileName || '').toLowerCase();
  if (inventory.glbBasenames[baseLower]) {
    return inventory.glbBasenames[baseLower];
  }
  if (pathExistsOnTargetBranch_(token, inventory, destPath)) {
    return CONFIG.TARGET_BRANCH + ':' + destPath;
  }
  return null;
}


function findExistingMeta_(token, inventory, metaPath, metaFileName) {
  if (inventory.anyBranchPaths[metaPath]) {
    return inventory.anyBranchPaths[metaPath];
  }
  var baseLower = String(metaFileName || '').toLowerCase();
  if (inventory.metaBasenames[baseLower]) {
    return inventory.metaBasenames[baseLower];
  }
  if (pathExistsOnTargetBranch_(token, inventory, metaPath)) {
    return CONFIG.TARGET_BRANCH + ':' + metaPath;
  }
  return null;
}


function pathExistsOnTargetBranch_(token, inventory, repoPath) {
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
    [200, 404]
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
    return expandResumeState_(JSON.parse(parts.join('')));
  } catch (e) {
    clearResumeState_(props);
    return null;
  }
}


function compactResumeState_(state) {
  if (state.phase !== 'discovery') return state;
  return {
    phase: 'discovery',
    items: state.items,
    queue: state.folderQueue.slice(state.queueIndex).map(function (f) { return [f.folderId, f.relFolderName]; }),
    savedAt: state.savedAt
  };
}


function expandResumeState_(state) {
  if (!state || state.phase !== 'discovery' || !state.queue) return state;
  var seen = {};
  state.items.forEach(function (item) { seen[item.destPath] = true; });
  return {
    phase: 'discovery',
    items: state.items,
    folderQueue: state.queue.map(function (q) { return { folderId: q[0], folderName: q[1], relFolderName: q[1] }; }),
    queueIndex: 0,
    seenDestPaths: seen,
    savedAt: state.savedAt
  };
}


function saveResumeState_(props, stateObj) {
  clearResumeState_(props);
  var raw = JSON.stringify(compactResumeState_(stateObj));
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