// Render preview PNGs of the Duck Duck Goal mesh set with three.js in headless Chromium.
// v3 scenes (glossy duck, vinyl ball, goal waves) are named v3_* / v2_*; see scene.html.
//   THREE_DIR=/path/to/node_modules/three node render.mjs <out_dir> [scene ...]
// Needs the `playwright` package (global install is fine) and a three.js checkout.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
let playwright;
try { playwright = require('playwright'); } catch { playwright = require('/opt/node22/lib/node_modules/playwright'); }
const threeDir = process.env.THREE_DIR;
if (!threeDir) throw new Error('set THREE_DIR to a three.js package folder');
const meshDir = path.resolve(here, '..', '..', '..', 'assets', 'meshes');
const outDir = process.argv[2] || path.join(here, 'out');
const scenes = process.argv.slice(3).length ? process.argv.slice(3) : ['hero', 'duck_front', 'duck_side', 'duck_back', 'duck_top', 'hats', 'ball', 'goal', 'goal_side', 'stadium'];
fs.mkdirSync(outDir, { recursive: true });

const types = { '.js': 'text/javascript', '.html': 'text/html', '.obj': 'text/plain', '.json': 'application/json', '.png': 'image/png' };
const texDir = path.resolve(here, '..', '..', '..', 'assets', 'textures');
const server = http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  let file;
  if (url.startsWith('/three/')) file = path.join(threeDir, url.slice(7));
  else if (url.startsWith('/meshes/')) file = path.join(meshDir, url.slice(8));
  else if (url.startsWith('/textures/')) file = path.join(texDir, url.slice(10));
  else file = path.join(here, url.slice(1) || 'scene.html');
  fs.readFile(file, (err, data) => {
    if (err) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': types[path.extname(file)] || 'application/octet-stream' });
    res.end(data);
  });
});
await new Promise((r) => server.listen(0, r));
const port = server.address().port;
const browser = await playwright.chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
page.on('console', (m) => { if (m.type() === 'error') console.log('page:', m.text()); });
page.on('pageerror', (e) => console.log('page error:', e.message));
for (const s of scenes) {
  await page.goto(`http://localhost:${port}/scene.html?scene=${s}`);
  await page.waitForFunction('window.done === true', null, { timeout: 120000 });
  const file = path.join(outDir, `${s}.png`);
  await page.locator('canvas').screenshot({ path: file });
  console.log('wrote', file);
}
await browser.close();
server.close();
