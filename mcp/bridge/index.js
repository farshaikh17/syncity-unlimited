'use strict';
// Syncity Unlimited, V3-221: the helper an AI program starts to play the game. It speaks MCP over standard input and output and
// passes each tool call to the running game on this computer. It uses only what Node.js brings along, reads one file (the address
// of the game) and connects to nothing but 127.0.0.1.
//
// MCP exists in two styles. Until 2025-11-25 a client greets first with "initialize"; from 2026-07-28 every request stands alone
// and "server/discover" describes the server. Both work here.

const fs = require('fs');
const http = require('http');
const path = require('path');

const NEW_VERSION = '2026-07-28';
const OLD_VERSIONS = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
const INFO = { name: 'syncity-unlimited', title: 'Syncity Unlimited', version: '1.0.0' };
const META = 'io.modelcontextprotocol/';
const GAME_ANSWERS_WITHIN = 90000;
const CLOSED = 'The game is not reachable. Ask the player to open Syncity Unlimited, press "AI player" in the menu, switch it on, and go into a city. If the player pressed "Stop the AI", stop playing and say so.';

const connectionFile = process.argv[2] || path.join(__dirname, 'connection.json');
const { instructions, tools } = JSON.parse(fs.readFileSync(path.join(__dirname, 'ai_tools.json'), 'utf8'));

function askGame(tool, args) {
  return new Promise((resolve, reject) => {
    const { port, secret } = JSON.parse(fs.readFileSync(connectionFile, 'utf8'));
    const body = Buffer.from(JSON.stringify({ tool, arguments: args }));
    const request = http.request({
      host: '127.0.0.1', port, path: '/call', method: 'POST', agent: false, timeout: GAME_ANSWERS_WITHIN,
      headers: { 'Content-Type': 'application/json', 'Content-Length': body.length, Authorization: `Bearer ${secret}` },
    }, (response) => {
      const parts = [];
      response.on('data', (part) => parts.push(part));
      response.on('error', reject);
      response.on('end', () => {
        try { resolve(JSON.parse(Buffer.concat(parts).toString('utf8'))); } catch (error) { reject(error); }
      });
    });
    request.on('timeout', () => request.destroy(new Error('timeout')));
    request.on('error', reject);
    request.end(body);
  });
}

async function callTool(params) {
  const tool = tools.find((t) => t.name === params.name);
  if (!tool) throw { code: -32602, message: `Unknown tool: ${params.name}` };
  let answer;
  try {
    answer = await askGame(tool.name, params.arguments || {});
  } catch (error) {
    answer = { ok: false, text: error.message === 'timeout' ? 'The game took too long to answer. Read city_report to see what happened.' : CLOSED };
  }
  const content = [{ type: 'text', text: String(answer.text || '') }];
  if (answer.image) content.push({ type: 'image', data: answer.image, mimeType: 'image/jpeg' });
  return { content, isError: !answer.ok };
}

async function answer(method, params) {
  const meta = params._meta || {};
  const asked = meta[`${META}protocolVersion`];
  const isNew = asked !== undefined || method === 'server/discover';
  if (asked !== undefined && asked !== NEW_VERSION) {
    throw { code: -32022, message: 'Unsupported protocol version', data: { supported: [NEW_VERSION], requested: asked } };
  }
  const finish = (result, cached) => (isNew
    ? { resultType: 'complete', ...result, ...(cached ? { ttlMs: 3600000, cacheScope: 'public' } : {}), _meta: { [`${META}serverInfo`]: INFO } }
    : result);
  switch (method) {
    case 'server/discover':
      return finish({ supportedVersions: [NEW_VERSION], capabilities: { tools: {} }, instructions }, true);
    case 'initialize':
      return {
        protocolVersion: OLD_VERSIONS.includes(params.protocolVersion) ? params.protocolVersion : OLD_VERSIONS[0],
        capabilities: { tools: {} }, serverInfo: INFO, instructions,
      };
    case 'tools/list':
      return finish({ tools }, true);
    case 'tools/call':
      return finish(await callTool(params), false);
    case 'ping':
      if (!isNew) return {};
  }
  throw { code: -32601, message: `Method not found: ${method}` };
}

function send(message) {
  process.stdout.write(`${JSON.stringify({ jsonrpc: '2.0', ...message })}\n`);
}

const cancelled = new Set();
let working = 0;
let ended = false;

async function handle(line) {
  let message;
  try { message = JSON.parse(line); } catch { send({ id: null, error: { code: -32700, message: 'Parse error' } }); return; }
  if (!message || typeof message !== 'object' || Array.isArray(message) || typeof message.method !== 'string') {
    // Answers to questions are not expected, because this server never asks any.
    if (message && !Array.isArray(message) && ('result' in message || 'error' in message)) return;
    send({ id: null, error: { code: -32600, message: 'Invalid request' } });
    return;
  }
  const { id, method } = message;
  const params = message.params && typeof message.params === 'object' ? message.params : {};
  if (id === undefined || id === null) {
    if (method === 'notifications/cancelled') cancelled.add(params.requestId);
    return;
  }
  working += 1;
  try {
    const result = await answer(method, params);
    if (!cancelled.has(id)) send({ id, result });
  } catch (error) {
    const known = typeof error.code === 'number';
    send({ id, error: known ? error : { code: -32603, message: 'Internal error' } });
  }
  cancelled.delete(id);
  working -= 1;
  if (ended && working === 0) process.exit(0);
}

let rest = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (text) => {
  const lines = (rest + text).split('\n');
  rest = lines.pop();
  for (const line of lines) if (line.trim()) handle(line);
});
process.stdin.on('end', () => {
  ended = true;
  if (working === 0) process.exit(0);
});
process.stdout.on('error', () => process.exit(0));
