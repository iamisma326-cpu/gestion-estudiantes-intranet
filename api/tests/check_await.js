#!/usr/bin/env node
/* Detector de awaits fuera de función async: parsea cada archivo y evalúa
   con node --check; si hay await en contexto no-async, node falla. */
const { execFileSync } = require("child_process");
const fs = require("fs");
const path = require("path");

function walk(dir) {
  let out = [];
  for (const f of fs.readdirSync(dir)) {
    const p = path.join(dir, f);
    if (fs.statSync(p).isDirectory()) out = out.concat(walk(p));
    else if (p.endsWith(".js")) out.push(p);
  }
  return out;
}

const archivos = walk("js");
let errores = 0;
for (const f of archivos) {
  const src = fs.readFileSync(f, "utf8");
  /* envolver en función async global hace válido TODO await — no sirve.
     Truco: node --check valida await solo en módulos; para scripts clÁsicos,
     un await fuera de async es SyntaxError SOLO si no está en top-level.
     Convertimos a módulo temporal: agrega export {} y usa --input-type=module */
  try {
    execFileSync("node", ["--input-type=module", "--check", f], { stdio: "pipe" });
  } catch (e) {
    /* --check no acepta --input-type; usar writeFileSync a temp .mjs */
    try {
      const tmp = `/tmp/chk_${path.basename(f)}.mjs`;
      fs.writeFileSync(tmp, src + "\nexport {};\n");
      execFileSync("node", ["--check", tmp], { stdio: "pipe" });
    } catch (e2) {
      console.log("ERROR", f);
      console.log(String(e2.stderr).split("\n").slice(0, 5).join("\n"));
      errores++;
    }
  }
}
console.log(errores === 0 ? "AWAIT/ASYNC: OK en todos los archivos" : `FALLOS: ${errores}`);
process.exit(errores ? 1 : 0);
