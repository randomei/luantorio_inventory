"""Stock client SFINV embedding and Return checks in a disposable MTG world."""
import os
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shot, tap

MODS, BOOK = "luantorio_inventory:mods", "luantorio_inventory:crafting"
FIRST, SECOND, WIDE = ("inv13_probe:" + i for i in ("first", "second", "wide"))
HAND, ARMOR = "luantorio_offhand:settings", "3d_armor:armor"


def exercise(label, width, height, language):
    def capture(name):
        move((40, 45))
        return shot(name, True)

    def check(tab, **expected):
        time.sleep(.28)
        s = sample_state()
        print(tab, s["tab"], s["marker"], s["current"] if "current" in s else "-",
              s["off"], s["armor"], s["shortcut"], s["query"], s["calls"], s["events"])
        assert s["tab"] == tab, s
        for key, value in expected.items():
            assert s.get(key) == value, (key, value, s)
        return s

    page = capture("inventory")
    left = next(x for x in range(width) if page.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def hit(x, y):
        click((round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))))

    def open_page(s, tab):
        hit(6.7, 2.61+s["directory"][tab])
        return check(tab, current=tab)

    def back():
        hit(1.3, 1.48)
        return check(MODS)

    hit(8.625, .45)
    directory = check(MODS, calls=0)
    print("directory", directory["directory"])
    if language == "ru":
        open_page(directory, FIRST)
        capture("counter")
        open_page(back(), HAND)
        capture("offhand")
        open_page(back(), WIDE)
        capture("wide")
        click((600, 583))
        check(MODS, current=WIDE)
        capture("returned")
        return
    capture("directory")
    tap("Down")
    open_page(directory, HAND)
    capture("offhand")
    tap("Down")
    check(HAND, shortcut="", query="torch", off=False)
    hit(3.9, 3.63)
    check(HAND, off=True)
    capture("swapped")
    hit(1.15, 3.6)
    hit(.77, 7.75)
    check(HAND, off=False)
    hit(5.94, 5.42)
    capture("dropdown")
    hit(2.1, 6.57)
    capture("choice")
    check(HAND, shortcut="sneak_zoom")
    hit(14.605, 2.27)
    check(HAND, shortcut="sneak_zoom", query="")
    s = open_page(back(), ARMOR)
    capture("armor")
    hit(2.02, 7.25)
    hit(.77, 3.05)
    a = check(ARMOR, armor=True)
    assert a["marker"] != s["marker"]
    capture("equipped")
    hit(.77, 3.05)
    hit(2.02, 7.25)
    b = check(ARMOR, armor=False)
    assert b["marker"] != a["marker"]
    open_page(back(), FIRST)
    tap("Down")
    check(FIRST, calls=0, query="torch")
    hit(2.4, 3.58)
    check(FIRST, calls=1, count=1)
    capture("counter")
    hit(9.65, 1.47)
    check(SECOND, count=1)
    hit(2.4, 3.58)
    check(SECOND, calls=2, count=2)
    capture("details")
    hit(5.99, 1.47)
    s = check(FIRST, count=2)
    i = s["shown"].index("default:torch")
    hit(11.08+i%6*1.04, 3.79+i//6*1.04)
    check(BOOK, selected="default:torch", query="torch", calls=2)
    capture("book")
    hit(8.625, .45)
    directory = check(MODS, current=FIRST)
    open_page(directory, WIDE)
    capture("wide")
    tap("Down")
    click((850, 294))
    check(WIDE, calls=3, count=3)
    capture("wide-refresh")
    click((600, 583))
    sequence = ["enter first", "click first", "leave first", "enter second", "click second",
                "leave second", "enter first", "leave first", "enter wide", "click wide", "leave wide"]
    check(MODS, current=WIDE, query="torch", selected="default:torch", calls=3,
          shortcut="sneak_zoom", events=sequence)
    capture("returned")
    hit(1.3, .45)
    check("sfinv:crafting", count=3)
    capture("preserved")
    print("PASS grouped pages, provider controls, isolation, refresh, lifecycle and Return")


armor = Path(os.getenv("ARMOR_PATH", client.REPO.parent / "3d_armor")).resolve()
base = client.ROOT
for lang in ("en", "ru"):
    client.ROOT = base / lang
    client.run(Path(__file__).parent / "inv13_probe", "32759", [("client", "Pages", 1200, 820, 1.25, lang)],
               exercise, addons=["luantorio_offhand", armor/"3d_armor", armor/"armor_steel", armor/"3d_armor_sfinv"])
