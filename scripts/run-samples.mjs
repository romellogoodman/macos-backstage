#!/usr/bin/env node
// Compile and run every sample (or the ones named), save stdout+stderr to samples/<Name>/output.txt,
// then check the output against samples/<Name>/expect.json.
// Only run this on a Mac you're happy to poke at: samples are read-only.
//
//   node scripts/run-samples.mjs [Name ...]
//
// expect.json: { "rules": [rule, ...], "knownLimited": "optional sentence" }
// Each rule has "why" (what a failure means) and optional "severity": "fail" (default) | "warn", plus one of:
//   { "match": "<regex>" }                              output must match at least once
//   { "match": "<regex>", "count": {"min": n, "max": m} }   number of matches must be in range
//   { "match": "<regex with a group>", "min": a, "max": b } every first-group capture, as a number, must be in range
//   { "absent": "<regex>" }                             output must not match
// Regexes are multiline (^ and $ match at line edges) and Unicode-aware.
import { spawnSync } from 'node:child_process';
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const samplesDir = join(dirname(fileURLToPath(import.meta.url)), '..', 'samples');
const TIMEOUT_MS = 30_000;

const sh = (cmd, args) => spawnSync(cmd, args, { encoding: 'utf8' }).stdout?.trim() ?? '';
console.log(`macOS ${sh('sw_vers', ['-productVersion'])} (${sh('sw_vers', ['-buildVersion'])})\n`);

const all = readdirSync(samplesDir).filter((n) => statSync(join(samplesDir, n)).isDirectory()).sort();
const names = process.argv.length > 2 ? process.argv.slice(2).map((n) => n.replace(/\/$/, '')) : all;
const build = mkdtempSync(join(tmpdir(), 'backstage-'));

function compile(name, dir) {
  const bin = join(build, name);
  const src = ['main.swift', 'main.m', 'main.c'].map((f) => join(dir, f)).find(existsSync);
  if (!src) return { skip: true };
  const args = src.endsWith('.swift')
    ? ['swiftc', ['-O', src, '-o', bin]]
    : ['clang', ['-fobjc-arc', '-Wno-everything', '-framework', 'Foundation', '-framework', 'AppKit', '-framework', 'CoreGraphics', src, '-o', bin]];
  const r = spawnSync(args[0], args[1], { encoding: 'utf8' });
  if (r.status !== 0) return { error: `compile failed: ${(r.stderr || r.error?.message || '').split('\n').filter(Boolean).slice(0, 3).join(' | ')}` };
  return { bin };
}

function run(bin, dir) {
  const r = spawnSync(bin, [], { encoding: 'utf8', timeout: TIMEOUT_MS, killSignal: 'SIGKILL', cwd: dir });
  const output = (r.stdout ?? '') + (r.stderr ?? '');
  writeFileSync(join(dir, 'output.txt'), output);
  if (r.error?.code === 'ETIMEDOUT') return { output, error: `timed out after ${TIMEOUT_MS / 1000}s` };
  if (r.signal) return { output, error: `crashed (${r.signal})` };
  if (r.status !== 0) return { output, error: `exited with status ${r.status}: ${output.trim().split('\n').slice(-2).join(' | ')}` };
  return { output };
}

// Returns [{severity, why}] for every rule that fails.
function evaluate(rules, output) {
  const failures = [];
  for (const rule of rules) {
    const severity = rule.severity === 'warn' ? 'warn' : 'fail';
    const fail = (detail) => failures.push({ severity, why: rule.why + (detail ? ` (${detail})` : '') });
    if (rule.absent !== undefined) {
      if (new RegExp(rule.absent, 'mu').test(output)) fail(`found /${rule.absent}/`);
      continue;
    }
    if (rule.match === undefined) { fail('rule has neither "match" nor "absent"'); continue; }
    const hits = [...output.matchAll(new RegExp(rule.match, 'gmu'))];
    if (rule.min !== undefined || rule.max !== undefined) {
      if (!hits.length) { fail(`no match for /${rule.match}/`); continue; }
      for (const h of hits) {
        const v = Number(h[1]);
        if (Number.isNaN(v) || v < (rule.min ?? -Infinity) || v > (rule.max ?? Infinity)) { fail(`got ${h[1]}, expected ${rule.min ?? '-∞'}..${rule.max ?? '∞'}`); break; }
      }
    } else if (rule.count) {
      const { min = 0, max = Infinity } = rule.count;
      if (hits.length < min || hits.length > max) fail(`${hits.length} match(es) for /${rule.match}/, expected ${min}..${max}`);
    } else if (!hits.length) fail(`no match for /${rule.match}/`);
  }
  return failures;
}

let failed = 0;
for (const name of names) {
  const dir = join(samplesDir, name);
  if (!existsSync(dir)) { console.log(`✗ ${name}: no such sample`); failed++; continue; }
  const c = compile(name, dir);
  if (c.skip) continue;
  if (c.error) { console.log(`✗ ${name}: ${c.error}`); failed++; continue; }
  const r = run(c.bin, dir);
  if (r.error) { console.log(`✗ ${name}: ${r.error}`); failed++; continue; }

  const expectPath = join(dir, 'expect.json');
  if (!existsSync(expectPath)) { console.log(`⚠ ${name}: no expect.json, output not checked`); continue; }
  let expect;
  try { expect = JSON.parse(readFileSync(expectPath, 'utf8')); }
  catch (e) { console.log(`✗ ${name}: expect.json is invalid: ${e.message}`); failed++; continue; }

  const failures = evaluate(expect.rules ?? [], r.output);
  const hard = failures.filter((f) => f.severity === 'fail');
  const soft = failures.filter((f) => f.severity === 'warn');
  if (hard.length) { console.log(`✗ ${name}: ${hard.map((f) => f.why).join(' · ')}`); failed++; }
  else if (soft.length) console.log(`⚠ ${name}: ${soft.map((f) => f.why).join(' · ')}`);
  else if (expect.knownLimited) console.log(`– ${name}: known limited: ${expect.knownLimited}`);
  else console.log(`✓ ${name}`);
}

rmSync(build, { recursive: true, force: true });
process.exit(failed ? 1 : 0);
