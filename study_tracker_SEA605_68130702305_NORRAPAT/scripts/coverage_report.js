#!/usr/bin/env node
'use strict';

const fs = require('fs');
const path = require('path');

// ── config ────────────────────────────────────────────────────────────────────
const LCOV_PATH = path.join(__dirname, '..', 'coverage', 'lcov.info');
const THRESHOLD_WARN = 80;
const THRESHOLD_PASS = 90;

// ── ANSI colours (disabled when stdout is not a TTY) ─────────────────────────
const isTTY = process.stdout.isTTY;
const c = {
  reset:  isTTY ? '\x1b[0m'  : '',
  bold:   isTTY ? '\x1b[1m'  : '',
  red:    isTTY ? '\x1b[31m' : '',
  yellow: isTTY ? '\x1b[33m' : '',
  green:  isTTY ? '\x1b[32m' : '',
  cyan:   isTTY ? '\x1b[36m' : '',
  grey:   isTTY ? '\x1b[90m' : '',
};

// ── parse lcov.info ───────────────────────────────────────────────────────────
if (!fs.existsSync(LCOV_PATH)) {
  console.error(`${c.red}Error: coverage/lcov.info not found.${c.reset}`);
  console.error('Run: flutter test --coverage');
  process.exit(1);
}

const raw = fs.readFileSync(LCOV_PATH, 'utf8');
const fileStats = {};
let cur = null;

for (const line of raw.split('\n')) {
  const t = line.trim();
  if (t.startsWith('SF:')) {
    cur = t.slice(3);
    if (!fileStats[cur]) fileStats[cur] = { lf: 0, lh: 0 };
  } else if (t.startsWith('LF:') && cur) {
    fileStats[cur].lf = parseInt(t.slice(3));
  } else if (t.startsWith('LH:') && cur) {
    fileStats[cur].lh = parseInt(t.slice(3));
  } else if (t === 'end_of_record') {
    cur = null;
  }
}

// ── filter to lib/ only, skip files with 0 tracked lines ─────────────────────
const entries = Object.entries(fileStats)
  .filter(([f, v]) => f.includes('lib') && v.lf > 0)
  .map(([f, v]) => {
    const pct = (v.lh / v.lf) * 100;
    const rel = f.replace(/\\/g, '/').replace(/.*lib\//, 'lib/');
    return { rel, lh: v.lh, lf: v.lf, pct };
  })
  .sort((a, b) => a.pct - b.pct);

// ── helpers ───────────────────────────────────────────────────────────────────
function colour(pct) {
  if (pct >= THRESHOLD_PASS) return c.green;
  if (pct >= THRESHOLD_WARN)  return c.yellow;
  return c.red;
}

function bar(pct, width = 20) {
  const filled = Math.round((pct / 100) * width);
  return '█'.repeat(filled) + '░'.repeat(width - filled);
}

// ── column widths ─────────────────────────────────────────────────────────────
const maxName = Math.max(...entries.map(e => e.rel.length), 'File'.length);

// ── print table ───────────────────────────────────────────────────────────────
const divider = '─'.repeat(maxName + 38);

console.log();
console.log(`${c.bold}${c.cyan}Flutter Coverage Report${c.reset}  ${c.grey}(threshold: ${THRESHOLD_PASS}%)${c.reset}`);
console.log(c.grey + divider + c.reset);
console.log(
  `${c.bold}${'File'.padEnd(maxName)}  ${'Lines'.padStart(10)}  ${'%'.padStart(6)}  Bar${c.reset}`
);
console.log(c.grey + divider + c.reset);

for (const { rel, lh, lf, pct } of entries) {
  const col    = colour(pct);
  const pctStr = pct.toFixed(1).padStart(6);
  const lines  = `${lh}/${lf}`.padStart(10);
  const b      = bar(pct);
  console.log(`${col}${rel.padEnd(maxName)}${c.reset}  ${c.grey}${lines}${c.reset}  ${col}${pctStr}%${c.reset}  ${col}${b}${c.reset}`);
}

console.log(c.grey + divider + c.reset);

// ── summary ───────────────────────────────────────────────────────────────────
const totalLF = entries.reduce((s, e) => s + e.lf, 0);
const totalLH = entries.reduce((s, e) => s + e.lh, 0);
const totalPct = totalLF ? (totalLH / totalLF) * 100 : 0;
const below = entries.filter(e => e.pct < THRESHOLD_PASS);

console.log(
  `${c.bold}Total${c.reset}  ${c.grey}${totalLH}/${totalLF} lines${c.reset}` +
  `  ${colour(totalPct)}${c.bold}${totalPct.toFixed(1)}%${c.reset}`
);

if (below.length === 0) {
  console.log(`${c.green}${c.bold}✓ All files meet the ${THRESHOLD_PASS}% threshold.${c.reset}`);
} else {
  console.log(
    `${c.yellow}${c.bold}⚠ ${below.length} file(s) below ${THRESHOLD_PASS}%:${c.reset}`
  );
  for (const e of below) {
    console.log(`  ${c.red}${e.rel}  ${e.pct.toFixed(1)}%${c.reset}`);
  }
}

console.log();
