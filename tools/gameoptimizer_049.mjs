// Project-local launcher for the pinned upstream GameOptimizer.
// Pass explicit options after the command; default project is CityChronicle/src.
import { dirname, resolve, join } from "node:path";
import { fileURLToPath } from "node:url";
import { spawn } from "node:child_process";
const dir=dirname(fileURLToPath(import.meta.url));
const cli=join(dir,"vendor/godotwright-gameoptimizer/bin/gameoptimizer.mjs");
const project=resolve(dir,"../src");
const args=process.argv.slice(2);
const child=spawn(process.execPath,[cli,...args], {
  env:{...process.env,GAMEOPTIMIZER_PROJECT:project},
  stdio:"inherit",shell:false
});
child.on("exit",(code,signal)=>{process.exitCode=code??1});
