"""INV-14 real clients with the same SFINV page in both inventory interfaces."""
import os
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shot, tap

HOME, DIRECTORY, PAGE = "sfinv:crafting", "luantorio_inventory:mods", "luantorio:character"


def exercise(label, width, height, language):
    def capture(name):
        move((40, 45))
        return shot(name, True)

    def first_person(name):
        if custom and label == "en":
            tap("Escape")
            time.sleep(.45)
            shot(name)
            tap("i")
            time.sleep(.45)

    def check(tab, saved="", query=""):
        time.sleep(.34)
        s = sample_state()
        print(label, s)
        assert s["tab"] == tab and s["saved"] == saved and s["enabled"] == available, s
        if available:
            assert s["visible"] == (saved == "on"), s
        if custom:
            assert s["query"] == query, s
        return s

    saved = "on" if label == "rejoin" else ""
    home = capture("inventory")
    check(HOME, saved)
    if custom:
        left = next(x for x in range(width) if home.getpixel((x, height//2)) == (32, 43, 54))
        unit = (width-2*left)/17

        def pos(x, y):
            return round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))

        click(pos(8.625, .45))
        directory = check(DIRECTORY, saved)
        capture("directory")
        if not available:
            return
        if language == "en":
            click(pos(6.7, 2.61+directory["hand"]))
            if not saved:
                tap("Down")
            assert check("luantorio_offhand:settings", saved)["shortcut"] == "disabled"
            capture("shortcut")
            click(pos(1.3, 1.48))
            check(DIRECTORY, saved)
        click(pos(6.7, 2.61+directory["row"]))
        box = pos(1.05, 2.9)
    else:
        click((501, 22))
        box = (370, 140)
    capture("open")
    check(PAGE, saved)
    if saved:
        return
    click(box)
    check(PAGE, "on")
    capture("on")
    first_person("visible")
    tap("Down")
    check(PAGE, "off")
    capture("off")
    first_person("hidden")
    tap("Down")
    check(PAGE, "on")
    click(box)
    check(PAGE, "off")
    click(box)
    check(PAGE, "on")
    if custom:
        click(pos(12, 2.25))
        for ch in "torch":
            tap(ch)
        tap("Return")
        check(PAGE, "on", "torch")
        click(pos(1.3, 1.48))
        check(DIRECTORY, "on", "torch")
        click(pos(1.725, .45))
        check(HOME, "on", "torch")
        capture("preserved")
    print("PASS body, checkbox, /mtgbodyfp, native grid", label)


base = client.ROOT
adapter, pack = "luantorio_character_luantorio", "luantorio_character_mtg"
for case in ("sfinv", "inventory", "no-pack", "no-adapter"):
    if os.getenv("INV14_CASE") not in (None, case):
        continue
    custom = case != "sfinv"
    available = case in ("sfinv", "inventory")
    mods = ["luantorio_character"]
    if case != "no-pack":
        mods.append(pack)
    if case != "no-adapter":
        mods.append(adapter)
    if custom:
        mods.append("luantorio_offhand")
    scenarios = [("en", "Body", 1200, 820, 1.25, "en")]
    if available:
        scenarios.append(("rejoin", "Body", 1200, 820, 1.25, "en"))
        if custom:
            scenarios.append(("ru", "Russian", 1200, 820, 1.25, "ru"))
    print("Testing", case)
    client.ROOT = base / case
    client.run(Path(__file__).parent / "inv14_probe", "32761", scenarios, exercise, addons=mods, inventory=custom)
