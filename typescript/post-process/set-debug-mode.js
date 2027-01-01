// Sets `export const DebugMode = <true|false>;` in typescript/bots/FunLib/utils.ts.
// Used by `npm run debug:on` / `npm run debug:off`, and by `npm run release`, which always
// turns it off so a release never ships with debug output on.
const fs = require("fs");
const path = require("path");

const value = process.argv[2];
if (value !== "true" && value !== "false") {
    console.error("Usage: node set-debug-mode.js <true|false>");
    process.exit(1);
}

const utilsPath = path.join(__dirname, "../bots/FunLib/utils.ts");
const data = fs.readFileSync(utilsPath, "utf8");
const pattern = /export const DebugMode = (true|false);/;
if (!pattern.test(data)) {
    console.error(`DebugMode declaration not found in ${utilsPath}`);
    process.exit(1);
}
fs.writeFileSync(utilsPath, data.replace(pattern, `export const DebugMode = ${value};`), "utf8");
console.log(`DebugMode set to ${value}`);
