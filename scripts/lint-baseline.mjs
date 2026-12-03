#!/usr/bin/env node
/**
 * Controlled lint baseline.
 *
 * Every ESLint rule stays at its configured strictness. `lint-baseline.json` records the
 * violations that existed when the baseline was taken, as a count per file, rule and severity.
 *
 *   node scripts/lint-baseline.mjs                      check: fails when any file/rule/severity
 *                                                       has MORE violations than recorded, or a
 *                                                       violation that is not recorded at all
 *   node scripts/lint-baseline.mjs --tighten            lowers or removes recorded counts that
 *                                                       have been fixed; never adds or raises one
 *   node scripts/lint-baseline.mjs --no-expansion <ref> fails when the baseline file has an entry
 *                                                       that is new or higher than at git <ref>
 *
 * There is deliberately no mode that regenerates or enlarges the baseline.
 */
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import path from "node:path";

const ROOT = process.cwd();
const BASELINE_FILE = path.join(ROOT, "lint-baseline.json");
const args = process.argv.slice(2);

export function countViolations(results, root = ROOT) {
  const counts = {};
  for (const file of results) {
    const rel = path.relative(root, file.filePath).split(path.sep).join("/");
    for (const m of file.messages) {
      const severity = m.severity === 2 ? "error" : "warning";
      const key = `${rel}|${m.ruleId ?? "fatal"}|${severity}`;
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }
  return counts;
}

/** Entries of `current` that are absent from, or higher than, `baseline`. */
export function findIncreases(baseline, current) {
  const out = [];
  for (const [key, n] of Object.entries(current)) {
    const allowed = baseline[key] ?? 0;
    if (n > allowed) out.push({ key, allowed, found: n });
  }
  return out.sort((a, b) => a.key.localeCompare(b.key));
}

/** Baseline lowered to what is still present; never adds an entry or raises a count. */
export function tightened(baseline, current) {
  const next = {};
  for (const key of Object.keys(baseline).sort()) {
    const n = Math.min(baseline[key], current[key] ?? 0);
    if (n > 0) next[key] = n;
  }
  return next;
}

function readBaseline(text) {
  const parsed = JSON.parse(text);
  if (!parsed || typeof parsed.entries !== "object") throw new Error("lint-baseline.json has no entries");
  return parsed.entries;
}

function runEslint() {
  const bin = path.join(ROOT, "node_modules", "eslint", "bin", "eslint.js");
  const run = spawnSync(process.execPath, [bin, ".", "-f", "json"], {
    cwd: ROOT, encoding: "utf8", maxBuffer: 1024 * 1024 * 1024,
  });
  // ESLint exits 1 when it reports errors and 2 when it could not run at all.
  if (run.status !== 0 && run.status !== 1) {
    console.error(run.stderr || run.stdout);
    throw new Error(`ESLint could not run (exit ${run.status})`);
  }
  return JSON.parse(run.stdout);
}

function total(entries) {
  return Object.values(entries).reduce((a, b) => a + b, 0);
}

function report(increases) {
  for (const i of increases.slice(0, 200)) {
    const [file, rule, severity] = i.key.split("|");
    console.error(`  ${file}  ${rule} (${severity}): recorded ${i.allowed}, found ${i.found}`);
  }
  if (increases.length > 200) console.error(`  ... and ${increases.length - 200} more`);
}

function main() {
  if (!existsSync(BASELINE_FILE)) {
    console.error("lint-baseline.json is missing. It is never generated automatically.");
    process.exit(2);
  }
  const baseline = readBaseline(readFileSync(BASELINE_FILE, "utf8"));

  const refIndex = args.indexOf("--no-expansion");
  if (refIndex !== -1) {
    const ref = args[refIndex + 1];
    if (!ref) { console.error("--no-expansion needs a git ref"); process.exit(2); }
    const show = spawnSync("git", ["show", `${ref}:lint-baseline.json`], { cwd: ROOT, encoding: "utf8", maxBuffer: 1024 * 1024 * 1024 });
    if (show.status !== 0) {
      console.log(`No lint baseline at ${ref}; this change introduces it.`);
      return;
    }
    const increases = findIncreases(readBaseline(show.stdout), baseline);
    if (increases.length) {
      console.error(`The lint baseline was enlarged compared with ${ref} (${increases.length} entries). Fix the new violations instead:`);
      report(increases);
      process.exit(1);
    }
    console.log(`Lint baseline not enlarged compared with ${ref} (${total(baseline)} recorded violations).`);
    return;
  }

  const current = countViolations(runEslint());
  const increases = findIncreases(baseline, current);

  if (args.includes("--tighten")) {
    if (increases.length) {
      console.error("New violations exist; the baseline is never enlarged. Fix these first:");
      report(increases);
      process.exit(1);
    }
    const next = tightened(baseline, current);
    writeFileSync(BASELINE_FILE, JSON.stringify({ version: 1, entries: next }, null, 1) + "\n");
    console.log(`Baseline tightened: ${total(baseline)} -> ${total(next)} recorded violations.`);
    return;
  }

  if (increases.length) {
    console.error(`Lint: ${increases.length} file/rule entries exceed the recorded baseline. New violations are not allowed:`);
    report(increases);
    process.exit(1);
  }
  const fixed = total(baseline) - total(tightened(baseline, current));
  console.log(`Lint baseline check passed: no new violations (${total(current)} existing, ${total(baseline)} recorded${fixed ? `, ${fixed} fixed - run --tighten` : ""}).`);
}

if (import.meta.url === `file://${process.argv[1]}`) main();
