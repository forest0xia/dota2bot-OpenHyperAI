#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import cp from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..');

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
	console.error('ERROR: wasmoon not found.');
	process.exit(2);
}

const files = cp.execSync('git status --porcelain', { cwd: REPO_ROOT })
	.toString()
	.split(/\r?\n/)
	.filter(Boolean)
	.map((l) => l.slice(3).trim().replace(/^"|"$/g, ''))
	.filter((f) => f.endsWith('.lua') && !f.startsWith('tests/') && fs.existsSync(path.join(REPO_ROOT, f)));

function stripCommentsAndStrings(src) {
	let out = '';
	let i = 0;
	const n = src.length;
	while (i < n) {
		const ch = src[i];
		const next = src[i + 1];
		if (ch === '-' && next === '-') {
			if (src[i + 2] === '[') {
				let eq = 0;
				let j = i + 3;
				while (src[j] === '=') { eq++; j++; }
				if (src[j] === '[') {
					const close = ']' + '='.repeat(eq) + ']';
					const endIdx = src.indexOf(close, j + 1);
					i = endIdx >= 0 ? endIdx + close.length : n;
					out += ' ';
					continue;
				}
			}
			const nl = src.indexOf('\n', i);
			i = nl >= 0 ? nl : n;
			continue;
		}
		if (ch === '"' || ch === "'") {
			const q = ch;
			i++;
			while (i < n && src[i] !== q) {
				if (src[i] === '\\') i++;
				i++;
			}
			i++;
			out += '""';
			continue;
		}
		if (ch === '[') {
			let eq = 0;
			let j = i + 1;
			while (src[j] === '=') { eq++; j++; }
			if (src[j] === '[' && (eq > 0 || (i === 0 || !/[A-Za-z0-9_)\]]/.test(src[i - 1])))) {
				const close = ']' + '='.repeat(eq) + ']';
				const endIdx = src.indexOf(close, j + 1);
				if (endIdx >= 0) {
					i = endIdx + close.length;
					out += '""';
					continue;
				}
			}
		}
		out += ch;
		i++;
	}
	return out;
}

const forbiddenRe = /\bgoto\s+[A-Za-z_]|::[A-Za-z_][A-Za-z0-9_]*::|\/\/|<<|>>|\bcontinue\b/;
const rawRequireRe = /\b(?:require|dofile)\("bots[./]/;

const engine = await new LuaFactory().createEngine();
let syntaxErr = 0;
let lua51Warn = 0;
let rawReqErr = 0;
let over1000 = [];

for (const rel of files) {
	const full = path.join(REPO_ROOT, rel);
	const raw = fs.readFileSync(full, 'utf8');
	const lines = raw.split(/\r?\n/).length;
	if ((rel.startsWith('bots/FunLib/strategy/') || rel.startsWith('bots/FunLib/farm/')
		|| rel.startsWith('bots/FunLib/retreat/') || rel.startsWith('bots/FunLib/push/')
		|| rel.startsWith('bots/FunLib/defend/') || rel.startsWith('bots/FunLib/attack/')
		|| rel.startsWith('bots/FunLib/laning/') || rel.startsWith('bots/mode_')) && lines >= 1000) {
		over1000.push(`${rel} (${lines}L)`);
	}
	if (rawRequireRe.test(raw)) {
		console.error(`RAW-REQUIRE-UNPOSTPROCESSED: ${rel}`);
		rawReqErr++;
	}
	const code = stripCommentsAndStrings(raw);
	const m = forbiddenRe.exec(code);
	if (m) {
		console.error(`LUA51-FORBIDDEN [${m[0]}]: ${rel}`);
		lua51Warn++;
	}
	try {
		engine.global.set('__SRC__', raw);
		engine.global.set('__NAME__', '@' + rel);
		await engine.doString('local fn, err = load(__SRC__, __NAME__); if not fn then error(err) end');
	} catch (e) {
		console.error(`SYNTAX ERR: ${rel}: ${e.message}`);
		syntaxErr++;
	}
}

console.log(`Checked ${files.length} modified/new Lua files -> syntaxErr=${syntaxErr}, lua51Forbidden=${lua51Warn}, rawRequire=${rawReqErr}, coreFiles>=1000L=${over1000.length}`);
if (over1000.length > 0) console.error('Core files >= 1000L:', over1000.join(', '));
process.exit(syntaxErr > 0 || lua51Warn > 0 || rawReqErr > 0 || over1000.length > 0 ? 1 : 0);
