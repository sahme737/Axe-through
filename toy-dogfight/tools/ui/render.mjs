// node tools/ui/render.mjs <json folder> <png folder> <node_modules with three and Oswald> [house.jpg fly.jpg]
// FONTS: a folder with Michroma.ttf, Titillium-SemiBold.ttf and Titillium-Bold.ttf
// Lays out and draws the dumps of shoot.luau the way Roblox would: UDim2, UIScale, lists, grids, strokes, gradients and
// real 3D in every ViewportFrame. Prints text that does not fit its box.
import { createRequire } from "module";
import fs from "fs";
import path from "path";
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || "/opt/node-tools/node_modules/playwright");
const [, , IN, OUT, MODS, HOUSE, FLY] = process.argv;
fs.mkdirSync(OUT, { recursive: true });
const b64 = (f, t) => `data:${t};base64,${fs.readFileSync(f).toString("base64")}`;
const face = (family, pkg, w) => `@font-face{font-family:${family};font-weight:${w};src:url(${b64(`${MODS}/@fontsource/${pkg}/files/${pkg}-latin-${w}-normal.woff2`, "font/woff2")})}`;
const ttf = (family, file, w) => `@font-face{font-family:${family};font-weight:${w};src:url(${b64(`${process.env.FONTS}/${file}.ttf`, "font/ttf")})}`;
const three = fs.readFileSync(`${MODS}/three/build/three.module.js`, "utf8").replace(/from '\.\/three\.core\.js'/g, "from 'three-core'");
const core = fs.readFileSync(`${MODS}/three/build/three.core.js`, "utf8");
const mod = (s) => `data:text/javascript;base64,${Buffer.from(s).toString("base64")}`;
const html = `<!doctype html><style>
${face("Oswald", "oswald", 600)}${face("Oswald", "oswald", 700)}${ttf("Titillium", "Titillium-SemiBold", 600)}${ttf("Titillium", "Titillium-Bold", 700)}${ttf("Michroma", "Michroma", 600)}
*{box-sizing:border-box;margin:0}body{overflow:hidden;background:#345}#bg{position:absolute;inset:0;background-size:cover;background-position:center}
.n{position:absolute}.t{position:absolute;inset:0;display:flex;white-space:pre;line-height:1.2}</style>
<div id=bg></div><div id=root></div>
<script type=importmap>{"imports":{"three":"${mod(three)}","three-core":"${mod(core)}"}}</script>
<script type=module>import * as THREE from "three";window.THREE=THREE;window.ready=true</script>`;

function draw(doc) {
	const T = window.THREE, root = document.getElementById("root");
	const issues = [];
	const css = (c, a = 1) => `rgba(${c[0]},${c[1]},${c[2]},${a})`;
	const kid = (n, c) => n.kids.find((k) => k.class === c);
	const isGui = (k) => k.pos !== undefined;
	const weight = { SemiBold: 600, Bold: 700, ExtraBold: 800, Heavy: 900, Regular: 600 };
	const fontOf = (n) => (n.font.includes("Oswald") ? "Oswald" : n.font.includes("Michroma") ? "Michroma" : "Titillium");
	const measure = document.createElement("canvas").getContext("2d");
	// Roblox TextSize is the line height; both fonts are drawn smaller than their em by it
	const EM = { Oswald: 1.12 / 1.482, Titillium: 1.1 / 1.521, Michroma: 1.05 / 1.422 };
	const em = (n, s) => n.px * s * EM[fontOf(n)];
	function width(n, s) {
		measure.font = `${weight[n.weight]} ${em(n, s)}px ${fontOf(n)}`;
		return measure.measureText(n.text).width;
	}
	const renderer = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
	renderer.toneMapping = T.NoToneMapping;
	const geo = { Block: new T.BoxGeometry(1, 1, 1), Ball: new T.SphereGeometry(0.5, 28, 18), Cyl: new T.CylinderGeometry(0.5, 0.5, 1, 32).rotateZ(Math.PI / 2) };
	{
		const g = new T.BufferGeometry(), h = 0.5;
		const v = [[-h, -h, -h], [h, -h, -h], [h, -h, h], [-h, -h, h], [-h, h, h], [h, h, h]];
		const f = [[0, 1, 2], [0, 2, 3], [3, 2, 5], [3, 5, 4], [0, 4, 5], [0, 5, 1], [0, 3, 4], [1, 5, 2]];
		g.setAttribute("position", new T.Float32BufferAttribute(f.flat().flatMap((i) => v[i]), 3));
		g.computeVertexNormals();
		geo.Wedge = g;
	}
	function view(v, w, h) {
		const dpr = 2, scene = new T.Scene();
		renderer.setSize(w * dpr, h * dpr, false);
		scene.add(new T.AmbientLight(new T.Color(...v.amb.map((x) => x / 255)), 2.6));
		const sun = new T.DirectionalLight(new T.Color(...v.light.map((x) => x / 255)), 2.3);
		sun.position.set(-v.dir[0], -v.dir[1], -v.dir[2]);
		scene.add(sun);
		for (const p of v.parts) {
			const color = new T.Color().setRGB(p.k[0] / 255, p.k[1] / 255, p.k[2] / 255, T.SRGBColorSpace);
			const m = p.m === "Neon" ? new T.MeshBasicMaterial({ color }) : new T.MeshPhongMaterial({ color, shininess: 60, specular: new T.Color(0.12 + p.r, 0.12 + p.r, 0.12 + p.r), side: T.DoubleSide });
			if (p.t > 0) { m.transparent = true; m.opacity = 1 - p.t; m.depthWrite = p.t < 0.3; }
			const mesh = new T.Mesh(geo[p.s] || geo.Block, m);
			const c = p.c;
			mesh.matrixAutoUpdate = false;
			mesh.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1).scale(new T.Vector3(...p.z));
			scene.add(mesh);
		}
		const cam = new T.PerspectiveCamera(v.fov, w / h, 0.1, 500), c = v.cf;
		cam.matrixAutoUpdate = false;
		cam.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
		cam.updateMatrixWorld(true);
		renderer.setClearColor(0, 0);
		renderer.render(scene, cam);
		const out = document.createElement("canvas");
		out.width = w * dpr; out.height = h * dpr;
		out.getContext("2d").drawImage(renderer.domElement, 0, 0);
		out.style.cssText = "position:absolute;inset:0;width:100%;height:100%";
		return out;
	}
	// The 3D set behind the menu: Roblox's lamps, shadows and glow, roughly
	function stage(w, W, H) {
		const dpr = 2, scene = new T.Scene();
		const r = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
		r.setSize(W * dpr, H * dpr, false);
		r.shadowMap.enabled = true;
		r.shadowMap.type = T.PCFShadowMap;
		r.toneMapping = T.NoToneMapping;
		const k = Math.pow(2, w.exposure);
		scene.add(new T.AmbientLight(new T.Color().setRGB(...w.amb.map((x) => x / 255), T.SRGBColorSpace), 2.4 * k));
		for (const l of w.lamps) {
			const c = l.c, color = new T.Color().setRGB(l.k[0] / 255, l.k[1] / 255, l.k[2] / 255, T.SRGBColorSpace);
			let lamp;
			if (l.spot) {
				lamp = new T.SpotLight(color, l.b * 0.75 * k, l.r * 1.5, (l.a / 2) * Math.PI / 180 * 1.15, 0.7, 0);
				lamp.target.position.set(c[0] - c[5] * 10, c[1] - c[8] * 10, c[2] - c[11] * 10);
				scene.add(lamp.target);
			} else lamp = new T.PointLight(color, l.b * 0.8 * k, l.r, 0.4);
			lamp.position.set(c[0], c[1], c[2]);
			if (l.shadow && l.spot) { lamp.castShadow = true; lamp.shadow.mapSize.set(2048, 2048); lamp.shadow.bias = -0.003; lamp.shadow.normalBias = 0.6; lamp.shadow.radius = 5; }
			scene.add(lamp);
		}
		// wood: long streaks, as Roblox's Wood does along the longer side
		const cv = document.createElement("canvas"); cv.width = 1024; cv.height = 128;
		const q = cv.getContext("2d"); q.fillStyle = "#c8c8c8"; q.fillRect(0, 0, 1024, 128);
		let dice = 5; const rnd = () => ((dice = (dice * 16807) % 2147483647) / 2147483647);
		for (let i = 0; i < 420; i++) { q.fillStyle = rnd() < 0.6 ? `rgba(40,30,26,${rnd() * 0.3})` : `rgba(255,250,240,${rnd() * 0.25})`; q.fillRect(rnd() * 1024 - 200, rnd() * 128, 150 + rnd() * 600, 0.6 + rnd() * 1.8); }
		const wood = new T.CanvasTexture(cv); wood.wrapS = wood.wrapT = T.RepeatWrapping; wood.repeat.set(3, 1); wood.colorSpace = T.SRGBColorSpace; wood.anisotropy = 8;
		for (const p of w.parts) {
			const color = new T.Color().setRGB(p.k[0] / 255, p.k[1] / 255, p.k[2] / 255, T.SRGBColorSpace);
			const neon = p.m === "Neon";
			const m = neon ? new T.MeshBasicMaterial({ color }) : new T.MeshPhongMaterial({ color, shininess: 50, specular: new T.Color(0.05 + p.r, 0.05 + p.r, 0.05 + p.r), side: T.DoubleSide });
			if (p.m === "Wood" && p.s === "Block") m.map = wood;
			if (p.t > 0) { m.transparent = true; m.opacity = 1 - p.t; m.depthWrite = p.t < 0.3; }
			const mesh = new T.Mesh(geo[p.s] || geo.Block, m), c = p.c;
			mesh.castShadow = !neon && !(p.t > 0.3) && p.z[0] < 60 && p.z[2] < 60; mesh.receiveShadow = !neon;
			mesh.matrixAutoUpdate = false;
			mesh.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1).scale(new T.Vector3(...p.z));
			scene.add(mesh);
		}
		const dot = document.createElement("canvas"); dot.width = dot.height = 64;
		const dg = dot.getContext("2d"), grad = dg.createRadialGradient(32, 32, 0, 32, 32, 32);
		grad.addColorStop(0, "rgba(255,255,255,1)"); grad.addColorStop(0.5, "rgba(255,255,255,0.55)"); grad.addColorStop(1, "rgba(255,255,255,0)");
		dg.fillStyle = grad; dg.fillRect(0, 0, 64, 64);
		const round = new T.CanvasTexture(dot);
		for (const s of Array.isArray(w.soft) ? w.soft : []) { // particles
			const color = new T.Color().setRGB(s.k[0] / 255, s.k[1] / 255, s.k[2] / 255, T.SRGBColorSpace);
			if (!s.glow) color.multiplyScalar(0.3);
			const m = new T.SpriteMaterial({ map: round, color, transparent: true, opacity: (1 - s.t) * (s.glow ? 1 : 0.6), depthWrite: false, blending: s.glow ? T.AdditiveBlending : T.NormalBlending });
			const sp = new T.Sprite(m); sp.position.set(...s.p); sp.scale.set(s.z * 1.6, s.z * 1.6, 1); scene.add(sp);
		}
		const cam = new T.PerspectiveCamera(w.fov, W / H, 0.5, 900), c = w.cf;
		cam.matrixAutoUpdate = false;
		cam.matrix.set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
		cam.updateMatrixWorld(true);
		const out = document.createElement("canvas");
		out.width = W * dpr; out.height = H * dpr;
		const g = out.getContext("2d");
		if (w.dof) { // far things blurred, the rest sharp over them
			cam.near = w.dof[0] + w.dof[1]; cam.updateProjectionMatrix(); r.render(scene, cam);
			g.filter = `blur(${(w.dof[2] * H) / 60}px)`; g.drawImage(r.domElement, 0, 0); g.filter = "none";
			cam.far = cam.near; cam.near = 0.5; cam.updateProjectionMatrix(); r.setClearColor(0, 0); r.clear(); r.render(scene, cam);
			g.drawImage(r.domElement, 0, 0);
			cam.far = 900; cam.updateProjectionMatrix(); r.render(scene, cam);
		} else { r.render(scene, cam); g.drawImage(r.domElement, 0, 0); }
		// bloom: only what is nearly white
		const b = document.createElement("canvas"); b.width = W; b.height = H;
		const bc = b.getContext("2d");
		bc.filter = "contrast(3.2) brightness(0.62)"; bc.drawImage(r.domElement, 0, 0, W, H);
		g.globalCompositeOperation = "screen"; g.globalAlpha = 0.4; g.filter = `blur(${H / 30}px)`; g.drawImage(b, 0, 0, W * dpr, H * dpr);
		out.style.cssText = "position:absolute;inset:0;width:100%;height:100%";
		document.getElementById("bg").replaceChildren(out);
		r.dispose();
	}
	function gradientCss(g, base, baseAlpha) {
		const at = (list, t, mix) => {
			let a = list[0], b = list[list.length - 1];
			for (let i = 0; i < list.length - 1; i++) if (t >= list[i][0] && t <= list[i + 1][0]) { a = list[i]; b = list[i + 1]; break; }
			const k = b[0] === a[0] ? 0 : (t - a[0]) / (b[0] - a[0]);
			return mix(a[1], b[1], k);
		};
		const times = [...new Set([...g.colors, ...g.alphas].map((k) => k[0]))].sort((a, b) => a - b);
		const stops = times.map((t) => {
			const c = at(g.colors, t, (a, b, k) => a.map((x, i) => x + (b[i] - x) * k)).map((x, i) => (x * base[i]) / 255);
			const al = at(g.alphas, t, (a, b, k) => a + (b - a) * k);
			return `${css(c, (1 - al) * baseAlpha)} ${t * 100}%`;
		});
		return `linear-gradient(${g.rot + 90}deg,${stops.join(",")})`;
	}
	function rect(n, px, py, pw, ph, s, forced) {
		const sc = kid(n, "UIScale"), own = sc ? sc.scale : 1, S = s * own;
		let w = forced ? forced[0] : n.size[0] * pw * own + n.size[1] * S, h = forced ? forced[1] : n.size[2] * ph * own + n.size[3] * S;
		if (n.auto === "X" || n.auto === "XY") w = Math.max(w, autoWidth(n, S));
		const cap = kid(n, "UISizeConstraint");
		if (cap) { w = Math.min(w, cap.max[0] * s); h = Math.min(h, cap.max[1] * s); }
		return { w, h, S, x: px + n.pos[0] * pw + n.pos[1] * s - n.anchor[0] * w, y: py + n.pos[2] * ph + n.pos[3] * s - n.anchor[1] * h };
	}
	function autoWidth(n, s) {
		if (n.text !== undefined) return width(n, s);
		const list = kid(n, "UIListLayout"), pad = kid(n, "UIPadding");
		const guis = n.kids.filter(isGui);
		let total = pad ? (pad.pad[0] + pad.pad[2]) * s : 0;
		const ws = guis.map((k) => rect(k, 0, 0, 0, 0, s).w);
		total += list && list.dir === "Horizontal" ? ws.reduce((a, b) => a + b, 0) + list.gap[1] * s * Math.max(0, guis.length - 1) : Math.max(0, ...ws);
		return total;
	}
	function place(n, parent, r, trail) {
		const el = document.createElement("div");
		el.className = "n";
		const S = r.S;
		let style = `left:${r.x}px;top:${r.y}px;width:${r.w}px;height:${r.h}px;`;
		if (n.rot) style += `transform:rotate(${n.rot}deg);`;
		if (n.clip || n.class === "CanvasGroup" || n.class === "ScrollingFrame") style += "overflow:hidden;";
		const corner = kid(n, "UICorner"), grad = kid(n, "UIGradient"), stroke = kid(n, "UIStroke");
		if (corner) style += `border-radius:${Math.min(corner.r[0] * Math.min(r.w, r.h) + corner.r[1] * S, Math.min(r.w, r.h) / 2)}px;`;
		if (n.gt) style += `opacity:${1 - n.gt};`;
		if (n.bgt < 1) style += grad ? `background:${gradientCss(grad, n.bg, 1 - n.bgt)};` : `background:${css(n.bg, 1 - n.bgt)};`;
		if (stroke && n.text === undefined) style += `box-shadow:0 0 0 ${stroke.w * S}px ${css(stroke.color, 1 - stroke.t)};`;
		el.style.cssText = style;
		parent.appendChild(el);
		if (n.image) { const im = document.createElement("img"); im.src = n.image; im.style.cssText = `position:absolute;inset:0;width:100%;height:100%;object-fit:contain;opacity:${1 - n.it}`; el.appendChild(im); }
		if (n.view && r.w > 2 && r.h > 2) el.appendChild(view(n.view, r.w, r.h));
		if (n.text) {
			const t = document.createElement("div");
			t.className = "t";
			const size = em(n, S), ax = { Left: "flex-start", Center: "center", Right: "flex-end" }[n.ax], ay = { Top: "flex-start", Center: "center", Bottom: "flex-end" }[n.ay];
			t.style.cssText = `font:${weight[n.weight]} ${size}px ${fontOf(n)};line-height:${n.px * S}px;color:${css(n.color, 1 - n.tt)};justify-content:${ax};align-items:${ay};text-align:${n.ax.toLowerCase()};` + (n.wrap ? "white-space:pre-wrap;" : "") + (stroke ? `-webkit-text-stroke:${stroke.w * S * 2}px ${css(stroke.color, 1 - stroke.t)};paint-order:stroke fill;` : "");
			const span = document.createElement("span");
			span.textContent = n.text;
			if (n.cut === "AtEnd") span.style.cssText = "overflow:hidden;text-overflow:ellipsis;max-width:100%";
			t.appendChild(span);
			if (grad) {
				// Roblox multiplies the letters by the gradient and leaves the outline alone
				const face = t.cloneNode(true);
				face.style.webkitTextStroke = "0";
				face.firstChild.style.cssText = `background:${gradientCss(grad, n.color, 1 - n.tt)};-webkit-background-clip:text;background-clip:text;color:transparent`;
				el.append(t, face);
			} else el.appendChild(t);
			const need = width(n, S);
			const lines = n.wrap ? Math.ceil((need * 1.06) / r.w) : 1;
			if (n.cut === "AtEnd" ? false : n.wrap ? lines * n.px * S > r.h + 2 : need > r.w + 1) issues.push(`does not fit: "${n.text}" needs ${Math.round(need)} has ${Math.round(r.w)}x${Math.round(r.h)} (${trail})`);
			if (n.px * S < 10) issues.push(`tiny ${(n.px * S).toFixed(1)}px: "${n.text}" (${trail})`);
		}
		if (n.class === "TextButton" && r.w > 2 && (r.h < 43 || r.w < 43) && doc.h < 500) issues.push(`small target ${Math.round(r.w)}x${Math.round(r.h)}: ${n.name} (${trail})`);
		const pad = kid(n, "UIPadding")?.pad || [0, 0, 0, 0], list = kid(n, "UIListLayout"), grid = kid(n, "UIGridLayout");
		let ox = pad[0] * S, oy = pad[1] * S, iw = r.w - (pad[0] + pad[2]) * S, ih = r.h - (pad[1] + pad[3]) * S;
		const guis = n.kids.filter(isGui).map((k, i) => ({ k, i }));
		const placed = new Map();
		if (list || grid) {
			const sorted = [...guis].sort((a, b) => a.k.order - b.k.order || a.i - b.i);
			if (grid) {
				const cw = grid.cell[0] * iw + grid.cell[1] * S, ch = grid.cell[2] * ih + grid.cell[3] * S, gx = grid.gap[1] * S, gy = grid.gap[3] * S;
				const per = Math.max(1, Math.floor((iw + gx + 0.5) / (cw + gx)));
				sorted.forEach(({ k }, i) => placed.set(k, { ...rect(k, 0, 0, iw, ih, S, [cw, ch]), x: ox + (i % per) * (cw + gx), y: oy + Math.floor(i / per) * (ch + gy) }));
			} else {
				const horiz = list.dir === "Horizontal", gap = list.gap[1] * S;
				const rs = sorted.map(({ k }) => rect(k, 0, 0, iw, ih, S));
				const total = rs.reduce((a, q) => a + (horiz ? q.w : q.h), 0) + gap * Math.max(0, rs.length - 1);
				const room = horiz ? iw : ih, main = horiz ? list.ha : list.va, cross = horiz ? list.va : list.ha;
				let at = main === "Center" ? (room - total) / 2 : main === "Right" || main === "Bottom" ? room - total : 0;
				if (n.class !== "ScrollingFrame" && total > room + 2) issues.push(`list overflows ${Math.round(total)} > ${Math.round(room)} (${trail}/${n.name})`);
				sorted.forEach(({ k }, i) => {
					const q = rs[i], free = horiz ? ih - q.h : iw - q.w, c = cross === "Center" ? free / 2 : cross === "Right" || cross === "Bottom" ? free : 0;
					placed.set(k, { ...q, x: ox + (horiz ? at : c), y: oy + (horiz ? c : at) });
					at += (horiz ? q.w : q.h) + gap;
				});
			}
		}
		if (grad && n.class === "CanvasGroup") issues.push(`UIGradient on a CanvasGroup tints everything in it (${trail}/${n.name})`);
		for (const { k } of guis.sort((a, b) => a.k.z - b.k.z || a.i - b.i)) place(k, el, placed.get(k) || rect(k, ox, oy, iw, ih, S), `${trail}/${n.name}`);
		if (grad && n.class === "CanvasGroup") {
			// Roblox multiplies the finished group by the gradient
			const tint = document.createElement("div");
			tint.style.cssText = `position:absolute;inset:0;z-index:9;mix-blend-mode:multiply;background:${gradientCss(grad, [255, 255, 255], 1)}`;
			el.style.isolation = "isolate";
			el.appendChild(tint);
		}
	}
	root.innerHTML = "";
	if (doc.world) stage(doc.world, doc.w, doc.h);
	for (const g of doc.guis) for (const k of g.kids.filter(isGui)) { const [x, y, w, h] = g.rect || [0, 0, doc.w, doc.h]; place(k, root, rect(k, x, y, w, h, 1), g.name); }
	if (doc.notch) root.insertAdjacentHTML("beforeend", `<div style="position:absolute;z-index:99;left:-14px;top:${doc.h / 2 - 85}px;width:44px;height:170px;border-radius:20px;background:#000"></div>`);
	renderer.dispose();
	return [...new Set(issues)];
}

const browser = await chromium.launch({ args: ["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
for (const file of fs.readdirSync(IN).filter((f) => f.endsWith(".json")).sort()) {
	// an empty Lua table is written as {}
	const doc = JSON.parse(fs.readFileSync(path.join(IN, file)), (k, v) => ((k === "kids" || k === "parts" || k === "guis") && !Array.isArray(v) ? [] : k === "image" ? b64(v, "image/png") : v));
	const page = await browser.newPage({ viewport: { width: doc.w, height: doc.h }, deviceScaleFactor: doc.h < 500 ? 2 : 1 });
	page.on("pageerror", (e) => console.log("page error", e.message));
	await page.setContent(html);
	await page.waitForFunction(() => window.ready);
	const bg = doc.bg === "house" ? HOUSE : FLY;
	if (bg) await page.evaluate((u) => (document.getElementById("bg").style.backgroundImage = `url(${u})`), b64(bg, "image/jpeg"));
	await page.evaluate(() => Promise.all(["600 20px Oswald", "700 20px Oswald", "600 20px Titillium", "700 20px Titillium", "600 20px Michroma"].map((f) => document.fonts.load(f))));
	const issues = await page.evaluate(draw, doc);
	await page.evaluate(() => Promise.all([...document.images].map((i) => i.decode())));
	await page.screenshot({ path: path.join(OUT, file.replace(".json", ".png")) });
	console.log(file, issues.length ? "\n  " + issues.join("\n  ") : "ok");
	await page.close();
}
await browser.close();
