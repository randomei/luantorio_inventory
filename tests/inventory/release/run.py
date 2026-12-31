"""Integrated catalog, providers, book and native input on stock Luanti."""
import os
from pathlib import Path
import statistics
import sys
import time

from Xlib import X, XK
from Xlib.ext import xtest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shot, tap


def cycles(point):
    # Measure presentation on the private X display, including frame scheduling.
    def pixel():
        return client.win.get_image(*point, 1, 1, X.ZPixmap, 0xffffffff).data[:3]

    opened = pixel()
    for key in ("Escape", "i"):
        assert client.D.keysym_to_keycode(XK.string_to_keysym(key))
    times = {"Escape": [], "i": []}
    for _ in range(10):
        for key in times:
            code = client.D.keysym_to_keycode(XK.string_to_keysym(key))
            start = time.perf_counter()
            xtest.fake_input(client.D, X.KeyPress, code)
            client.D.sync()
            try:
                while (pixel() == opened) != (key == "i"):
                    assert time.perf_counter() - start < 2, key
                    time.sleep(.003)
                times[key].append(1000 * (time.perf_counter()-start))
            finally:
                xtest.fake_input(client.D, X.KeyRelease, code)
                client.D.sync()
            time.sleep(.18)
    for key, values in times.items():
        print(f"PASS {key} n=10 median={statistics.median(values):.1f} ms",
              "samples", [round(v, 1) for v in values])


def exercise(label, width, height, language):
    def capture(name):
        move((30, 40))
        return shot(name, True)

    grid = capture("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2 + unit*(x-8.5)), round(height/2 + unit*(y-5.825))

    def hit(x, y):
        click(pos(x, y))

    def check(**expected):
        time.sleep(.19)
        state = sample_state()
        for key, value in expected.items():
            assert state.get(key) == value, (key, value, state)
        return state

    def pick(text, name):
        hit(14.605, 2.29)
        hit(12, 2.25)
        for key in text:
            tap(key)
        tap("Return")
        matches = check(query=text)
        while "default:" + name not in matches["shown"] and matches["page"] * 42 < matches["count"]:
            hit(16.14, 11.17)
            matches = check(query=text, page=matches["page"] + 1)
        i = matches["shown"].index("default:" + name)
        hit(11.08 + i%6*1.04, 3.79 + i//6*1.04)

    inv, book = "sfinv:crafting", "luantorio_inventory:crafting"
    initial = check(tab=inv, page=1, query="", menu=False)
    assert len(initial["shown"]) == 42
    if label == "1080-en":
        tap("Down")
        client.wait(lambda: "INV15 PASS close" in client.LOG.read_text())
        time.sleep(.6)
        refreshed = check(tab=inv, shown=initial["shown"], count=initial["count"])
        cycles((left+3, height//2))
        end = check(tab=inv, shown=initial["shown"], page=1, query="")
        assert int(end["marker"].split("_")[-1]) - int(refreshed["marker"].split("_")[-1]) == 10

    hit(16.345, 2.29)
    hit(14.96, 7.59)
    hit(14.96, 8.88)
    hit(12.61, 8.58)
    check(menu=True, sort="category", reverse=True)
    capture("menu")
    hit(12.21, 9.84)
    hit(15.11, 9.84)
    check(menu=False, sort="name", reverse=False)
    pick("torch", "torch")
    partial = check(tab=inv, icon=True, mode="ordinary", coal="default:coal_lump", stick="", result="")
    capture("partial")
    hit(5.45, 2.7)
    check(tab=book, item="default:stick", recipe=partial["recipe"], coal="default:coal_lump")
    if height == 1080:
        pick("stone", "stone")
        check(tab=book, item="default:stone", recipe=partial["recipe"])
        move(pos(3.2, 1.42))
        shot("title", True)
    hit(8.625, .45)
    check(tab="luantorio_inventory:mods", recipe=partial["recipe"])
    capture("settings")
    hit(1.72, .45)
    check(tab=inv, icon=True, recipe=partial["recipe"])
    tap("Down")
    time.sleep(.55)
    hit(.8, 6.55)
    hit(5.15, 3)
    check(tab=inv, icon=False, recipe=partial["recipe"], coal="default:coal_lump",
          stick="default:stick", result="default:torch 4")
    capture("placed")
    print("PASS", label, "42 slots, filter menu, book click, provider directory, native placement")


armor = Path(os.getenv("ARMOR_PATH", client.REPO.parent / "3d_armor")).resolve()
mods = ["luantorio_warfare", "luantorio_character", "luantorio_character_mtg",
        "luantorio_character_3darmor", "luantorio_character_luantorio", "luantorio_offhand"]
mods += [armor / mod for mod in ("3d_armor", "3d_armor_sfinv", "armor_steel", "armor_bronze", "shields")]
scenarios = [(f"{h}-{lang}", f"Release{h}{lang}", w, h, scale, lang)
             for w, h, scale in [(1920, 1080, 1.0), (900, 640, 1.25), (1200, 820, 1.25),
                                 (2560, 1440, 1.25), (3840, 2160, 1.66)]
             for lang in ("en", "ru")]
client.run(Path(__file__).parent / "inv15_probe", "32763", scenarios, exercise, addons=mods)
log = client.LOG.read_text()
assert log.count("INV15 PASS released ") == len(scenarios)
for event in ("[luantorio_inventory] Indexed ", "[luantorio_inventory] Catalog ready"):
    assert log.count(event) == 1
for line in log.splitlines():
    if any(part in line for part in ("[luantorio_inventory]", "INV15 PASS", "INV15 Full")):
        print(line.split("]: ", 1)[-1])
print("COMPLETE")
