"""Write a self-contained preview.html of the art (open it in any browser)."""
import base64
import io
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from make_placeholders import OTHER
from pixel import PALETTE


def uri(path):
    with open(path, "rb") as f:
        return "data:image/png;base64," + base64.b64encode(f.read()).decode()


def ref_uri(path, width=360):
    im = Image.open(path).convert("RGBA")
    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def main(working, art_root, out_html):
    forms = []
    for n in range(3):
        d = os.path.join(art_root, "forms", f"form{n}")
        with open(os.path.join(d, "form.json")) as f:
            fj = json.load(f)
        sheets = {}
        for piece in ("head", "segment", "tail"):
            for a in fj[piece]["anims"]:
                sheets[f"{piece}_{a}"] = uri(os.path.join(d, f"{piece}_{a}.png"))
        forms.append({"json": fj, "sheets": sheets})
    other = [{"path": p, "w": w, "h": h, "frames": n, "uri": uri(os.path.join(art_root, p))}
             for p, (w, h, n, _, _) in OTHER.items()]
    data = {
        "palette": PALETTE,
        "forms": forms,
        "other": other,
        "ref": ref_uri(os.path.join(working, "duizendpoot-0.png")),
        "shrunk": uri(os.path.join(art_root, "_source", "form0", "ref_shrunk.png")),
    }
    html = TEMPLATE.replace("/*DATA*/null", json.dumps(data))
    with open(out_html, "w", encoding="utf-8", newline="\n") as f:
        f.write(html)
    print("preview:", out_html)


TEMPLATE = r"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<title>Duizendpoot art preview (Phase 1)</title>
<style>
  :root { --bg:#14161a; --card:#1d2026; --line:#2c313a; --ink:#e8ebef; --dim:#9aa3ae; --acc:#bbea44; }
  * { box-sizing:border-box }
  body { margin:0; background:var(--bg); color:var(--ink); font:14px/1.5 "Segoe UI",system-ui,sans-serif; }
  main { max-width:1100px; margin:0 auto; padding:28px 20px 60px; }
  h1 { font-size:22px; margin:0 0 4px } h2 { font-size:16px; margin:0 0 12px; color:var(--acc) }
  p.lead { color:var(--dim); margin:0 0 24px }
  section { background:var(--card); border:1px solid var(--line); border-radius:10px; padding:18px; margin-bottom:18px }
  .row { display:flex; gap:22px; flex-wrap:wrap; align-items:flex-end }
  .cap { color:var(--dim); font-size:12px; margin-top:6px }
  canvas, img.px { image-rendering:pixelated; image-rendering:crisp-edges; display:block }
  .swatches { display:grid; grid-template-columns:repeat(auto-fill,minmax(120px,1fr)); gap:8px }
  .sw { display:flex; gap:8px; align-items:center; font-size:12px }
  .sw i { width:26px; height:26px; border-radius:4px; border:1px solid #0006; flex:none }
  .sw span { color:var(--dim) }
  .stage { border-radius:8px; border:1px solid var(--line); overflow:hidden }
  .controls { display:flex; flex-wrap:wrap; gap:16px; margin-bottom:12px; align-items:center }
  .controls label { color:var(--dim); font-size:13px; display:flex; gap:6px; align-items:center }
  select, input, button { background:#262a31; color:var(--ink); border:1px solid var(--line); border-radius:6px; padding:4px 8px; font:inherit }
  .grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(230px,1fr)); gap:12px }
  .tile { background:#16191e; border:1px solid var(--line); border-radius:8px; padding:10px }
  .tile .name { font:12px Consolas,monospace; margin-bottom:6px }
  .tile .meta { color:var(--dim); font-size:11px; margin-top:6px }
  .tag { font-size:10px; padding:1px 6px; border-radius:9px; margin-left:6px; vertical-align:middle }
  .real { background:#bbea4433; color:var(--acc) } .ph { background:#ffffff14; color:var(--dim) }
  .checker { background-color:#cfd3d8; background-image:linear-gradient(45deg,#b9bec5 25%,transparent 25%,transparent 75%,#b9bec5 75%),linear-gradient(45deg,#b9bec5 25%,transparent 25%,transparent 75%,#b9bec5 75%); background-size:16px 16px; background-position:0 0,8px 8px }
  ul.q { margin:0; padding-left:18px } ul.q li { margin-bottom:6px }
</style></head>
<body><main>
<h1>Duizendpoot · art preview</h1>
<p class="lead">Phase 1: shared palette, form 0 cut from the reference, and placeholder sheets for every animation. Nothing here is in Godot yet.</p>

<section><h2>Live pet</h2>
  <div class="controls">
    <label>Form <select id="form"><option value="0">0 (real art)</option><option value="1">1 (placeholder)</option><option value="2">2 (placeholder)</option></select></label>
    <label>Pitch <select id="pitch"><option value="">from form.json</option><option>4</option><option>5</option></select></label>
    <label>Segments <input id="segs" type="range" min="6" max="21" value="6"><b id="segsv">6</b></label>
    <label>Scale <select id="scale"><option>2</option><option>3</option><option>4</option></select></label>
    <label>Background <select id="bg"><option value="light">light window</option><option value="dark">dark window</option><option value="desk">desktop blue</option><option value="checker">checker</option></select></label>
    <label><input id="walk" type="checkbox" checked> walking</label>
    <label><input id="bob" type="checkbox" checked> bob</label>
  </div>
  <div class="stage" id="stagewrap"><canvas id="stage" width="1060" height="200"></canvas></div>
  <div class="cap" id="petcap"></div>
</section>

<section><h2>Form 0 pieces</h2>
  <div class="row" id="pieces"></div>
  <div class="cap">Shown at 6×. The segment is drawn once in the magenta key colors; code recolors every other segment green / teal. Legs ripple because each segment plays the walk cycle 1 frame behind the one in front.</div>
</section>

<section><h2>Reference → shrunk to the palette</h2>
  <div class="row"><div><img id="ref"><div class="cap">working\duizendpoot-0.png</div></div>
  <div><img class="px" id="shrunk"><div class="cap">shrunk 10× (outline-preserving), shown at 4×. The head is cut from this.</div></div></div>
</section>

<section><h2>Shared palette</h2><div class="swatches" id="pal"></div>
  <div class="cap">26 of 32 colors used. The 3 magenta “key” colors are only for the segment (palette swap). 6 slots left for the home, items and emotes.</div>
</section>

<section><h2>All sheets</h2><div id="sheets"></div></section>

<section><h2>For you to review</h2><ul class="q">
  <li><b>Form 0 look:</b> does the cut head and the rebuilt segment/tail feel like the reference?</li>
  <li><b>Pitch:</b> the spec says 4. Try 5 above: it's closer to the reference's chunky bands, but fully grown form 0 becomes ~212 px instead of ~176 px on screen.</li>
  <li><b>Legs:</b> light orange legs with a dark foot, near leg orange, far leg darker. OK, or do you want them bolder?</li>
  <li><b>Head frame:</b> came out 20×22 (spec guessed 20×20) because of the antennae. Fine to keep.</li>
</ul></section>
</main>
<script>
const D = /*DATA*/null;
const $ = id => document.getElementById(id);
const load = src => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = src; });
const hex = h => [1,3,5].map(i => parseInt(h.slice(i,i+2),16));

function recolor(img, key, set) {
  const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
  const x = c.getContext('2d'); x.drawImage(img, 0, 0);
  const d = x.getImageData(0, 0, c.width, c.height), p = d.data;
  const ks = key.map(hex), ss = set.map(hex);
  for (let i = 0; i < p.length; i += 4) for (let k = 0; k < 3; k++)
    if (p[i]===ks[k][0] && p[i+1]===ks[k][1] && p[i+2]===ks[k][2]) { [p[i],p[i+1],p[i+2]] = ss[k]; break; }
  x.putImageData(d, 0, 0); return c;
}
function scaled(img, s) {
  const c = document.createElement('canvas'); c.width = img.width*s; c.height = img.height*s; c.className = 'px';
  const x = c.getContext('2d'); x.imageSmoothingEnabled = false; x.drawImage(img, 0, 0, c.width, c.height); return c;
}
function frameOf(img, i, fw, fh, s) {
  const c = document.createElement('canvas'); c.width = fw*s; c.height = fh*s; c.className = 'px';
  const x = c.getContext('2d'); x.imageSmoothingEnabled = false; x.drawImage(img, i*fw, 0, fw, fh, 0, 0, fw*s, fh*s); return c;
}
function tile(container, title, img, fw, fh, frames, fps, real, extra) {
  const t = document.createElement('div'); t.className = 'tile';
  t.innerHTML = `<div class="name">${title}<span class="tag ${real?'real':'ph'}">${real?'real art':'placeholder'}</span></div>`;
  const s = Math.max(2, Math.min(6, Math.floor(110 / Math.max(fw, fh))));
  const box = document.createElement('div'); box.className = 'checker'; box.style.display = 'inline-block'; box.style.padding = '6px';
  const cv = document.createElement('canvas'); cv.width = fw*s; cv.height = fh*s; cv.className = 'px';
  box.appendChild(cv); t.appendChild(box);
  const x = cv.getContext('2d'); x.imageSmoothingEnabled = false; let f = 0;
  const draw = () => { x.clearRect(0,0,cv.width,cv.height); x.drawImage(img, f*fw, 0, fw, fh, 0, 0, fw*s, fh*s); };
  draw(); if (frames > 1) setInterval(() => { f = (f+1) % frames; draw(); }, 1000 / (fps || 4));
  if (frames > 1) { const st = scaled(img, Math.max(2, s-2)); st.style.marginTop = '8px'; t.appendChild(st); }
  const m = document.createElement('div'); m.className = 'meta';
  m.textContent = `${fw}×${fh} · ${frames} frame${frames>1?'s':''}${fps?` · ${fps} fps`:''}${extra?` · ${extra}`:''}`;
  t.appendChild(m); container.appendChild(t);
}

(async () => {
  // palette
  for (const [n, h] of D.palette) $('pal').insertAdjacentHTML('beforeend', `<div class="sw"><i style="background:${h}"></i><div>${n}<br><span>${h}</span></div></div>`);
  $('ref').src = D.ref; const sh = await load(D.shrunk); $('shrunk').replaceWith(Object.assign(scaled(sh, 4), {id:'shrunk'}));

  // images per form
  const F = [];
  for (const f of D.forms) {
    const im = {}; for (const [k, u] of Object.entries(f.sheets)) im[k] = await load(u);
    const bp = f.json.band_palettes;
    F.push({ j: f.json, im, segSets: bp.sets.map(s => ({ walk: recolor(im.segment_walk, bp.key, s), idle: recolor(im.segment_idle, bp.key, s) })) });
  }

  // form 0 pieces
  const f0 = F[0], j0 = f0.j, P = $('pieces');
  const piece = (el, cap) => { const d = document.createElement('div'); d.className = 'checker'; d.style.padding = '8px'; d.style.borderRadius = '6px';
    d.appendChild(el); const w = document.createElement('div'); w.appendChild(d); w.insertAdjacentHTML('beforeend', `<div class="cap">${cap}</div>`); P.appendChild(w); };
  piece(scaled(f0.im.head_idle, 6), `head_idle · ${j0.head.frame.join('×')}`);
  piece(scaled(f0.im.segment_idle, 6), 'segment_idle (key colors)');
  piece(scaled(f0.segSets[0].idle, 6), 'recolored: green set');
  piece(scaled(f0.segSets[1].idle, 6), 'recolored: teal set');
  piece(scaled(f0.im.tail_idle, 6), `tail_idle · ${j0.tail.frame.join('×')}`);
  piece(scaled(f0.segSets[0].walk, 6), 'segment_walk · 6 frames');

  // all sheets
  const S = $('sheets');
  F.forEach((f, n) => {
    S.insertAdjacentHTML('beforeend', `<h3 style="margin:14px 0 8px;font-size:14px">art\\forms\\form${n}\\</h3>`);
    const g = document.createElement('div'); g.className = 'grid'; S.appendChild(g);
    for (const piece of ['head','segment','tail']) for (const [a, m] of Object.entries(f.j[piece].anims)) {
      const [fw, fh] = f.j[piece].frame, key = `${piece}_${a}`;
      tile(g, `${key}.png`, f.im[key], fw, fh, m.frames, m.fps, (f.j.real_art||[]).includes(key), m.loop ? 'loop' : '');
    }
  });
  S.insertAdjacentHTML('beforeend', `<h3 style="margin:14px 0 8px;font-size:14px">art\\ (home, items, emotes, ui, fx)</h3>`);
  const g2 = document.createElement('div'); g2.className = 'grid'; S.appendChild(g2);
  for (const o of D.other) tile(g2, o.path, await load(o.uri), o.w, o.h, o.frames, o.frames > 1 ? 6 : 0, false);

  // live pet
  const cv = $('stage'), x = cv.getContext('2d');
  const bgs = { light:'#eef0f3', dark:'#24272d', desk:'#2f6fae' };
  let px = 600, dir = -1, t0 = performance.now();
  $('segs').oninput = () => $('segsv').textContent = $('segs').value;
  $('form').onchange = () => { const f = F[+$('form').value].j; const max = f.base_segments + f.max_grown;
    $('segs').max = max; if (+$('segs').value > max) $('segs').value = max; $('segsv').textContent = $('segs').value; };
  function frame(now) {
    const f = F[+$('form').value], j = f.j, s = +$('scale').value;
    const pitch = +$('pitch').value || j.pitch, n = +$('segs').value, walking = $('walk').checked, bob = $('bob').checked;
    const t = (now - t0) / 1000;
    const bg = $('bg').value; $('stagewrap').className = 'stage' + (bg === 'checker' ? ' checker' : '');
    x.setTransform(1,0,0,1,0,0); x.clearRect(0,0,cv.width,cv.height);
    if (bg !== 'checker') { x.fillStyle = bgs[bg]; x.fillRect(0,0,cv.width,cv.height); }
    x.imageSmoothingEnabled = false;
    const [nx, ny] = j.head.neck, [cxs, cys] = j.segment.center, [sw, sh] = j.segment.frame, [jx, jy] = j.tail.joint;
    const [hw, hh] = j.head.frame, [tw, th] = j.tail.frame;
    const length = nx + (n - 1) * pitch + pitch - jx + tw;
    if (walking) { px += dir * 30 * (1/60) * s; if (px < 20) dir = 1; if (px + length*s > cv.width - 20) dir = -1; }
    const walkFps = j.segment.anims.walk.fps, gf = Math.floor(t * walkFps);
    x.save();
    const baseY = Math.round((cv.height - (ny - cys + sh) * s) / 2);
    if (dir === 1) { x.translate(px + length*s, baseY); x.scale(-1, 1); } else x.translate(px, baseY);
    const put = (img, sx, sy, fw, fh, dx, dy) => x.drawImage(img, sx*fw, 0, fw, fh, dx*s, dy*s, fw*s, fh*s);
    const bobAt = i => bob && walking ? Math.round(Math.sin(t * 6 - i * 0.9) * 0.6) : 0;
    const segX = i => nx + i * pitch - cxs, segY = i => ny - cys + bobAt(i + 1);
    put(f.im.tail_idle, 0, 0, tw, th, nx + (n-1)*pitch + pitch - jx, ny - jy + bobAt(n + 1));
    for (let i = n - 1; i >= 0; i--) {
      const set = f.segSets[i % 2];
      if (walking) put(set.walk, ((gf - i) % 6 + 6) % 6, 0, sw, sh, segX(i), segY(i));
      else put(set.idle, 0, 0, sw, sh, segX(i), segY(i));
    }
    put(f.im.head_idle, 0, 0, hw, hh, 0, bobAt(0));
    x.restore();
    $('petcap').textContent = `form ${j.form} · ${n} segments (${j.base_segments} base + ${Math.max(0, n - j.base_segments)} grown) · pitch ${pitch} · ${length} art px long → ${length*s} px on screen at ${s}×`;
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
})();
</script></body></html>
"""

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
