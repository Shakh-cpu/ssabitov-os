#!/usr/bin/env python3
# Собирает catalog.js для Ssabitov Store из cat2.tsv (pacman/flatpak), web.tsv (веб-приложения) и fh.txt
import json, sys, os
D = os.path.dirname(os.path.abspath(__file__))
fh = dict(l.split() for l in open(f"{D}/fh.txt") if l.strip())
# программы «dl» (скачиваются с сайта разработчика, см. overlay/.../store/dl.tsv)
DLFP = {"fjord": "org.unmojang.FjordLauncher"}            # установлены как Flatpak — запускаем через flatpak run
DLRUN = {"waydroid": ["ssabitov-android", "start"],
         "cs2": ["flatpak", "run", "com.valvesoftware.Steam", "steam://rungameid/730"],   # если игры ещё нет — Steam сам предложит её скачать
         "cs16": ["flatpak", "run", "com.valvesoftware.Steam", "steam://rungameid/10"]}
DLSTEAM = {"cs2", "cs16"}        # запуск не через ярлык
apps, seen = [], set()
for l in open(f"{D}/web.tsv"):
    p = l.rstrip("\n").split("\t")
    if len(p) < 8: continue
    cat, id, name, desc, url, spec, bg, fg = p[:8]
    a = {"src": "web", "id": id, "name": name, "desc": desc, "url": url, "cat": cat, "c": bg if bg != "#ffffff" else "#4a4a55"}
    if len(p) > 8 and p[8] == "top": a["top"] = True
    apps.append(a)
for l in open(f"{D}/cat2.tsv"):
    r = l.rstrip("\n").split("\t")
    if len(r) < 7 or (r[1], r[2]) in seen: continue
    seen.add((r[1], r[2]))
    cat, src, id, name, desc, icon, c = r[:7]
    a = {"src": src, "id": id, "name": name, "desc": desc, "icon": icon, "cat": cat, "c": c}
    if src == "dl":
        if id in DLFP: a["fp"] = DLFP[id]
        if id in DLRUN: a["run"] = DLRUN[id]
        if id in DLSTEAM: a["steam"] = True
    if src == "flatpak": a["fh"] = id
    elif id in fh: a["fh"] = fh[id]
    if len(r) > 7 and r[7] == "top": a["top"] = True
    apps.append(a)
out = sys.argv[1]
open(out, "w").write("// Каталог Ssabitov Store (собран src/store/make_catalog.py). src: pacman | flatpak | web.\n// fh — id на Flathub (оттуда оригинальный значок). Недоступные программы Store прячет сам.\n.pragma library\nvar apps = [\n" + ",\n".join("    " + json.dumps(a, ensure_ascii=False) for a in apps) + "\n]\n")
from collections import Counter
print(len(apps), "программ;", Counter(a["src"] for a in apps), sum(1 for a in apps if a.get("top")), "в «Популярном»")
