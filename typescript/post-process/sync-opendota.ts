// sync-opendota.ts
// Official OpenDota public REST + Explorer SQL API data sync tool.
// Replaces the Cloudflare-403-blocked Dotabuff scraper and regenerates:
//   - typescript/bots/FunLib/aba_hero_pos_weights.ts (Pro/Parsed Pos 1-5 %, sum=100)
//   - typescript/bots/FunLib/aba_draft_meta.ts       (Winrate %, Pickrate %, Pro Contest, CM availability)
//   - typescript/bots/FunLib/aba_matchups.ts         (Top-10 synergies/counters + continuous GetSynergyScore)
//   - bots/FretBots/matchups_data.lua                (Full 128x128 Empirical-Bayes enemy advantage matrix)
//
// Usage: npm run sync-opendota && npm run build

import fs from "node:fs";
import path from "node:path";

const HEADERS = { "User-Agent": "OpenHyperAI-BotDataSync/2.0" };
const NUM_CHUNKS = Number(process.env.OPENDOTA_CHUNKS || "20");
const CHUNK_SPAN = 200_000;
const PRIOR_VS = 80.0;
const PRIOR_ALLY = 80.0;

interface HeroStatInfo {
    id: number;
    name: string;
    attackType: string;
    roles: string[];
    cmEnabled: boolean;
    proPick: number;
    proBan: number;
}

function sleep(ms: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, ms));
}

function logit(p: number): number {
    const clamped = Math.max(1e-5, Math.min(1 - 1e-5, p));
    return Math.log(clamped / (1 - clamped));
}

function sigmoid(x: number): number {
    return 1 / (1 + Math.exp(-x));
}

async function fetchJson(url: string, retries = 4): Promise<any> {
    for (let attempt = 0; attempt < retries; attempt++) {
        try {
            const res = await fetch(url, { headers: HEADERS });
            if (res.ok) {
                return await res.json();
            }
            const body = (await res.text()).slice(0, 200);
            console.warn(`  [HTTP ${res.status}] attempt ${attempt + 1}/${retries}: ${body}`);
            if (res.status === 429) {
                await sleep(10_000 * (attempt + 1));
            } else if (res.status >= 500) {
                await sleep(4_000 * (attempt + 1));
            } else {
                await sleep(2_000);
            }
        } catch (err) {
            console.warn(`  [ERR] attempt ${attempt + 1}/${retries}:`, err);
            await sleep(4_000 * (attempt + 1));
        }
    }
    return null;
}

async function queryExplorer(sql: string): Promise<any> {
    const url = "https://api.opendota.com/api/explorer?sql=" + encodeURIComponent(sql);
    return fetchJson(url);
}

function loadHeroEnumOrder(repoRoot: string): Array<[string, string]> {
    const heroesPath = path.join(repoRoot, "typescript/bots/ts_libs/dota/heroes.ts");
    const txt = fs.readFileSync(heroesPath, "utf-8");
    const order: Array<[string, string]> = [];
    const re = /(\w+)\s*=\s*"(npc_dota_hero_[^"]+)"/g;
    let m: RegExpExecArray | null;
    while ((m = re.exec(txt)) !== null) {
        if (m[2] === "npc_dota_hero_lone_druid_bear") continue;
        order.push([m[1], m[2]]);
    }
    return order;
}

async function main() {
    const repoRoot = path.resolve(__dirname, "../..");
    const enumOrder = loadHeroEnumOrder(repoRoot);
    const npcToEnum = new Map<string, string>(enumOrder.map(([k, v]) => [v, k]));

    console.log("=== Step 1: Fetching OpenDota heroStats ===");
    const rawStats = await fetchJson("https://api.opendota.com/api/heroStats");
    if (!Array.isArray(rawStats)) {
        throw new Error("Failed to fetch OpenDota /api/heroStats");
    }

    const idToHero = new Map<number, HeroStatInfo>();
    for (const h of rawStats) {
        idToHero.set(Number(h.id), {
            id: Number(h.id),
            name: String(h.name),
            attackType: String(h.attack_type || "Melee"),
            roles: Array.isArray(h.roles) ? h.roles : [],
            cmEnabled: h.cm_enabled !== false,
            proPick: Number(h.pro_pick || 0),
            proBan: Number(h.pro_ban || 0),
        });
    }
    console.log(`Loaded ${idToHero.size} heroes.`);

    console.log("=== Step 2: Fetching Pro/Parsed Pos 1-5 Distribution (Recent 4 Patches) ===");
    const qPos = `
    WITH recent_patches AS (
      SELECT patch, ROW_NUMBER() OVER (ORDER BY patch DESC) AS rn
      FROM (SELECT DISTINCT patch FROM match_patch) p
      LIMIT 4
    ),
    ranked AS (
      SELECT
        pm.hero_id,
        pm.lane_role,
        (5 - rp.rn) AS w,
        ROW_NUMBER() OVER (PARTITION BY pm.match_id, (pm.player_slot >= 128) ORDER BY COALESCE(pm.net_worth, pm.gold_per_min * 30, 0) DESC) AS nw_rank,
        ROW_NUMBER() OVER (PARTITION BY pm.match_id, (pm.player_slot >= 128), pm.lane_role ORDER BY COALESCE(pm.net_worth, pm.gold_per_min * 30, 0) DESC) AS lane_nw_rank
      FROM player_matches pm
      JOIN match_patch mp ON pm.match_id = mp.match_id
      JOIN recent_patches rp ON mp.patch = rp.patch
      WHERE pm.lane_role IN (1, 2, 3, 4)
    ),
    classified AS (
      SELECT
        hero_id,
        w,
        CASE
          WHEN lane_role = 2 AND lane_nw_rank = 1 THEN 2
          WHEN lane_role = 1 AND lane_nw_rank = 1 AND nw_rank <= 3 THEN 1
          WHEN lane_role = 3 AND lane_nw_rank = 1 AND nw_rank <= 3 THEN 3
          WHEN lane_role = 1 THEN 5
          WHEN lane_role = 3 THEN 4
          WHEN lane_role = 4 AND nw_rank <= 3 THEN 3
          ELSE 4
        END AS pos
      FROM ranked
    )
    SELECT
      hero_id,
      SUM(w) AS total_w,
      COUNT(*) AS raw_games,
      SUM(CASE WHEN pos = 1 THEN w ELSE 0 END) AS p1,
      SUM(CASE WHEN pos = 2 THEN w ELSE 0 END) AS p2,
      SUM(CASE WHEN pos = 3 THEN w ELSE 0 END) AS p3,
      SUM(CASE WHEN pos = 4 THEN w ELSE 0 END) AS p4,
      SUM(CASE WHEN pos = 5 THEN w ELSE 0 END) AS p5
    FROM classified
    GROUP BY hero_id
    ORDER BY hero_id`;

    const posRes = await queryExplorer(qPos);
    const posWeights = new Map<string, number[]>();
    if (posRes && Array.isArray(posRes.rows)) {
        for (const row of posRes.rows) {
            const info = idToHero.get(Number(row.hero_id));
            if (!info) continue;
            const rawGames = Number(row.raw_games || 0);
            if (rawGames < 30) continue; // Low-sample brand-new heroes retain existing/fallback weights
            const tw = Math.max(1, Number(row.total_w));
            const pcts = [1, 2, 3, 4, 5].map(k => Math.round((100 * Number(row[`p${k}`])) / tw));
            const diff = 100 - pcts.reduce((a, b) => a + b, 0);
            if (diff !== 0) {
                let maxI = 0;
                for (let i = 1; i < 5; i++) if (pcts[i] > pcts[maxI]) maxI = i;
                pcts[maxI] = Math.max(0, pcts[maxI] + diff);
            }
            posWeights.set(info.name, pcts);
        }
    }
    // Preserve brand-new hero defaults if <30 pro games
    if (!posWeights.has("npc_dota_hero_bex")) {
        posWeights.set("npc_dota_hero_bex", [0, 12, 23, 35, 30]);
    }

    console.log(`=== Step 3: Fetching ${NUM_CHUNKS} public_matches chunks ===`);
    const maxRes = await queryExplorer("SELECT max(match_id) AS m FROM public_matches");
    const maxId = Number(maxRes?.rows?.[0]?.m || 0);
    if (!maxId) throw new Error("Failed to read max(match_id)");

    const heroGames = new Map<number, number>();
    const heroWins = new Map<number, number>();
    const vsGames = new Map<number, number>();
    const vsWins = new Map<number, number>();
    const allyGames = new Map<number, number>();
    const allyWins = new Map<number, number>();

    const pairKey = (a: number, b: number) => a * 1000 + b;
    const addMap = (m: Map<number, number>, k: number, v: number) => m.set(k, (m.get(k) || 0) + v);

    let totalMatches = 0;
    let highRankMatches = 0;

    for (let c = 0; c < NUM_CHUNKS; c++) {
        const hi = maxId - c * CHUNK_SPAN;
        const lo = hi - CHUNK_SPAN;
        const sql = `
        SELECT radiant_win AS w, avg_rank_tier AS rt, radiant_team AS r, dire_team AS d
        FROM public_matches
        WHERE match_id > ${lo} AND match_id <= ${hi}
          AND game_mode IN (2, 22)
          AND duration >= 900
          AND (avg_rank_tier IS NULL OR avg_rank_tier >= 35)
          AND array_length(radiant_team, 1) = 5 AND array_length(dire_team, 1) = 5
          AND radiant_team[1] > 0 AND dire_team[1] > 0`;

        const res = await queryExplorer(sql);
        const rows = res?.rows || [];
        let valid = 0;
        for (const row of rows) {
            const rTeam: number[] = row.r;
            const dTeam: number[] = row.d;
            if (!Array.isArray(rTeam) || !Array.isArray(dTeam) || rTeam.length !== 5 || dTeam.length !== 5) continue;
            if (rTeam.some(h => !idToHero.has(h)) || dTeam.some(h => !idToHero.has(h))) continue;

            const rt = row.rt == null ? 0 : Number(row.rt);
            const w = rt >= 70 ? 2.0 : rt >= 60 ? 1.6 : rt >= 50 ? 1.25 : 1.0;
            if (rt >= 60) highRankMatches++;

            const rWin = Boolean(row.w);
            for (const h of rTeam) {
                addMap(heroGames, h, w);
                if (rWin) addMap(heroWins, h, w);
            }
            for (const h of dTeam) {
                addMap(heroGames, h, w);
                if (!rWin) addMap(heroWins, h, w);
            }
            for (const rh of rTeam) {
                for (const dh of dTeam) {
                    addMap(vsGames, pairKey(rh, dh), w);
                    addMap(vsGames, pairKey(dh, rh), w);
                    if (rWin) addMap(vsWins, pairKey(rh, dh), w);
                    else addMap(vsWins, pairKey(dh, rh), w);
                }
            }
            for (let i = 0; i < 5; i++) {
                for (let j = i + 1; j < 5; j++) {
                    const ra = Math.min(rTeam[i], rTeam[j]);
                    const rb = Math.max(rTeam[i], rTeam[j]);
                    addMap(allyGames, pairKey(ra, rb), w);
                    if (rWin) addMap(allyWins, pairKey(ra, rb), w);

                    const da = Math.min(dTeam[i], dTeam[j]);
                    const db = Math.max(dTeam[i], dTeam[j]);
                    addMap(allyGames, pairKey(da, db), w);
                    if (!rWin) addMap(allyWins, pairKey(da, db), w);
                }
            }
            valid++;
        }
        totalMatches += valid;
        console.log(`  Chunk ${c + 1}/${NUM_CHUNKS}: +${valid} matches (total=${totalMatches}, high=${highRankMatches})`);
        await sleep(800);
    }

    const nowStr = new Date().toISOString().slice(0, 19).replace("T", " ");
    const allIds = Array.from(idToHero.keys()).filter(id => npcToEnum.has(idToHero.get(id)!.name)).sort((a, b) => a - b);
    const heroWr = new Map<number, number>();
    let totalHeroPicks = 0;
    for (const id of allIds) {
        const g = heroGames.get(id) || 0;
        const w = heroWins.get(id) || 0;
        heroWr.set(id, (w + 10) / (g + 20));
        totalHeroPicks += g;
    }

    const sameCoreSpecialist = (n1: string, n2: string): boolean => {
        const w1 = posWeights.get(n1) || [20, 20, 20, 20, 20];
        const w2 = posWeights.get(n2) || [20, 20, 20, 20, 20];
        for (let p = 0; p < 3; p++) {
            if (w1[p] >= 70 && w2[p] >= 70) {
                const o1 = w1.reduce((a, b) => a + b, 0) - w1[p];
                const o2 = w2.reduce((a, b) => a + b, 0) - w2[p];
                if (o1 <= 20 && o2 <= 20) return true;
            }
        }
        return false;
    };

    // Write aba_hero_pos_weights.ts
    const posOut: string[] = [
        'import { HeroName } from "bots/ts_libs/dota/heroes";',
        "",
        "export type HeroPositionMap = {",
        "    [key: string]: number[];",
        "};",
        "",
        `// Real Pos 1-5 percentage distribution (sum = 100) from OpenDota (${nowStr}, ${totalMatches} matches).`,
        "export const HeroPositions: HeroPositionMap = {",
    ];
    for (const [enumKey, npc] of enumOrder) {
        const w = posWeights.get(npc) || [20, 20, 20, 20, 20];
        posOut.push(`    [HeroName.${enumKey}]: [${w[0]}, ${w[1]}, ${w[2]}, ${w[3]}, ${w[4]}],`);
    }
    posOut.push("};", "", "export function GetHeroPositions(): HeroPositionMap {", "    return HeroPositions;", "}", "");
    fs.writeFileSync(path.join(repoRoot, "typescript/bots/FunLib/aba_hero_pos_weights.ts"), posOut.join("\n"), "utf-8");

    // Write aba_draft_meta.ts
    const sortedByNpc = [...allIds].sort((a, b) => idToHero.get(a)!.name.localeCompare(idToHero.get(b)!.name));
    const metaOut: string[] = [
        `// Hero Draft Metadata generated on ${nowStr} from ${totalMatches} OpenDota ranked/CM matches (${highRankMatches} high-MMR).`,
        "",
        "export interface HeroDraftMeta {",
        "    winrate: number;",
        "    pickrate: number;",
        "    proContest: number;",
        "    cmEnabled: boolean;",
        "}",
        "",
        "export const DraftMeta: { [heroName: string]: HeroDraftMeta } = {",
    ];
    for (const id of sortedByNpc) {
        const info = idToHero.get(id)!;
        const wr = Number(((heroWr.get(id) || 0.5) * 100).toFixed(2));
        const pr = Number(((1000 * (heroGames.get(id) || 0)) / Math.max(1, totalHeroPicks)).toFixed(2));
        const pc = info.proPick + info.proBan;
        metaOut.push(`    ${info.name}: { winrate: ${wr}, pickrate: ${pr}, proContest: ${pc}, cmEnabled: ${info.cmEnabled} },`);
    }
    metaOut.push(
        "};",
        "",
        "export function GetDraftMeta(heroName: string): HeroDraftMeta | null {",
        "    return DraftMeta[heroName] || null;",
        "}",
        "",
        "export function IsHeroCMEnabled(heroName: string): boolean {",
        "    const meta = DraftMeta[heroName];",
        "    if (meta == null) return true;",
        "    return meta.cmEnabled;",
        "}",
        ""
    );
    fs.writeFileSync(path.join(repoRoot, "typescript/bots/FunLib/aba_draft_meta.ts"), metaOut.join("\n"), "utf-8");

    // Compute & write matchups_data.lua and aba_matchups.ts
    const luaLines: string[] = [
        "-----",
        `-- Generated from OpenDota public ranked/CM matches (${totalMatches} matches, ${highRankMatches} high-MMR) on ${nowStr}.`,
        "-- Convention: matchups[cand][enemy] = enemy advantage (%) over cand (positive => enemy counters cand).",
        "-----",
        "",
        "local heroList = {",
    ];
    const tsMatchupLines: string[] = [
        'import { HeroMatchups } from "bots/ts_libs/bots";',
        "",
        `// Real hero synergies and counters from ${totalMatches} OpenDota ranked/CM matches (${nowStr}).`,
        "const heroes: HeroMatchups = {",
    ];
    const tsSynScoreLines: string[] = [
        "",
        "// Empirical-Bayes ally synergy advantage (in %) for significant pairs (|syn| >= 0.75%).",
        "const synergyScores: { [hero: string]: { [ally: string]: number } } = {",
    ];

    for (const candId of sortedByNpc) {
        const candName = idToHero.get(candId)!.name;
        const lCand = logit(heroWr.get(candId) || 0.5);

        const vsEntries: Array<[string, number]> = [];
        for (const enemyId of sortedByNpc) {
            if (enemyId === candId) continue;
            const g = vsGames.get(pairKey(enemyId, candId)) || 0;
            if (g <= 0) continue;
            const wE = vsWins.get(pairKey(enemyId, candId)) || 0;
            const expE = sigmoid(logit(heroWr.get(enemyId) || 0.5) - lCand);
            const adv = Number((((wE + PRIOR_VS * expE) / (g + PRIOR_VS) - expE) * 100).toFixed(2));
            vsEntries.push([idToHero.get(enemyId)!.name, adv]);
        }
        vsEntries.sort((a, b) => b[1] - a[1]);

        luaLines.push(`    ['${candName}'] = {`);
        for (const [enemyName, adv] of vsEntries) {
            if (adv !== 0) luaLines.push(`        ['${enemyName}'] = ${adv},`);
        }
        luaLines.push("    },");

        const counters = [...vsEntries].sort((a, b) => a[1] - b[1]).slice(0, 10).map(x => x[0]);

        const synEntries: Array<[string, number]> = [];
        for (const allyId of sortedByNpc) {
            if (allyId === candId) continue;
            const a = Math.min(candId, allyId);
            const b = Math.max(candId, allyId);
            const g = allyGames.get(pairKey(a, b)) || 0;
            if (g <= 0) continue;
            const wBoth = allyWins.get(pairKey(a, b)) || 0;
            const expBoth = sigmoid(lCand + logit(heroWr.get(allyId) || 0.5));
            const syn = Number((((wBoth + PRIOR_ALLY * expBoth) / (g + PRIOR_ALLY) - expBoth) * 100).toFixed(2));
            synEntries.push([idToHero.get(allyId)!.name, syn]);
        }
        synEntries.sort((a, b) => b[1] - a[1]);

        const topSyns = synEntries.filter(([ally, sc]) => sc > 0 && !sameCoreSpecialist(candName, ally)).slice(0, 10).map(x => x[0]);
        tsMatchupLines.push(`    ${candName}: {`);
        tsMatchupLines.push("        synergy: [");
        for (const s of topSyns) tsMatchupLines.push(`            "${s}",`);
        tsMatchupLines.push("        ],");
        tsMatchupLines.push("        counter: [");
        for (const c of counters) tsMatchupLines.push(`            "${c}",`);
        tsMatchupLines.push("        ],");
        tsMatchupLines.push("    },");

        const sigSyns = synEntries
            .filter(([ally, sc]) => Math.abs(sc) >= 0.75 && !(sc > 0 && sameCoreSpecialist(candName, ally)))
            .map(([ally, sc]) => `${ally}: ${sc}`);
        tsSynScoreLines.push(`    ${candName}: { ${sigSyns.join(", ")} },`);
    }

    luaLines.push("}", "", "return heroList", "");
    fs.writeFileSync(path.join(repoRoot, "bots/FretBots/matchups_data.lua"), luaLines.join("\n"), "utf-8");

    tsMatchupLines.push("};", ...tsSynScoreLines, "};", "",
        'export function GetHeroMatchups(heroName: string, type: "counter" | "synergy"): string[] {',
        "    const matchups = heroes[heroName];",
        "    if (!matchups) return [];",
        "    return matchups[type];",
        "}",
        "",
        "export function IsSynergy(name1: string, name2: string): boolean {",
        '    return GetHeroMatchups(name1, "synergy").includes(name2);',
        "}",
        "",
        "export function IsCounter(name1: string, name2: string): boolean {",
        '    return GetHeroMatchups(name1, "counter").includes(name2);',
        "}",
        "",
        "export function GetSynergyScore(name1: string, name2: string): number {",
        "    const row = synergyScores[name1];",
        "    if (!row) return 0;",
        "    return row[name2] || 0;",
        "}",
        ""
    );
    fs.writeFileSync(path.join(repoRoot, "typescript/bots/FunLib/aba_matchups.ts"), tsMatchupLines.join("\n"), "utf-8");

    console.log("All OpenDota draft tables updated! Run `npm run build` to compile TS -> Lua.");
}

main().catch(err => {
    console.error(err);
    process.exit(1);
});
