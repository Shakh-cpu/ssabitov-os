#!/usr/bin/env python3
# Значки веб-приложений Store: логотип (simple-icons CC0, lobe-icons MIT, vscode-icons MIT)
# на фирменной плитке. Запуск: make_web_icons.py web.tsv ПАПКА_ЗНАЧКОВ ВЫХОДНАЯ_ПАПКА
import re, os, sys, colorsys
tsv, SRC, OUT = sys.argv[1:4]
def src(spec):
    k, n = spec.split(":", 1)
    return {"lobe": f"{SRC}/lobe/{n}.svg", "si": f"{SRC}/si/{n}.svg", "si10": f"{SRC}/si/ms-10.0.0-{n}.svg", "vsi": f"{SRC}/vsi/{n}.svg"}[k]
def shade(hexc, f):
    h = hexc.lstrip('#'); r, g, b = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    hh, l, s = colorsys.rgb_to_hls(r, g, b); l = max(0, min(1, l*f)); r, g, b = colorsys.hls_to_rgb(hh, l, s)
    return '#%02x%02x%02x' % (int(r*255), int(g*255), int(b*255))
for line in open(tsv):
    p = line.rstrip("\n").split("\t")
    if len(p) < 8: continue
    cat, id, name, desc, url, spec, bg, fg = p[:8]
    raw = open(src(spec)).read()
    vb = [float(x) for x in re.search(r'viewBox="([^"]+)"', raw).group(1).replace(',', ' ').split()]
    head = re.search(r'<svg[^>]*>', raw).group(0)
    inner = re.sub(r'^.*?<svg[^>]*>', '', raw, flags=re.S); inner = re.sub(r'</svg>\s*$', '', inner.strip())
    inner = re.sub(r'<title>.*?</title>', '', inner)
    extra = ''
    m = re.search(r'fill-rule="([^"]+)"', head)
    if m: extra += f' fill-rule="{m.group(1)}"'
    if 'fill="currentColor"' in inner: inner = inner.replace('fill="currentColor"', f'fill="{fg if fg != "-" else "#000"}"')
    light = bg.lower() == "#ffffff"
    top = bg if light else shade(bg, 1.18); bot = "#eef0f4" if light else shade(bg, 0.82)
    g = 270; sc = g / max(vb[2], vb[3])
    fillattr = f' fill="{fg}"' if fg != '-' else ''
    tx = 256 - vb[2]*sc/2; ty = 256 - vb[3]*sc/2
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <defs><linearGradient id="tile_bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bot}"/></linearGradient></defs>
  <rect x="38" y="44" width="436" height="440" rx="104" fill="#000" opacity="0.18"/>
  <rect x="32" y="32" width="448" height="448" rx="106" fill="url(#tile_bg)"/>
  <rect x="32.5" y="32.5" width="447" height="447" rx="105.5" fill="none" stroke="{'#00000014' if light else '#ffffff22'}"/>
  <g transform="translate({tx:.2f} {ty:.2f}) scale({sc:.4f}) translate({-vb[0]:.3f} {-vb[1]:.3f})"{fillattr}{extra}>{inner}</g>
</svg>
'''
    open(f"{OUT}/{id}.svg", "w").write(svg)
