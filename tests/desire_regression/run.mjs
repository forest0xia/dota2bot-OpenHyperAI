#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..');
const BOTS_DIR = path.join(REPO_ROOT, 'bots');
const CASES_DIR = path.join(__dirname, 'cases');
const MOCK_PATH = path.join(__dirname, 'dota_mock.lua');

// Resolve wasmoon from local node_modules or fallback scratch lua_vm
const require = createRequire(import.meta.url);
let LuaFactory;
for (const candidate of [
    'wasmoon',
    'C:/Users/JoyJ/.gemini/antigravity/brain/6f2c6fb5-a4f1-418b-a7ad-180912b32c4e/scratch/lua_vm/node_modules/wasmoon',
]) {
    try {
        ({ LuaFactory } = require(candidate));
        break;
    } catch (_) {}
}
if (!LuaFactory) {
    console.error('ERROR: wasmoon not found. Install with: npm i -D wasmoon');
    process.exit(2);
}

const filterArg = process.argv[2] || '';

function normalizeLuaPath(modPath) {
    let rel = String(modPath).replace(/\\/g, '/');
    const botsPrefix = BOTS_DIR.replace(/\\/g, '/');
    if (rel.startsWith(botsPrefix)) {
        rel = rel.slice(botsPrefix.length).replace(/^\/+/, '');
    } else if (rel.startsWith('bots/')) {
        rel = rel.slice(5);
    } else if (rel.startsWith('bots.')) {
        rel = rel.slice(5).replace(/\./g, '/');
    } else if (!rel.includes('/')) {
        rel = rel.replace(/\./g, '/');
    }
    rel = rel.replace(/^\/+/, '');
    if (!rel.endsWith('.lua')) rel += '.lua';
    const full = path.join(BOTS_DIR, rel);
    if (fs.existsSync(full)) return full;
    // Also check relative to tests/desire_regression
    const testFull = path.join(__dirname, rel);
    if (fs.existsSync(testFull)) return testFull;
    return null;
}

async function runCaseFile(factory, filePath) {
    const lua = await factory.createEngine({ openStandardLibs: true });
    try {
        // Expose host file loader for require() and dofile()
        lua.global.set('__HOST_READ_LUA__', (modPath) => {
            const resolved = normalizeLuaPath(modPath);
            if (!resolved) return null;
            return fs.readFileSync(resolved, 'utf8');
        });
        lua.global.set('__HOST_RESOLVE_PATH__', (modPath) => {
            const resolved = normalizeLuaPath(modPath);
            return resolved ? resolved.replace(/\\/g, '/') : null;
        });
        lua.global.set('__BOTS_ROOT__', BOTS_DIR.replace(/\\/g, '/'));
        lua.global.set('__TESTS_ROOT__', __dirname.replace(/\\/g, '/'));

        // Load Lua 5.1 compat shim + Dota 2 Bot VM mock + test framework
        const mockCode = fs.readFileSync(MOCK_PATH, 'utf8');
        await lua.doString(mockCode);

        // Load test cases file
        const caseCode = fs.readFileSync(filePath, 'utf8');
        const resultsJson = await lua.doString(`
            __TEST_RESULTS__ = {}
            __CURRENT_SUITE__ = ${JSON.stringify(path.basename(filePath))}
            local fn, err = load(${JSON.stringify(caseCode)}, "@" .. __CURRENT_SUITE__)
            if not fn then error("Load failed: " .. tostring(err)) end
            fn()
            return __ENCODE_RESULTS__(__TEST_RESULTS__)
        `);
        return JSON.parse(resultsJson);
    } finally {
        lua.global.close();
    }
}

function collectMainScriptCorpus() {
    const chunks = [];
    function walk(dir) {
        for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
            const full = path.join(dir, ent.name);
            if (ent.isDirectory()) {
                if (ent.name === 'jmz') continue; // skip pure J definitions; require real callers!
                walk(full);
            } else if (ent.isFile() && ent.name.endsWith('.lua') && ent.name !== 'jmz_func.lua') {
                chunks.push(fs.readFileSync(full, 'utf8'));
            }
        }
    }
    walk(BOTS_DIR);
    return chunks.join('\n');
}

function lintTestNeutrality(caseFiles) {
    const heroLibDir = path.join(BOTS_DIR, 'BotLib');
    const heroSlugs = fs.existsSync(heroLibDir)
        ? fs.readdirSync(heroLibDir)
              .filter((f) => f.startsWith('hero_') && f.endsWith('.lua'))
              .map((f) => f.slice(5, -4))
        : [];
    const heroWordRe = heroSlugs.length > 0 ? new RegExp(`\\b(${heroSlugs.join('|')})\\b`, 'i') : null;
    const mainCorpus = collectMainScriptCorpus();
    const violations = [];

    for (const f of caseFiles) {
        const full = path.join(CASES_DIR, f);
        const lines = fs.readFileSync(full, 'utf8').split(/\r?\n/);
        lines.forEach((line, idx) => {
            const ln = idx + 1;
            const trimmed = line.trim();
            if (trimmed.startsWith('--')) return;
            if (/\bnpc_dota_hero_[a-z0-9_]+\b/i.test(line)) {
                violations.push(`${f}:${ln} forbidden hero identifier`);
            }
            if (heroWordRe && heroWordRe.test(line)) {
                const m = line.match(heroWordRe);
                violations.push(`${f}:${ln} forbidden concrete hero name '${m[1]}'`);
            }
            if (/\bitem_[a-z0-9_]+\b/i.test(line) || /\bitems\s*=/.test(line)) {
                violations.push(`${f}:${ln} forbidden concrete item name/spec`);
            }
            if (/\bmodifier_[a-z0-9_]+\b/i.test(line) || /\bmodifiers\s*=/.test(line)) {
                violations.push(`${f}:${ln} forbidden concrete buff/modifier name/spec`);
            }
            if (/\babilit(y|ies)\s*=/.test(line)) {
                violations.push(`${f}:${ln} forbidden concrete ability spec`);
            }
            // Verify every J-helper reference is actually used by main scripts in bots/
            for (const m of line.matchAll(/\b(?:w\.)?J\.([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)?)/g)) {
                const sym = m[1];
                if (!mainCorpus.includes(`J.${sym}`)) {
                    violations.push(`${f}:${ln} J.${sym} is NOT used in main bots/ scripts`);
                }
            }
            for (const m of line.matchAll(/\b(?:w\.)?J\.([A-Za-z_][A-Za-z0-9_]*)\[['"]([A-Za-z_][A-Za-z0-9_]*)['"]\]/g)) {
                const symDot = `J.${m[1]}.${m[2]}`;
                const symBrk1 = `J.${m[1]}['${m[2]}']`;
                const symBrk2 = `J.${m[1]}["${m[2]}"]`;
                if (!mainCorpus.includes(symDot) && !mainCorpus.includes(symBrk1) && !mainCorpus.includes(symBrk2)) {
                    violations.push(`${f}:${ln} ${symBrk1} is NOT used in main bots/ scripts`);
                }
            }
        });
    }
    return violations;
}

async function main() {
    const factory = new LuaFactory();
    const files = fs
        .readdirSync(CASES_DIR)
        .filter((f) => f.endsWith('.lua') && (!filterArg || f.includes(filterArg)))
        .sort();

    if (files.length === 0) {
        console.log('No test files found in', CASES_DIR);
        return;
    }

    const neutralityViolations = lintTestNeutrality(files);
    if (neutralityViolations.length > 0) {
        console.error('========================================================================');
        console.error('  TEST NEUTRALITY GATE FAILED (Hero/Skill/Buff/Item/Unused-J Forbidden)');
        console.error('========================================================================');
        for (const v of neutralityViolations) console.error('  VIOLATION:', v);
        process.exit(1);
    }
    console.log(`[NEUTRALITY GATE] PASS (${files.length} suites: 0 hero/skill/buff/item names, 0 unused J calls)`);

    const allResults = [];
    for (const f of files) {
        const res = await runCaseFile(factory, path.join(CASES_DIR, f));
        allResults.push(...res);
    }

    // Group stats
    let passed = 0;
    let failed = 0;
    const bySuite = new Map();
    const byConflict = new Map();

    for (const r of allResults) {
        if (r.ok) passed++;
        else failed++;
        if (!bySuite.has(r.suite)) bySuite.set(r.suite, []);
        bySuite.get(r.suite).push(r);
        if (r.conflict) {
            if (!byConflict.has(r.conflict)) byConflict.set(r.conflict, []);
            byConflict.get(r.conflict).push(r);
        }
    }

    console.log('========================================================================');
    console.log('  DOTA2BOT DESIRE & STRATEGY REGRESSION + CONFLICT AUDIT SUITE');
    console.log('========================================================================');
    for (const [suite, items] of bySuite.entries()) {
        const sp = items.filter((x) => x.ok).length;
        const sf = items.length - sp;
        console.log(`\n[${suite}]  PASS=${sp}  FAIL=${sf}`);
        for (const it of items) {
            const tag = it.ok ? 'PASS' : 'FAIL';
            const ctag = it.conflict ? ` {${it.conflict}}` : '';
            const src = it.source ? ` [${it.source}]` : '';
            console.log(`  ${tag} | ${it.id}${ctag}${src}: ${it.name}`);
            if (!it.ok) {
                console.log(`       -> ${it.error}`);
            }
        }
    }

    console.log('\n========================================================================');
    console.log('  CONFLICT / SELF-CONTRADICTION MATRIX (ALLOWED CONFLICT GROUPS)');
    console.log('========================================================================');
    for (const [cid, items] of [...byConflict.entries()].sort()) {
        const pCnt = items.filter((x) => x.ok).length;
        const fCnt = items.length - pCnt;
        const status =
            pCnt > 0 && fCnt > 0
                ? 'ACTIVE CONFLICT (one side PASS, opposite side FAIL)'
                : fCnt === items.length
                  ? 'ALL FAIL'
                  : 'ALL PASS (coexisting / non-contradictory)';
        console.log(`\n  [${cid}] ${status}`);
        for (const it of items) {
            console.log(`    - ${it.ok ? 'PASS' : 'FAIL'} ${it.id} (${it.source || 'spec'}): ${it.name}`);
            if (!it.ok) console.log(`           reason: ${it.error}`);
        }
    }

    console.log('\n------------------------------------------------------------------------');
    console.log(`TOTAL: ${allResults.length} tests | PASS: ${passed} | FAIL: ${failed} | CONFLICT GROUPS: ${byConflict.size}`);
    console.log('------------------------------------------------------------------------');

    // Save machine-readable JSON report next to runner
    const reportPath = path.join(__dirname, 'last_report.json');
    fs.writeFileSync(
        reportPath,
        JSON.stringify({ total: allResults.length, passed, failed, results: allResults }, null, 2),
        'utf8'
    );
    if (failed > 0) process.exitCode = 1;
}

main().catch((err) => {
    console.error(err);
    process.exit(2);
});
