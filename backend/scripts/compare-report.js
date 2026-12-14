#!/usr/bin/env node
// Usage: npm run compare-report -- records.jsonl
// Get records with: curl -H "Authorization: Bearer $ADMIN_TOKEN" https://<worker>/v1/compare/export > records.jsonl
import { readFileSync } from 'node:fs';
import { summarize } from '../src/compare.js';

const file = process.argv[2];
if (!file) {
  console.error('usage: npm run compare-report -- <records.jsonl>');
  process.exit(2);
}

const records = readFileSync(file, 'utf8')
  .split('\n')
  .filter((line) => line.trim())
  .map((line) => JSON.parse(line));

const rows = summarize(records);
const cols = [['source', 26, 'padEnd'], ['n', 6], ['speed MAE', 11], ['bias', 8], ['dir MAE', 9], ['dir n', 7]];
const fmt = (values) => values.map((v, i) => String(v)[cols[i][2] || 'padStart'](cols[i][1])).join('');

console.log(`records: ${records.length}\n`);
console.log(fmt(cols.map((c) => c[0])));
for (const r of rows) console.log(fmt([r.source, r.n, r.speedMae, r.speedBias, r.dirMae ?? '-', r.dirN]));
console.log('\nSpeeds in km/h: lower MAE is better; bias > 0 means the source over-forecasts.');
console.log('Direction error in degrees, counted only when the observed wind is at least 7 km/h.');
