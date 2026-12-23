#!/usr/bin/env python3
"""Generates Notepad++ replica UI assets & menu/toolbar specs from the upstream repo."""
import os, re, shutil, subprocess
from PIL import Image

MAC = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(MAC)
ICONS_OUT = os.path.join(MAC, "Resources", "Icons")
os.makedirs(ICONS_OUT, exist_ok=True)

# ---------- parse RC icon table ----------
rc = open(os.path.join(ROOT, "PowerEditor/src/Notepad_plus.rc"), encoding="utf-8").read()
icon_paths = dict(re.findall(r'(IDI_\w+)\s+ICON\s+"([^"]+)"', rc))

def convert_ico(rel_path, out_name, size=32):
    src = os.path.join(ROOT, "PowerEditor/src", rel_path)
    if not os.path.exists(src):
        print("MISSING icon:", rel_path)
        return False
    try:
        im = Image.open(src)
        if hasattr(im, "ico") and hasattr(im.ico, "sizes"):
            sizes = sorted(im.ico.sizes())
            best = sizes[-1]
            im = Image.open(src)
            im.size = best
            im = im.convert("RGBA")
            im = im.resize(best, Image.Resampling.LANCZOS)
        else:
            im = im.convert("RGBA")
        canvas = Image.new("RGBA", im.size, (0, 0, 0, 0))
        canvas.alpha_composite(im)
        if canvas.size != (size, size):
            canvas = canvas.resize((size, size), Image.Resampling.LANCZOS)
        canvas.save(os.path.join(ICONS_OUT, out_name))
        return True
    except Exception as e:
        print("icon convert failed", rel_path, e)
        return False

# ---------- parse toolbar table ----------
cpp = open(os.path.join(ROOT, "PowerEditor/src/Notepad_plus.cpp"), encoding="utf-8", errors="ignore").read()
start = cpp.index("toolBarIcons[]")
end = cpp.index("};", start)
block = cpp[start:end]
rows = []
for m in re.finditer(r'\{\s*(IDM_\w+|0)\s*,([^}]*)\}', block):
    cmd = m.group(1)
    parts = [p.strip() for p in m.group(2).split(',') if p.strip()]
    if len(parts) < 4:
        continue
    rows.append((cmd, parts[0], parts[1], parts[4] if len(parts) > 4 else parts[0], parts[5] if len(parts) > 5 else parts[1]))

# tooltips from toolbarButtonsConf_example.xml
conf = open(os.path.join(ROOT, "PowerEditor/src/toolbarButtonsConf_example.xml"), encoding="utf-8").read()
conf_names = dict((int(idx), name) for idx, name in re.findall(r'index="(\d+)"\s+id="\d+"\s+name="([^"]+)"', conf))

swift_buttons = []
for i, (cmd, l_norm, l_dis, d_norm, d_dis) in enumerate(rows):
    if cmd == "0":
        swift_buttons.append('    ToolbarItem.separator,'); continue
    cmd_key = cmd.lower()
    name = conf_names.get(i, cmd)
    if name == "SEPARATOR":
        swift_buttons.append('    ToolbarItem.separator,'); continue
    for icon_const, suffix in ((l_norm, "light"), (l_dis, "light_dis"), (d_norm, "dark"), (d_dis, "dark_dis")):
        rel = icon_paths.get(icon_const)
        if not rel:
            print("no path for", icon_const); continue
        out = f"tb_{cmd_key}_{suffix}.png"
        if not os.path.exists(os.path.join(ICONS_OUT, out)):
            convert_ico(rel, out, 32)
    label = name.replace(" (Ctrl+Mouse Wheel Up)", "").replace(" (Ctrl+Mouse Wheel Down)", "").replace('"', '')
    swift_buttons.append(f'    ToolbarItem.button(cmd: "{cmd}", title: "{label}", light: "tb_{cmd_key}_light", lightDis: "tb_{cmd_key}_light_dis", dark: "tb_{cmd_key}_dark", darkDis: "tb_{cmd_key}_dark_dis"),')

toolbar_swift = """import Foundation

// Auto-generated from PowerEditor/src/Notepad_plus.cpp toolBarIcons[] & Notepad_plus.rc.
enum ToolbarItem {
    case button(cmd: String, title: String, light: String, lightDis: String, dark: String, darkDis: String)
    case separator
}

enum ToolbarSpec {
    static let items: [ToolbarItem] = [
""" + "\n".join(swift_buttons) + """
    ]
}
"""
open(os.path.join(MAC, "swiftui", "ToolbarSpec.swift"), "w").write(toolbar_swift)
print("toolbar items:", len(rows))

# ---------- tabbar icons + chameleon ----------
for name, rel in [
    ("tab_unsaved_dark.png", "icons/dark/tabbar/unsaved.ico"),
    ("tab_close_dark.png", "icons/dark/tabbar/closeTabButton.ico"),
    ("tab_close_hover_dark.png", "icons/dark/tabbar/closeTabButton_hoverIn.ico"),
    ("tab_readonly_dark.png", "icons/dark/tabbar/readonly.ico"),
    ("tab_monitoring_dark.png", "icons/dark/tabbar/monitoring.ico"),
    ("tab_unsaved_light.png", "icons/standard/tabbar/unsaved.ico"),
    ("tab_close_light.png", "icons/standard/tabbar/closeTabButton.ico"),
    ("tab_close_hover_light.png", "icons/standard/tabbar/closeTabButton_hoverIn.ico"),
    ("tab_readonly_light.png", "icons/standard/tabbar/readonly.ico"),
    ("tab_monitoring_light.png", "icons/standard/tabbar/monitoring.ico"),
    ("chameleon_dark.png", "icons/dark/about/chameleon.ico"),
    ("chameleon_light.png", "icons/standard/about/chameleon.ico"),
]:
    convert_ico(rel, name, 32)
# chameleon at 64 for app icon generation / title bar
for theme in ("dark", "light"):
    src = os.path.join(ROOT, "PowerEditor/src/icons", "dark" if theme == "dark" else "standard", "about", "chameleon.ico")
    if os.path.exists(src):
        im = Image.open(src)
        if hasattr(im, "ico") and hasattr(im.ico, "sizes"):
            best = sorted(im.ico.sizes())[-1]
            im = Image.open(src); im.size = best
        im = im.convert("RGBA")
        if im.size[0] != im.size[1]:
            side = max(im.size)
            c = Image.new("RGBA", (side, side), (0, 0, 0, 0)); c.alpha_composite(im, ((side-im.size[0])//2, (side-im.size[1])//2)); im = c
        im.resize((128, 128), Image.Resampling.LANCZOS).save(os.path.join(ICONS_OUT, f"chameleon_{theme}_128.png"))
        # App iconset from dark chameleon (only when no custom AppIcon.icns is checked in;
        # the repository ships the Mac Editor Icons AppIcon.icns).
        if theme == "dark" and not os.path.exists(os.path.join(MAC, "Resources", "AppIcon.icns")):
            iconset = os.path.join(MAC, "Resources", "AppIcon.iconset")
            shutil.rmtree(iconset, ignore_errors=True)
            os.makedirs(iconset)
            sizes = [(16, "icon_16x16.png"), (32, "icon_16x16@2x.png"), (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
                     (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"), (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
                     (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png")]
            for sz, fn in sizes:
                im.resize((sz, sz), Image.Resampling.LANCZOS).save(os.path.join(iconset, fn))
            subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(MAC, "Resources", "AppIcon.icns")], check=False)
            shutil.rmtree(iconset, ignore_errors=True)

# ---------- parse RC menu tree -> MenuSpec.swift ----------
lines = rc.splitlines()
mstart = next(i for i, l in enumerate(lines) if l.startswith("IDR_M30_MENU MENU"))
mend = next(i for i in range(mstart + 1, len(lines)) if lines[i].strip() == "END" and lines[i].startswith("END"))
block = lines[mstart:mend + 1]

def clean_title(t):
    t = t.replace("&&", "\x00")
    t = re.sub(r'&([A-Za-z?])', r'\1', t)
    t = t.replace("\x00", "&")
    return t

def parse_menu(block):
    root = []
    stack = [root]
    for l in block:
        s = l.strip()
        mp = re.match(r'POPUP\s+"([^"]+)"', s)
        if mp:
            node = {"title": clean_title(mp.group(1)), "items": []}
            stack[-1].append(("popup", node)); stack.append(node["items"]); continue
        mi = re.match(r'MENUITEM\s+"([^"]*)"\s*,\s*(\w+)', s)
        if mi:
            stack[-1].append(("item", clean_title(mi.group(1)), mi.group(2))); continue
        if s == "MENUITEM SEPARATOR":
            stack[-1].append(("sep",)); continue
        if s == "END":
            if len(stack) > 1: stack.pop()
    return root

tree = parse_menu(block)
# drop duplicate flat Language menu, keep grouped one; drop trailing ▼ + plus item
top = []
lang_seen = False
for node in tree:
    if node[0] == "popup":
        if node[1]["title"] == "Language":
            if lang_seen: continue
            lang_seen = True
        if node[1]["title"] in ("▼",):
            continue
        top.append(node)

def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ")

out = []
def emit_item(title, cmd, indent):
    if cmd.startswith("IDM_LANG_"):
        out.append("`" * 0 + " " * indent + f'.item("{esc(title)}", "lang:{esc(cmd)}"),')
    elif cmd.startswith("IDM_FORMAT_"):
        out.append(" " * indent + f'.item("{esc(title)}", "format:{esc(cmd)}"),')
    else:
        out.append(" " * indent + f'.item("{esc(title)}", "{esc(cmd)}"),')

def emit_nodes(nodes, indent):
    for n in nodes:
        if n[0] == "sep":
            out.append(" " * indent + ".separator,")
        elif n[0] == "item":
            emit_item(n[1], n[2], indent)
        elif n[0] == "popup":
            title = n[1]["title"]
            if title == "Language":
                out.append(" " * indent + '.submenu("Language", [.customLanguage]),')
            elif title == "Encoding":
                out.append(" " * indent + '.submenu("Encoding", [.customEncoding]),')
            elif title == "Plugins":
                out.append(" " * indent + '.submenu("Plugins", [.customPlugins]),')
            else:
                out.append(" " * indent + f'.submenu("{esc(title)}", [')
                emit_nodes(n[1]["items"], indent + 4)
                out.append(" " * indent + "]),")

for node in top:
    if node[0] != "popup": continue
    title = node[1]["title"]
    if title == "Language":
        out.append(f'.submenu("Language", [.customLanguage]),')
    elif title == "Encoding":
        out.append(f'.submenu("Encoding", [.customEncoding]),')
    elif title == "Plugins":
        out.append(f'.submenu("Plugins", [.customPlugins]),')
    else:
        out.append(f'.submenu("{esc(title)}", [')
        emit_nodes(node[1]["items"], 4)
        out.append("]),")

menu_swift = """import Foundation

// Auto-generated from PowerEditor/src/Notepad_plus.rc (IDR_M30_MENU).
indirect enum AppMenuNode {
    case item(String, String)       // title, command id
    case separator
    case submenu(String, [AppMenuNode])
    case customLanguage
    case customEncoding
    case customPlugins
}

enum AppMenuSpec {
    static let root: [AppMenuNode] = [
""" + "\n".join("    " + line for line in out) + """
    ]
}
"""
open(os.path.join(MAC, "swiftui", "MenuSpec.swift"), "w").write(menu_swift)
print("menu top-level:", [n[1]['title'] for n in top if n[0]=='popup'])
print("toplevel nodes:", len(out))
