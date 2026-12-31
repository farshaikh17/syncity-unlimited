/**
 * Node.js test harness for the resumable Drive scan logic.
 * Fakes Google Drive API to verify that the scan saves progress and resumes correctly.
 * 
 * This tests the CORE ALGORITHM only - not the actual Apps Script services.
 * What is NOT tested:
 * - Actual Google Drive API calls (DriveApp, FolderIterator, FileIterator)
 * - GitHub API calls
 * - Script Properties persistence
 * - Time-based triggers
 * - OAuth / authentication
 * - ZIP file handling (Utilities.unzip)
 * - Google Docs export
 * - LockService
 * 
 * What IS tested:
 * - Folder queue breadth-first traversal order
 * - Resume state serialization/deserialization
 * - Partial results preservation across "time limit" boundaries
 * - Deterministic sorting of final items
 * - Correct handling of rejected folders/files
 * - Zone candidate registration
 */

const fs = require('fs');
const path = require('path');

// ============================================================================
// MOCK DRIVE STRUCTURE
// ============================================================================

/**
 * Creates a fake Drive tree for testing.
 * Each node is either a folder or file.
 */
function createMockDrive() {
  return {
    type: 'folder',
    children: {
      'Syncity queue': {
        type: 'folder',
        children: {
          'Results': {
            type: 'folder',
            children: {
              'homes': {
                type: 'folder',
                children: {
                  'mid_rise_apartments_v2_near.glb': { type: 'file', size: 1000 },
                  'mid_rise_apartments_v2_far.glb': { type: 'file', size: 1000 },
                  'villa_with_garden_v2_near.glb': { type: 'file', size: 1500 },
                  'villa_with_garden_v2_far.glb': { type: 'file', size: 1500 },
                }
              },
              'shops': {
                type: 'folder',
                children: {
                  'shop_front_v3_near.glb': { type: 'file', size: 800 },
                  'shop_front_v3_far.glb': { type: 'file', size: 800 },
                  'bakery_and_cafe_v3_near.glb': { type: 'file', size: 1200 },
                  'bakery_and_cafe_v3_far.glb': { type: 'file', size: 1200 },
                }
              },
              'industry': {
                type: 'folder',
                children: {
                  'warehouse_v3_near.glb': { type: 'file', size: 2000 },
                  'warehouse_v3_far.glb': { type: 'file', size: 2000 },
                }
              },
              'rejected_folder': {
                type: 'folder',
                children: {
                  'bad_model_near.glb': { type: 'file', size: 500 },
                }
              },
              'deep': {
                type: 'folder',
                children: {
                  'nested': {
                    type: 'folder',
                    children: {
                      'deep_model_near.glb': { type: 'file', size: 300 },
                      'deep_model_far.glb': { type: 'file', size: 300 },
                    }
                  }
                }
              }
            }
          },
          'Results 2': {
            type: 'folder',
            children: {
              'parks': {
                type: 'folder',
                children: {
                  'b7_sports_grounds_near.glb': { type: 'file', size: 600 },
                  'b7_sports_grounds_far.glb': { type: 'file', size: 600 },
                }
              },
              'vehicles': {
                type: 'folder',
                children: {
                  'x7_truck_near.glb': { type: 'file', size: 700 },
                  'x7_truck_far.glb': { type: 'file', size: 700 },
                }
              }
            }
          }
        }
      }
    }
  };
}

// ============================================================================
// MOCK RULES (simulating parsed approval rules)
// ============================================================================

function createMockRules() {
  return {
    approveRules: [
      {
        id: 'mid_rise_apartments_v2',
        folderMatch: null,
        fileMatch: /^mid_rise_apartments_v2_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'homes',
        catalogue: { type: 'homes', density: 2, wealth: [1, 2] }
      },
      {
        id: 'villa_with_garden_v2',
        folderMatch: null,
        fileMatch: /^villa_with_garden_v2_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'homes',
        catalogue: { type: 'homes', density: 1, wealth: 3 }
      },
      {
        id: 'shop_front_v3',
        folderMatch: null,
        fileMatch: /^shop_front_v3_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'shops',
        catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
      },
      {
        id: 'bakery_and_cafe_v3',
        folderMatch: null,
        fileMatch: /^bakery_and_cafe_v3_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'shops',
        catalogue: { type: 'shops', density: 1, wealth: [1, 2] }
      },
      {
        id: 'warehouse_v3',
        folderMatch: null,
        fileMatch: /^warehouse_v3_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'industry',
        catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
      },
      {
        id: 'b7_sports_grounds',
        folderMatch: null,
        fileMatch: /^b7_sports_grounds[a-z0-9_]*_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'parks',
        catalogue: null
      },
      {
        id: 'x7_commercial_vehicles_v2',
        folderMatch: null,
        fileMatch: /^x7_[a-z0-9_]+_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'vehicles',
        catalogue: null
      },
      {
        id: 'deep_model',
        folderMatch: null,
        fileMatch: /^deep_model_(near|mid|far)\.glb$/i,
        excludeFileMatch: null,
        category: 'industry',
        catalogue: { type: 'industry', density: 1, wealth: [1, 2] }
      }
    ],
    rejectRules: [
      {
        pattern: 'rejected_folder',
        test: (folderName, fileName) => folderName === 'rejected_folder'
      },
      {
        pattern: 'bad_model',
        test: (folderName, fileName) => fileName.startsWith('bad_model')
      }
    ]
  };
}

// ============================================================================
// SIMULATED APPS SCRIPT SERVICES
// ============================================================================

class MockPropertiesService {
  constructor() {
    this.store = {};
  }
  getProperty(key) {
    return this.store[key] || null;
  }
  setProperty(key, value) {
    this.store[key] = String(value);
  }
  deleteProperty(key) {
    delete this.store[key];
  }
  getProperties() {
    return { ...this.store };
  }
}

const mockProps = new MockPropertiesService();

const CONFIG = {
  GITHUB_OWNER: 'farshaikh17',
  GITHUB_REPO: 'syncity-unlimited',
  BASE_BRANCH: 'claude/playtest',
  TARGET_BRANCH: 'drive/models',
  DEST_ROOT: 'assets/models/owner',
  DRIVE_QUEUE_FOLDER_NAME: 'Syncity queue',
  DRIVE_RESULTS_FOLDERS: ['Results', 'Results 2'],
  MAX_RUN_MS: 270000,
  RESUME_DELAY_MS: 60000,
  MAX_FILE_BYTES: 35 * 1024 * 1024,
  PROP_TOKEN: 'GITHUB_TOKEN',
  PROP_QUEUE_FOLDER_ID: 'DRIVE_QUEUE_FOLDER_ID',
  PROP_RESUME_STATE: 'SYNC_RESUME_STATE_V2',
  PROP_RESUME_TRIGGER_ID: 'SYNC_RESUME_TRIGGER_ID'
};

// ============================================================================
// CORE ALGORITHM UNDER TEST (ported from Apps Script to JS)
// ============================================================================

function isRejectedByRules_(rules, folderName, fileName) {
  for (let i = 0; i < rules.rejectRules.length; i++) {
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
  for (let i = 0; i < rules.approveRules.length; i++) {
    const rule = rules.approveRules[i];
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

function addWorkItem_(items, seenDestPaths, item) {
  if (seenDestPaths[item.destPath]) return;
  seenDestPaths[item.destPath] = true;
  items.push(item);
}

function extractModelStem_(fileName) {
  const m = String(fileName || '').match(/^(.+)_(near|mid|far)\.glb$/i);
  return m ? m[1] : null;
}

function registerZoneCandidate_(map, item) {
  const modelId = extractModelStem_(item.fileName);
  if (!modelId) return;
  const folderPath = CONFIG.DEST_ROOT + '/' + item.category;
  const key = folderPath + '/' + modelId;
  if (!map[key]) {
    map[key] = {
      modelId: modelId,
      folderPath: folderPath,
      catalogue: item.catalogue
    };
  }
}

// Mock Drive traversal using our fake tree
class MockDriveTraverser {
  constructor(driveTree) {
    this.driveTree = driveTree;
  }

  getFolderById(folderId) {
    // In our mock, folderId is the path
    return this.resolvePath(folderId);
  }

  getFoldersByName(name) {
    // Find folder by name in the queue folder's immediate children
    const queueFolder = this.driveTree.children['Syncity queue'];
    if (!queueFolder || !queueFolder.children) return { hasNext: () => false, next: () => null };
    
    const results = [];
    for (const [childName, childNode] of Object.entries(queueFolder.children)) {
      if (childNode.type === 'folder' && childName === name) {
        results.push({
          id: 'Syncity queue/' + childName,
          name: childName,
          node: childNode
        });
      }
    }
    
    let idx = 0;
    return {
      hasNext: () => idx < results.length,
      next: () => {
        const r = results[idx++];
        return {
          getId: () => r.id,
          getName: () => r.name,
          getFolders: () => this.getSubFolders(r.node, r.id),
          getFiles: () => this.getFiles(r.node, r.id)
        };
      }
    };
  }

  getSubFolders(folderNode, folderPath) {
    const results = [];
    if (folderNode.children) {
      for (const [childName, childNode] of Object.entries(folderNode.children)) {
        if (childNode.type === 'folder') {
          results.push({
            getId: () => folderPath + '/' + childName,
            getName: () => childName,
            node: childNode
          });
        }
      }
    }
    let idx = 0;
    return {
      hasNext: () => idx < results.length,
      next: () => results[idx++]
    };
  }

  getFiles(folderNode, folderPath) {
    const results = [];
    if (folderNode.children) {
      for (const [childName, childNode] of Object.entries(folderNode.children)) {
        if (childNode.type === 'file') {
          results.push({
            getId: () => folderPath + '/' + childName,
            getName: () => childName,
            getBlob: () => ({ getBytes: () => new Uint8Array(childNode.size) })
          });
        }
      }
    }
    let idx = 0;
    return {
      hasNext: () => idx < results.length,
      next: () => results[idx++]
    };
  }

  resolvePath(pathStr) {
    const parts = pathStr.split('/');
    let node = this.driveTree;
    for (const part of parts) {
      if (!node || !node.children) return null;
      node = node.children[part];
    }
    if (!node || node.type !== 'folder') return null;
    // Return a folder-like object with getFolders and getFiles
    return {
      getFolders: () => this.getSubFolders(node, pathStr),
      getFiles: () => this.getFiles(node, pathStr)
    };
  }
}

// ============================================================================
// RESUMABLE DISCOVERY FUNCTION (ported from Apps Script)
// ============================================================================

let mockStartMs = 0;
let mockTimeLimit = 100; // Simulate 100ms limit for testing
let mockTimeElapsed = 0;
let mockTimeIncrement = 1; // Time increment per folder/file processed

function isTimeAlmostUp_(startMs) {
  return (Date.now() - startMs) >= mockTimeLimit;
}

// Override Date.now for controlled time simulation
const originalDateNow = Date.now;
function mockDateNow() {
  return mockStartMs + mockTimeElapsed;
}

// Call this to simulate time passing during operations
function tickTime(increment) {
  mockTimeElapsed += (increment || mockTimeIncrement);
}

function discoverApprovedWorkItemsResumable_(rules, startMs, resumeScanState, driveTraverser) {
  const queueFolder = driveTraverser;
  const items = [];
  const seenDestPaths = {};
  let folderQueue = [];
  let queueIndex = 0;
  let resultsFolderIndex = 0;

  if (resumeScanState) {
    items.push(...(resumeScanState.items || []));
    Object.assign(seenDestPaths, resumeScanState.seenDestPaths || {});
    folderQueue = resumeScanState.folderQueue || [];
    queueIndex = resumeScanState.queueIndex || 0;
    resultsFolderIndex = resumeScanState.resultsFolderIndex || 0;
    console.log(`[RESUME] Resuming Drive scan at folder ${queueIndex} of ${folderQueue.length}.`);
  } else {
    // Fresh start: build initial folder queue with the top-level Results folders.
    for (let i = 0; i < CONFIG.DRIVE_RESULTS_FOLDERS.length; i++) {
      const resultsName = CONFIG.DRIVE_RESULTS_FOLDERS[i];
      const folders = queueFolder.getFoldersByName(resultsName);
      while (folders.hasNext()) {
        const resultsFolder = folders.next();
        folderQueue.push({
          folderId: resultsFolder.getId(),
          folderName: resultsFolder.getName(),
          relFolderName: resultsFolder.getName()
        });
      }
    }
    console.log(`[FRESH] Starting fresh Drive scan. Queue has ${folderQueue.length} top-level Results folder(s).`);
  }

  // Process folder queue breadth-first.
  while (queueIndex < folderQueue.length) {
    tickTime(5); // Time to start processing a folder
    if (isTimeAlmostUp_(startMs)) {
      console.log(`[TIMEOUT] Time limit reached at folder ${queueIndex}/${folderQueue.length}`);
      return {
        items: items,
        folderQueue: folderQueue,
        queueIndex: queueIndex,
        resultsFolderIndex: resultsFolderIndex,
        seenDestPaths: seenDestPaths,
        complete: false
      };
    }

    const folderInfo = folderQueue[queueIndex];
    const folder = queueFolder.getFolderById(folderInfo.folderId);
    const relFolderName = folderInfo.relFolderName;

    // 1. Scan files in this folder.
    const files = folder.getFiles();
    while (files.hasNext()) {
      tickTime(1); // Time per file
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
      const file = files.next();
      const fileName = file.getName();

      if (/\.glb$/i.test(fileName)) {
        const rule = matchApprovedRule_(rules, relFolderName, fileName);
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
      }
    }

    // 2. Add subfolders to queue for later processing.
    const subFolders = folder.getFolders();
    while (subFolders.hasNext()) {
      tickTime(1); // Time per subfolder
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
      const sub = subFolders.next();
      const subFolderName = sub.getName();
      if (isRejectedByRules_(rules, subFolderName, '')) continue;
      folderQueue.push({
        folderId: sub.getId(),
        folderName: subFolderName,
        relFolderName: subFolderName
      });
    }

    queueIndex++;
  }

  // All folders processed - discovery complete.
  items.sort((a, b) => a.destPath < b.destPath ? -1 : (a.destPath > b.destPath ? 1 : 0));

  return {
    items: items,
    folderQueue: folderQueue,
    queueIndex: queueIndex,
    resultsFolderIndex: resultsFolderIndex,
    seenDestPaths: seenDestPaths,
    complete: true
  };
}

// ============================================================================
// RESUME STATE HELPERS
// ============================================================================

function saveResumeState_(props, stateObj) {
  const raw = JSON.stringify(stateObj);
  const chunkSize = 8000;
  const count = Math.ceil(raw.length / chunkSize);
  for (let i = 0; i < count; i++) {
    props.setProperty(CONFIG.PROP_RESUME_STATE + '_' + i, raw.slice(i * chunkSize, (i + 1) * chunkSize));
  }
  props.setProperty(CONFIG.PROP_RESUME_STATE + '_COUNT', String(count));
}

function loadResumeState_(props) {
  const countStr = props.getProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  if (!countStr) {
    const legacy = props.getProperty(CONFIG.PROP_RESUME_STATE);
    if (!legacy) return null;
    try {
      return JSON.parse(legacy);
    } catch (e) {
      return null;
    }
  }
  const count = parseInt(countStr, 10);
  if (!count || count < 1) return null;
  const parts = [];
  for (let i = 0; i < count; i++) {
    const chunk = props.getProperty(CONFIG.PROP_RESUME_STATE + '_' + i);
    if (chunk === null || chunk === undefined) {
      return null;
    }
    parts.push(chunk);
  }
  try {
    return JSON.parse(parts.join(''));
  } catch (e) {
    return null;
  }
}

function clearResumeState_(props) {
  const countStr = props.getProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  const count = parseInt(countStr || '0', 10);
  for (let i = 0; i < count; i++) {
    props.deleteProperty(CONFIG.PROP_RESUME_STATE + '_' + i);
  }
  props.deleteProperty(CONFIG.PROP_RESUME_STATE + '_COUNT');
  props.deleteProperty(CONFIG.PROP_RESUME_STATE);
}

// ============================================================================
// TEST RUNNER
// ============================================================================

function runTest() {
  console.log('='.repeat(60));
  console.log('TEST: Resumable Drive Scan Logic');
  console.log('='.repeat(60));

  const driveTree = createMockDrive();
  const rules = createMockRules();
  const driveTraverser = new MockDriveTraverser(driveTree);

  // Test 1: Fresh scan completes without timeout
  console.log('\n--- Test 1: Fresh scan (no timeout) ---');
  mockTimeLimit = 10000; // Large limit
  mockStartMs = originalDateNow();
  mockTimeElapsed = 0;
  Date.now = mockDateNow;

  clearResumeState_(mockProps);
  const result1 = discoverApprovedWorkItemsResumable_(rules, mockStartMs, null, driveTraverser);
  
  console.log(`Complete: ${result1.complete}`);
  console.log(`Items found: ${result1.items.length}`);
  console.log(`Folders processed: ${result1.queueIndex}/${result1.folderQueue.length}`);
  
  // Verify expected items
  const expectedItems = [
    'mid_rise_apartments_v2_near.glb',
    'mid_rise_apartments_v2_far.glb',
    'villa_with_garden_v2_near.glb',
    'villa_with_garden_v2_far.glb',
    'shop_front_v3_near.glb',
    'shop_front_v3_far.glb',
    'bakery_and_cafe_v3_near.glb',
    'bakery_and_cafe_v3_far.glb',
    'warehouse_v3_near.glb',
    'warehouse_v3_far.glb',
    'b7_sports_grounds_near.glb',
    'b7_sports_grounds_far.glb',
    'x7_truck_near.glb',
    'x7_truck_far.glb',
    'deep_model_near.glb',
    'deep_model_far.glb'
  ];
  
  const foundNames = result1.items.map(i => i.fileName).sort();
  const expectedNames = expectedItems.sort();
  
  console.log('Expected:', expectedNames.length, 'items');
  console.log('Found:', foundNames.length, 'items');
  
  let test1Pass = true;
  for (const exp of expectedNames) {
    if (!foundNames.includes(exp)) {
      console.log(`MISSING: ${exp}`);
      test1Pass = false;
    }
  }
  for (const found of foundNames) {
    if (!expectedNames.includes(found)) {
      console.log(`UNEXPECTED: ${found}`);
      test1Pass = false;
    }
  }
  console.log(`Test 1: ${test1Pass ? 'PASS' : 'FAIL'}`);

  // Test 2: Scan with timeout, then resume
  console.log('\n--- Test 2: Scan with timeout + resume ---');
  mockTimeLimit = 30; // Small limit to force multiple timeouts (each folder ~5, each file ~1)
  mockStartMs = originalDateNow();
  mockTimeElapsed = 0;
  Date.now = mockDateNow;

  clearResumeState_(mockProps);
  
  let allItems = [];
  let runCount = 0;
  let resumeState = null;
  let complete = false;
  
  while (!complete && runCount < 20) {
    runCount++;
    // mockTimeElapsed is managed by tickTime() calls during the scan
    // Each run starts fresh with mockTimeElapsed reset to 0
    // But the resume state carries forward the items and queue position
    
    const result = discoverApprovedWorkItemsResumable_(rules, mockStartMs, resumeState, driveTraverser);
    
    console.log(`Run ${runCount}: complete=${result.complete}, items=${result.items.length}, queuePos=${result.queueIndex}/${result.folderQueue.length}, timeElapsed=${mockTimeElapsed}`);
    
    // Accumulate items (in real code, items are preserved in resume state)
    allItems = result.items;
    
    if (result.complete) {
      complete = true;
      break;
    }
    
    // Save resume state
    resumeState = {
      phase: 'discovery',
      items: result.items,
      folderQueue: result.folderQueue,
      queueIndex: result.queueIndex,
      resultsFolderIndex: result.resultsFolderIndex,
      seenDestPaths: result.seenDestPaths,
      savedAt: new Date().toISOString()
    };
    
    saveResumeState_(mockProps, resumeState);
    resumeState = loadResumeState_(mockProps);
    
    if (!resumeState) {
      console.log('ERROR: Failed to load resume state!');
      break;
    }
    
    // Reset time for next run (simulating a fresh 4.5-min window)
    mockTimeElapsed = 0;
  }
  
  console.log(`Total runs: ${runCount}`);
  console.log(`Final items: ${allItems.length}`);
  console.log(`Complete: ${complete}`);
  
  const finalNames = allItems.map(i => i.fileName).sort();
  let test2Pass = complete && runCount > 1 && finalNames.length === expectedNames.length;
  
  for (const exp of expectedNames) {
    if (!finalNames.includes(exp)) {
      console.log(`MISSING after resume: ${exp}`);
      test2Pass = false;
    }
  }
  console.log(`Test 2: ${test2Pass ? 'PASS' : 'FAIL'}`);

  // Test 3: Rejected folder is skipped
  console.log('\n--- Test 3: Rejected folder skipped ---');
  const rejectedItems = allItems.filter(i => i.sourceFolder === 'rejected_folder');
  const test3Pass = rejectedItems.length === 0;
  console.log(`Items from rejected_folder: ${rejectedItems.length}`);
  console.log(`Test 3: ${test3Pass ? 'PASS' : 'FAIL'}`);

  // Test 4: Zone candidates registered correctly
  console.log('\n--- Test 4: Zone candidates ---');
  const zoneCandidates = {};
  for (const item of allItems) {
    if (item.catalogue) {
      registerZoneCandidate_(zoneCandidates, item);
    }
  }
  console.log(`Zone candidates: ${Object.keys(zoneCandidates).length}`);
  for (const [key, cand] of Object.entries(zoneCandidates)) {
    console.log(`  ${cand.modelId} (${cand.category})`);
  }
  const expectedZones = ['mid_rise_apartments_v2', 'villa_with_garden_v2', 'shop_front_v3', 'bakery_and_cafe_v3', 'warehouse_v3', 'deep_model'];
  let test4Pass = true;
  for (const ez of expectedZones) {
    const found = Object.values(zoneCandidates).some(c => c.modelId === ez);
    if (!found) {
      console.log(`MISSING zone candidate: ${ez}`);
      test4Pass = false;
    }
  }
  console.log(`Test 4: ${test4Pass ? 'PASS' : 'FAIL'}`);

  // Test 5: Deterministic sort order
  console.log('\n--- Test 5: Deterministic sort order ---');
  const paths = allItems.map(i => i.destPath);
  const sortedPaths = [...paths].sort();
  const test5Pass = JSON.stringify(paths) === JSON.stringify(sortedPaths);
  console.log(`Paths in sorted order: ${test5Pass}`);
  if (!test5Pass) {
    console.log('Actual:', paths);
    console.log('Expected:', sortedPaths);
  }
  console.log(`Test 5: ${test5Pass ? 'PASS' : 'FAIL'}`);

  // Test 6: Resume state serialization round-trip
  console.log('\n--- Test 6: Resume state serialization ---');
  clearResumeState_(mockProps);
  const testState = {
    phase: 'discovery',
    items: [{ destPath: 'test.glb', fileName: 'test.glb' }],
    folderQueue: [{ folderId: 'id1', folderName: 'f1', relFolderName: 'f1' }],
    queueIndex: 5,
    resultsFolderIndex: 0,
    seenDestPaths: { 'test.glb': true },
    savedAt: new Date().toISOString()
  };
  saveResumeState_(mockProps, testState);
  const loadedState = loadResumeState_(mockProps);
  const test6Pass = loadedState && 
    loadedState.phase === 'discovery' &&
    loadedState.queueIndex === 5 &&
    loadedState.items.length === 1 &&
    loadedState.folderQueue.length === 1;
  console.log(`Serialization round-trip: ${test6Pass ? 'PASS' : 'FAIL'}`);

  // Restore Date.now
  Date.now = originalDateNow;

  // Summary
  console.log('\n' + '='.repeat(60));
  console.log('SUMMARY');
  console.log('='.repeat(60));
  const results = [
    ['Test 1: Fresh scan', test1Pass],
    ['Test 2: Timeout + resume', test2Pass],
    ['Test 3: Rejected folder skipped', test3Pass],
    ['Test 4: Zone candidates', test4Pass],
    ['Test 5: Deterministic sort', test5Pass],
    ['Test 6: State serialization', test6Pass]
  ];
  
  let allPass = true;
  for (const [name, pass] of results) {
    console.log(`${pass ? '✓' : '✗'} ${name}`);
    if (!pass) allPass = false;
  }
  
  console.log('\n' + '='.repeat(60));
  console.log(`OVERALL: ${allPass ? 'ALL TESTS PASSED' : 'SOME TESTS FAILED'}`);
  console.log('='.repeat(60));

  // What was NOT tested
  console.log('\n--- NOT TESTED (requires actual Apps Script environment) ---');
  console.log('• Actual Google Drive API (DriveApp, iterators, quotas)');
  console.log('• GitHub REST API calls');
  console.log('• Script Properties persistence across runs');
  console.log('• Time-based trigger installation/execution');
  console.log('• OAuth token handling (ScriptApp.getOAuthToken)');
  console.log('• ZIP file unzipping (Utilities.unzip)');
  console.log('• Google Docs export via UrlFetchApp');
  console.log('• LockService concurrency control');
  console.log('• Base64 encoding/decoding (Utilities.base64Encode)');
  console.log('• Large file handling (>35MB)');
  console.log('• Cross-branch GitHub deduplication logic');
  console.log('• .model.json file creation and validation');
  console.log('• Pending verdicts sync from Drive Doc');

  return allPass;
}

// Run the test
const passed = runTest();
process.exit(passed ? 0 : 1);