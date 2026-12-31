// node tools/story/shots.mjs <story.json> <out folder> <node_modules with three> [WxH] [only 1,2,..] [plain]
// Fast pictures (about a second each) of a cutscene written by tools/harness/dump_story.luau, one per moment: shapes, light, shadows, beams, depth of
// field, colours, words. GAIN=10: lamps as strong as in Studio (docs/TECH.md). For judging angles and light; tools/blender/render_story.py makes the fine ones.
import { createRequire } from "module";
import fs from "fs";
import path from "path";
const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT || "/opt/node-tools/node_modules/playwright");
const [, , IN, OUT, MODS, SIZE = "866x400", ONLY = "", PLAIN = ""] = process.argv;
const [W, H] = SIZE.split("x").map(Number);
fs.mkdirSync(OUT, { recursive: true });
const mod = (s) => `data:text/javascript;base64,${Buffer.from(s).toString("base64")}`;
const three = fs.readFileSync(`${MODS}/three/build/three.module.js`, "utf8").replace(/from '\.\/three\.core\.js'/g, "from 'three-core'");
const core = fs.readFileSync(`${MODS}/three/build/three.core.js`, "utf8");
const html = `<!doctype html><style>*{margin:0}body{overflow:hidden;background:#000}canvas{position:absolute;inset:0}#w{position:absolute;left:0;right:0;bottom:2.8%;text-align:center;font:700 ${H * 0.075}px "DejaVu Sans Condensed",sans-serif;color:#fff;-webkit-text-stroke:${H * 0.014}px #140e12;paint-order:stroke fill}#w span{display:inline-block;padding:.05em .45em .12em;border-radius:.2em;background:#140e12b3}#w small{display:block;font-size:68%;color:#ffc45a}</style><div id=c></div><div id=w></div>
<script type=importmap>{"imports":{"three":"${mod(three)}","three-core":"${mod(core)}"}}</script><script type=module>import * as THREE from "three";window.THREE=THREE;window.ready=true</script>`;

function setup([W, H, fast, soft, gain]) {
	const T = window.THREE, S = (window.S = { fast, gain }), taps = fast ? 40 : 72; // fast: for videos
	const r = (S.r = new T.WebGLRenderer({ antialias: false, preserveDrawingBuffer: true }));
	r.setSize(W, H); r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap; r.toneMapping = T.NoToneMapping; r.outputColorSpace = T.LinearSRGBColorSpace;
	document.getElementById("c").appendChild(r.domElement);
	const wedge = new T.BufferGeometry(), v = [[-.5,-.5,-.5],[.5,-.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]], P = [];
	for (const f of [[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,4,5],[0,5,1],[0,2,4],[1,5,3]]) for (const i of f) P.push(...v[i]);
	wedge.setAttribute("position", new T.Float32BufferAttribute(P, 3)); wedge.computeVertexNormals();
	const cyl = new T.CylinderGeometry(.5, .5, 1, 28); cyl.rotateZ(Math.PI / 2);
	const ball = new T.SphereGeometry(.5, 26, 16);
	S.geo = {}; for (const [k, g] of Object.entries(soft)) { const q = new T.BufferGeometry(); q.setAttribute("position", new T.Float32BufferAttribute(g.p, 3)); q.setAttribute("normal", new T.Float32BufferAttribute(g.n, 3)); q.setIndex(g.i); S.geo[k] = q; }
	S.skin = {}; S.baked = async (list) => { // finished meshes with pictures: tools/blender/furniture
		for (const [k, g] of Object.entries(list.geo)) { const q = new T.BufferGeometry(); q.setAttribute("position", new T.Float32BufferAttribute(g.p, 3)); q.setAttribute("normal", new T.Float32BufferAttribute(g.n, 3)); q.setAttribute("uv", new T.Float32BufferAttribute(g.u, 2)); S.geo[k] = q; }
		for (const [k, maps] of Object.entries(list.skin)) { const t = {}; for (const [m, u] of Object.entries(maps)) { t[m] = await new T.TextureLoader().loadAsync(u); t[m].anisotropy = 8; if (m === "Color") t[m].colorSpace = T.SRGBColorSpace; } S.skin[k] = t; }
	};
	Object.assign(S.geo, { Block: new T.BoxGeometry(1, 1, 1), Cylinder: cyl, Ball: ball, Egg: ball, Wedge: wedge });
	const lin = (c) => new T.Color().setRGB(c[0], c[1], c[2], T.SRGBColorSpace);
	S.lin = lin;
	const grain = (kind) => (m) => {
		m.onBeforeCompile = (s) => {
			s.vertexShader = s.vertexShader.replace("#include <common>", "#include <common>\nvarying vec3 vP;").replace("#include <begin_vertex>", "#include <begin_vertex>\nvec3 sc=vec3(length(instanceMatrix[0].xyz),length(instanceMatrix[1].xyz),length(instanceMatrix[2].xyz)); vP=position*sc; if(sc.y>sc.x&&sc.y>sc.z)vP=vP.yxz; else if(sc.z>sc.x)vP=vP.zyx; vP+=instanceMatrix[3].xyz*.37;");
			s.fragmentShader = s.fragmentShader.replace("#include <common>", `#include <common>\nvarying vec3 vP;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}`)
				.replace("#include <color_fragment>", "#include <color_fragment>\n{float g=" + ({ Wood: "n3(vP*vec3(.35,4.,4.))*.6+n3(vP*vec3(.8,11.,11.))*.4;diffuseColor.rgb*=.72+.5*g", cloth: "n3(vP*7.);diffuseColor.rgb*=.86+.24*g", stone: "n3(vP*1.3)*.6+n3(vP*4.)*.4;diffuseColor.rgb*=.86+.24*g", Marble: "abs(n3(vP*.5)+.5*n3(vP*1.3)-.75);diffuseColor.rgb*=.72+.28*smoothstep(0.,.12,g)" })[kind] + ";}");
		}; m.customProgramCacheKey = () => kind; return m;
	};
	S.mat = (n, neon, clear) => {
		if (neon) return new T.MeshBasicMaterial({ transparent: clear });
		const metal = n === "Metal" || n === "Foil" || n === "DiamondPlate";
		const m = new T.MeshStandardMaterial({ roughness: metal ? .32 : ({ SmoothPlastic: .38, Leather: .42, Marble: .2, Wood: .5, Glass: .06, Plaster: .95, Fabric: 1, Carpet: 1 })[n] ?? .85, metalness: metal ? .75 : 0, transparent: clear, depthWrite: !clear });
		const k = n.startsWith("Wood") ? "Wood" : n === "Fabric" || n === "Carpet" ? "cloth" : n === "Marble" ? "Marble" : ["Plaster", "Sand", "Slate", "Brick", "Grass", "LeafyGrass", "Cardboard", "Leather", "Concrete", "Limestone"].includes(n) ? "stone" : null;
		return k ? grain(k)(m) : m;
	};
	S.add = (scene, parts) => {
		const groups = new Map();
		for (const p of parts) {
			if (p.t >= .98) continue;
			const neon = p.m === "Neon", clear = p.t > .02 ? Math.round(p.t * 20) / 20 : 0, cast = p.h && p.t < .25;
			const key = [p.s, p.m, clear, cast].join();
			if (!groups.has(key)) groups.set(key, { p, neon, clear, cast, list: [] });
			groups.get(key).list.push(p);
		}
		for (const { p, neon, clear, cast, list } of groups.values()) {
			const skin = S.skin[p.s.split("_")[0]], own = skin && !/_(Plain|Canopy|Eye)$/.test(p.s), m = own ? new T.MeshStandardMaterial({ map: skin.Color, normalMap: skin.Normal || null, roughnessMap: skin.Roughness, metalnessMap: skin.Metalness || null, roughness: 1, metalness: skin.Metalness ? 1 : 0 }) : S.mat(p.m, neon, clear > 0); if (clear) { m.opacity = 1 - clear; } if (own) m.onBeforeCompile = (h) => { h.fragmentShader = h.fragmentShader.replace("#include <map_fragment>", "").replace("#include <color_fragment>", "vec4 pic = texture2D(map, vMapUv); diffuseColor.rgb = mix(vColor.rgb, pic.rgb, pic.a);"); }; // Overlay: the part's colour where the picture is clear
			const mesh = new T.InstancedMesh(S.geo[p.s] || S.geo.Block, m, list.length), M = new T.Matrix4();
			list.forEach((q, i) => {
				const c = q.c, z = q.z; M.set(c[3] * z[0], c[4] * z[1], c[5] * z[2], c[0], c[6] * z[0], c[7] * z[1], c[8] * z[2], c[1], c[9] * z[0], c[10] * z[1], c[11] * z[2], c[2], 0, 0, 0, 1);
				mesh.setMatrixAt(i, M); const k = lin(q.k); if (neon) k.multiplyScalar(1.5); mesh.setColorAt(i, k);
			});
			mesh.castShadow = cast; mesh.receiveShadow = !neon; mesh.frustumCulled = false; if (clear) mesh.renderOrder = 2; scene.add(mesh);
		}
	};
	S.lights = (scene, list) => {
		for (const l of list) {
			if (l.b <= 0) continue;
			const spot = l.kind === "SpotLight", d = spot ? new T.SpotLight() : new T.PointLight();
			d.color = lin(l.k); d.distance = l.range; d.decay = 1; d.intensity = l.b * (spot ? 9 : 5) * S.gain; d.position.set(l.c[0], l.c[1], l.c[2]);
			if (spot) { d.angle = Math.min(l.angle / 2 * Math.PI / 180, 1.5); d.penumbra = .5; d.target.position.set(l.c[0] - l.c[5], l.c[1] - l.c[8], l.c[2] - l.c[11]); scene.add(d.target); d.castShadow = !!l.shadows; d.shadow.mapSize.set(512, 512); d.shadow.bias = -.002; d.shadow.camera.near = .5; }
			scene.add(d);
		}
	};
	const target = (S.rt = new T.WebGLRenderTarget(W, H, { type: T.HalfFloatType, samples: 4 })); target.depthTexture = new T.DepthTexture(W, H, T.FloatType);
	const quad = new T.Mesh(new T.PlaneGeometry(2, 2)); const qs = new T.Scene(); qs.add(quad); const qc = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1);
	const mk = () => new T.WebGLRenderTarget(W, H, { type: T.HalfFloatType });
	S.a = mk(); S.b = mk(); S.c = mk();
	const V = "varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}";
	S.dof = new T.ShaderMaterial({ uniforms: { t: { value: null }, d: { value: null }, n: { value: 0 }, f: { value: 0 }, focus: { value: 10 }, soft: { value: 1e6 }, px: { value: new T.Vector2(1 / W, 1 / H) }, big: { value: H / 46 } }, vertexShader: V, fragmentShader: `varying vec2 u;uniform sampler2D t,d;uniform float n,f,focus,soft,big;uniform vec2 px;
float z(vec2 p){float k=texture2D(d,p).x*2.-1.;return 2.*n*f/(f+n-k*(f-n));}float coc(float q){return clamp((abs(q-focus)-focus*.18)/soft,0.,1.)*big;}
void main(){float me=z(u),mc=coc(me);vec3 s=texture2D(t,u).rgb;float w=1.;for(int i=1;i<${taps};i++){float r=sqrt(float(i)/${taps}.)*big,a=float(i)*2.39996;vec2 p=u+vec2(cos(a),sin(a))*r*px;float q=z(p),c=coc(q);if(q>me)c=min(c,mc);float k=smoothstep(r-1.,r+1.,c);s+=min(texture2D(t,p).rgb,vec3(4.))*k;w+=k;}gl_FragColor=vec4(s/w,1.);}` });
	S.blur = new T.ShaderMaterial({ uniforms: { t: { value: null }, dir: { value: new T.Vector2() }, cut: { value: 0 } }, vertexShader: V, fragmentShader: `varying vec2 u;uniform sampler2D t;uniform vec2 dir;uniform float cut;void main(){vec3 s=vec3(0.);float w=0.;for(int i=-14;i<=14;i++){float k=exp(-float(i*i)/70.);s+=max(texture2D(t,u+dir*float(i)).rgb-cut,0.)*k;w+=k;}gl_FragColor=vec4(s/w,1.);}` });
	S.grade = new T.ShaderMaterial({ uniforms: { t: { value: null }, g: { value: null }, ex: { value: 1 }, tint: { value: new T.Color() }, con: { value: 0 }, sat: { value: 0 }, bl: { value: 0 } }, vertexShader: V, fragmentShader: `varying vec2 u;uniform sampler2D t,g;uniform float ex,con,sat,bl;uniform vec3 tint;void main(){vec3 x=(texture2D(t,u).rgb+texture2D(g,u).rgb*bl)*ex;
x=mix(x,.7+.3*(1.-exp(-(x-.7)/.45)),step(.7,x));x=pow(clamp(x,0.,1.),vec3(1./2.2))*tint;x=(x-.5)*(1.+con)+.5;float l=dot(x,vec3(.3,.59,.11));x=l+(x-l)*(1.+sat);vec2 q=u*2.-1.;x*=1.-.32*clamp((dot(q,q)-.6)/1.4,0.,1.);gl_FragColor=vec4(x,1.);}` });
	S.pass = (m, to) => { quad.material = m; r.setRenderTarget(to); r.render(qs, qc); };
	const env = new T.PMREMGenerator(r), es = new T.Scene(); es.background = new T.Color(.35, .3, .28); es.add(new T.Mesh(new T.BoxGeometry(3, 3, 3).translate(0, 4, -4), new T.MeshBasicMaterial({ color: new T.Color(6, 4.4, 2.8) }))); S.env = env.fromScene(es, .1).texture;
}
function shoot([f, parts, lights, house, W, H, plain]) {
	const T = window.THREE, S = window.S, r = S.r, scene = new T.Scene(), lin = S.lin;
	S.add(scene, parts); if (house) { S.house = new T.Group(); S.add(S.house, house); } if (S.house) scene.add(S.house); S.lights(scene, lights);
	scene.environment = S.env; scene.environmentIntensity = .16;
	scene.background = lin([.5, .55, .66]);
	const amb = new T.AmbientLight(lin(f.ambient), Math.PI); scene.add(amb);
	const eye = new T.Vector3(...f.eye), at = new T.Vector3(...f.at);
	const sun = new T.DirectionalLight(f.sun[1] < .6 ? new T.Color(1, .82, .62) : new T.Color(1, .95, .88), f.bright), mid = eye.clone().lerp(at, Math.min(1, 22 / eye.distanceTo(at)));
	sun.target.position.copy(mid); sun.position.copy(mid).addScaledVector(new T.Vector3(...f.sun), 260); sun.castShadow = true; sun.shadow.mapSize.set(S.fast ? 2048 : 4096, S.fast ? 2048 : 4096); sun.shadow.bias = -.0008; sun.shadow.normalBias = .04;
	Object.assign(sun.shadow.camera, { left: -60, right: 60, top: 60, bottom: -60, near: 1, far: 420 }); scene.add(sun, sun.target);
	for (const s of f.skies) {
		const c = s.c, hw = s.z[0] / 2, hh = s.z[1] / 2, hd = s.z[2] / 2 + .3, P = [], C = [], I = [];
		s.k.forEach(([t, k], i) => { for (const x of [-hw, hw]) { const y = hh - t * 2 * hh; P.push(c[0] + c[3] * x + c[4] * y + c[5] * hd, c[1] + c[6] * x + c[7] * y + c[8] * hd, c[2] + c[9] * x + c[10] * y + c[11] * hd); const q = lin(k); C.push(q.r, q.g, q.b); } if (i) { const a = i * 2 - 2; I.push(a, a + 2, a + 1, a + 1, a + 2, a + 3); } });
		const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(P, 3)); g.setAttribute("color", new T.Float32BufferAttribute(C, 3)); g.setIndex(I); scene.add(new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, side: 2 })));
	}
	for (const s of f.signs) { // SurfaceGui on the back face: words that fill s of it
		const w = s.z[0] * s.s[0], h = s.z[1] * s.s[1], cv = document.createElement("canvas"), x = cv.getContext("2d"); cv.width = 1024; cv.height = Math.round(1024 * h / w);
		let lines = [s.t], size = 0; const fit = (l) => { x.font = "700 100px 'DejaVu Sans Mono',monospace"; return Math.min(cv.height / l.length / 1.15, 100 * 1000 / Math.max(...l.map((q) => x.measureText(q).width))); };
		for (let n = 1; n <= s.t.split(" ").length; n++) { const q = s.t.split(" "), l = []; for (let i = 0; i < n; i++) l.push(q.slice(Math.ceil(i * q.length / n), Math.ceil((i + 1) * q.length / n)).join(" ")); if (fit(l) > size) { size = fit(l); lines = l; } }
		x.font = `700 ${size}px 'DejaVu Sans Mono',monospace`; x.textAlign = "center"; x.textBaseline = "middle"; x.fillStyle = `rgb(${s.k.map((v) => Math.round(v * 255)).join()})`; lines.forEach((l, i) => x.fillText(l, 512, cv.height / 2 + (i - (lines.length - 1) / 2) * size * 1.15));
		const tex = new T.CanvasTexture(cv); tex.colorSpace = T.SRGBColorSpace; tex.anisotropy = 8;
		const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshLambertMaterial({ map: tex, transparent: true })), c = s.c, d = s.z[2] / 2 + .03;
		m.matrixAutoUpdate = false; m.matrix.set(c[3], c[4], c[5], c[0] + c[5] * d, c[6], c[7], c[8], c[1] + c[8] * d, c[9], c[10], c[11], c[2] + c[11] * d, 0, 0, 0, 1); scene.add(m);
	}
	for (const s of f.sheets) { // Pen.sheet: soft spots and rings on one face of a part
		const n = 512, cv = document.createElement("canvas"), x = cv.getContext("2d"); cv.width = cv.height = n;
		const css = (k, a) => `rgba(${k.map((v) => Math.round(v * 255)).join()},${a})`;
		for (const [px, py, w, a, k, ring] of s.s) {
			if (a > 0) { x.fillStyle = css(k, a); x.beginPath(); x.arc(px * n, py * n, w * n / 2, 0, 7); x.fill(); }
			if (ring && ring[1] > 0) { x.strokeStyle = css(ring[2], ring[1]); x.lineWidth = ring[0] * n; x.beginPath(); x.arc(px * n, py * n, (w + ring[0]) * n / 2, 0, 7); x.stroke(); }
		}
		const tex = new T.CanvasTexture(cv), c = s.c, z = s.z, top = s.f === "Top", sg = s.f === "Left" ? -1 : 1; tex.colorSpace = T.SRGBColorSpace; tex.anisotropy = 8;
		const m = new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshLambertMaterial({ map: tex, emissiveMap: tex, emissive: new T.Color(1, 1, 1), emissiveIntensity: (1 - s.l) * .5, transparent: true, depthWrite: false })), X = [c[3], c[6], c[9]], Y = [c[4], c[7], c[10]], Z = [c[5], c[8], c[11]];
		const [r, u, o, w, h, d] = top ? [X, Z.map((v) => -v), Y, z[0], z[2], z[1]] : [Z.map((v) => -v * sg), Y, X.map((v) => v * sg), z[2], z[1], z[0]];
		m.matrixAutoUpdate = false; m.matrix.set(r[0] * w, u[0] * h, o[0], c[0] + o[0] * d / 2, r[1] * w, u[1] * h, o[1], c[1] + o[1] * d / 2, r[2] * w, u[2] * h, o[2], c[2] + o[2] * d / 2, 0, 0, 0, 1);
		m.receiveShadow = true; m.renderOrder = 1; scene.add(m);
	}
	for (const b of f.beams) {
		const a = new T.Vector3(...b.a), e = new T.Vector3(...b.b), side = e.clone().sub(a).cross(eye.clone().sub(a.clone().lerp(e, .5))).normalize(), P = [], C = [], I = [], Q = [], col = lin(b.k);
		for (let j = 0; j <= 12; j++) { const k = j / 12; let i = 1; while (i < b.t.length - 1 && b.t[i][0] < k) i++; const [t0, v0] = b.t[i - 1], [t1, v1] = b.t[i], v = v0 + (v1 - v0) * (k - t0) / (t1 - t0), w = (b.w[0] + (b.w[1] - b.w[0]) * k) / 2, m = a.clone().lerp(e, k); for (const s of [-w, w]) { const q = m.clone().addScaledVector(side, s), z = (1 - v) * b.b0; P.push(q.x, q.y, q.z); C.push(col.r * z, col.g * z, col.b * z); Q.push(k * 2 - 1, Math.sign(s)); } if (j) { const n = j * 2 - 2; I.push(n, n + 2, n + 1, n + 1, n + 2, n + 3); } }
		const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(P, 3)); g.setAttribute("color", new T.Float32BufferAttribute(C, 3)); g.setIndex(I); g.setAttribute("q", new T.Float32BufferAttribute(Q, 2)); const m = new T.Mesh(g, b.soft ? new T.ShaderMaterial({ side: 2, transparent: true, blending: T.AdditiveBlending, depthWrite: false, // wears the picture of tools/blender/shaft.py
			vertexShader: "attribute vec2 q;attribute vec3 color;varying vec2 u;varying vec3 c;void main(){u=q;c=color;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}", fragmentShader: "varying vec2 u;varying vec3 c;void main(){vec2 f=max(1.-u*u,0.);f*=f;gl_FragColor=vec4(c*f.x*f.y,1.);}" }) : new T.MeshBasicMaterial({ vertexColors: true, side: 2, transparent: true, blending: T.AdditiveBlending, depthWrite: false })); m.renderOrder = 3; scene.add(m);
	}
	if (f.mist.length) { // particles: soft puffs that face the lens; glow 1 adds its light, 0 covers
		const n = new T.Vector3(...f.eye), list = f.mist.map((p) => [p, n.distanceTo(new T.Vector3(p[0], p[1], p[2]))]).sort((a, b) => b[1] - a[1]), P = [], U = [], C = [], K = [];
		const fw = at.clone().sub(eye).normalize(), rt = fw.clone().cross(new T.Vector3(0, 1, 0)).normalize(), up = rt.clone().cross(fw);
		for (const [p] of list) for (const [x, y] of [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]) {
			const a = x * p[3] / 2, b = y * p[4] / 2, c = Math.cos(p[5]), s = Math.sin(p[5]), X = a * c - b * s, Y = a * s + b * c, l = lin([p[6], p[7], p[8]]);
			P.push(p[0] + rt.x * X + up.x * Y, p[1] + rt.y * X + up.y * Y, p[2] + rt.z * X + up.z * Y); U.push(x, y, p[12]); C.push(l.r, l.g, l.b, p[9]); K.push(p[10], p[11]);
		}
		const g = new T.BufferGeometry(); g.setAttribute("position", new T.Float32BufferAttribute(P, 3)); g.setAttribute("q", new T.Float32BufferAttribute(U, 3)); g.setAttribute("c", new T.Float32BufferAttribute(C, 4)); g.setAttribute("k", new T.Float32BufferAttribute(K, 2));
		const amb = lin(f.ambient), m = new T.Mesh(g, new T.ShaderMaterial({ transparent: true, depthWrite: false, side: 2, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor, uniforms: { amb: { value: new T.Vector3(amb.r, amb.g, amb.b).multiplyScalar(1.6).addScalar(.25) } },
			vertexShader: "attribute vec3 q;attribute vec4 c;attribute vec2 k;varying vec3 u;varying vec4 v;varying vec2 w;void main(){u=q;v=c;w=k;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}",
			fragmentShader: `varying vec3 u;varying vec4 v;varying vec2 w;uniform vec3 amb;float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);}float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void main(){float r=length(u.xy),a;if(w.y>.5)a=exp(-r*r*9.);else{float q=n(u.xy*1.7+u.z*9.)*.6+n(u.xy*3.9+u.z*5.)*.4;a=smoothstep(1.,.15,r+(q-.5)*.7)*(.55+.45*q);}a*=v.a;vec3 c=v.rgb*mix(amb,vec3(1.5),w.x);gl_FragColor=vec4(c*a,a*(1.-w.x));}` }));
		m.renderOrder = 4; m.frustumCulled = false; scene.add(m);
	}
	const cam = new T.PerspectiveCamera(f.fov, W / H, .3, 2500); cam.position.copy(eye); cam.lookAt(at); if (f.roll) cam.rotateZ(f.roll * Math.PI / 180); cam.updateMatrixWorld();
	r.setRenderTarget(S.rt); r.clear(); r.render(scene, cam);
	const U = S.dof.uniforms; U.t.value = S.rt.texture; U.d.value = S.rt.depthTexture; U.n.value = cam.near; U.f.value = cam.far; U.focus.value = f.blur ? f.blur[0] : 10; U.soft.value = f.blur ? f.blur[1] : 1e9; S.pass(S.dof, S.a);
	const B = S.blur.uniforms; B.t.value = S.a.texture; B.cut.value = .9; B.dir.value.set(1.4 / W, 0); S.pass(S.blur, S.b); B.t.value = S.b.texture; B.cut.value = 0; B.dir.value.set(0, 1.4 / H); S.pass(S.blur, S.c);
	const G = S.grade.uniforms; G.t.value = S.a.texture; G.g.value = S.c.texture; G.ex.value = 2 ** f.exposure; G.tint.value.setRGB(...f.tint); G.con.value = f.contrast; G.sat.value = f.saturation; G.bl.value = f.bloom * 1.4; S.pass(S.grade, null);
	const w = document.getElementById("w"); w.innerHTML = ""; if (f.words && !plain) { const b = document.createElement("span"); if (f.words[1]) { const s = document.createElement("small"); s.textContent = f.words[1]; b.append(s); } b.append(f.words[0]); w.append(b); }
	w.style.cssText = ""; if (f.title) { w.innerHTML = f.title.map((q, i) => `<div style="font-size:${i ? 210 : 90}%;-webkit-text-stroke:0;letter-spacing:.42em;margin-right:-.42em;color:${i ? "#fff" : "#ff8a3c"}">${q}</div>`).join(""); w.style.cssText = "background:#000;bottom:0;top:0;display:flex;flex-direction:column;justify-content:center;gap:.3em"; }
	if (S.house) scene.remove(S.house);
	scene.traverse((o) => { if (o.material?.map?.isCanvasTexture) o.material.map.dispose(); if (o.isInstancedMesh) { o.dispose(); o.material.dispose(); } else if (o.isMesh) { o.geometry.dispose(); o.material.dispose(); } if (o.isLight && o.shadow) o.shadow.dispose?.(); });
}
const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
const page = await browser.newPage({ viewport: { width: W, height: H } }); page.on("console", (m) => m.type() === "error" && console.log(m.text().slice(0, 400))); page.on("pageerror", (e) => console.log(e.message));
await page.setContent(html); await page.waitForFunction("window.ready"); await page.evaluate(setup, [W, H, !!process.env.JPG, JSON.parse(fs.readFileSync(new URL("../blender/soft/soft.json", import.meta.url))), Number(process.env.GAIN || 1)]);
const frames = JSON.parse(fs.readFileSync(IN)), only = ONLY.split(",").filter((x) => x && x !== "-").map(Number), hf = IN + ".house.json", house = fs.existsSync(hf) ? JSON.parse(fs.readFileSync(hf)) : null;
let sent = false; const known = new Set(), books = {};
for (const [i, f] of frames.entries()) {
	if (only.length && !only.includes(i + 1)) continue;
	const png = path.join(OUT, f.name + (process.env.JPG ? ".jpg" : ".png"));
	if (fs.existsSync(png) && fs.statSync(png).mtimeMs > fs.statSync(IN).mtimeMs) continue; // it broke off half way: go on from there
	for (const key of ['beams', 'skies', 'signs', 'sheets', 'mist']) if (!Array.isArray(f[key])) f[key] = []; // an empty table of Lua's
	const { parts, lights } = JSON.parse(fs.readFileSync(f.file));
	const missing = [...new Set([...parts, ...(house && !sent ? house.parts : [])].map((p) => p.s))].filter((s) => s.includes("_") && !s.startsWith("soft_") && !known.has(s)); // from build/furniture, or $BAKED
	if (missing.length) {
		const list = { geo: {}, skin: {} }, dirs = (process.env.BAKED || new URL("../../build/furniture", import.meta.url).pathname).split(":");
		for (const k of missing) { known.add(k); const g = k.split("_")[0]; for (const d of dirs) { const f = `${d}/${g}.json`; if (!fs.existsSync(f)) continue; list.geo[k] = (books[f] ??= JSON.parse(fs.readFileSync(f)))[k]; if (!list.geo[k]) { delete list.geo[k]; continue; } if (!known.has(g)) { known.add(g); list.skin[g] = {}; for (const m of ["Color", "Normal", "Roughness", "Metalness"]) if (fs.existsSync(`${d}/${g}_${m}.png`)) list.skin[g][m] = "data:image/png;base64," + fs.readFileSync(`${d}/${g}_${m}.png`).toString("base64"); } } }
		for (const g of new Set(Object.keys(list.geo).map((k) => k.split("_")[0]))) await page.evaluate((l) => window.S.baked(l), { geo: Object.fromEntries(Object.entries(list.geo).filter(([k]) => k.startsWith(g + "_"))), skin: list.skin[g] ? { [g]: list.skin[g] } : {} }); // one set at a time: all at once is too much for the page
	}
	const near = house && !sent && house.parts.filter((p) => Math.max(...p.z) > .5);
	sent = true;
	await page.evaluate(shoot, [f, parts, lights, near, W, H, PLAIN === "plain"]);
	await page.screenshot(process.env.JPG ? { path: png, type: "jpeg", quality: 95 } : { path: png });
}
await browser.close();
