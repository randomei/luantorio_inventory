"""Standalone MTG with and without a separate guide provider."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shift_click, shot, tap


def exercise(label, width, height, language):
    global base_filters
    def capture(name):
        move((20, 30))
        return shot(name, True)

    grid = capture("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))

    def hit(x, y):
        click(pos(x, y))

    def check(event, **expected):
        time.sleep(.28)
        s = sample_state()
        print(label, event, {key: value for key, value in s.items() if key != "shown"})
        for key, value in expected.items():
            assert s.get(key) == value, (key, value, s)
        return s

    home, book = "sfinv:crafting", "luantorio_inventory:crafting"
    initial = check("initial", tab=home, grid=0)
    if label == "base":
        base_filters = initial["filters"]
        assert initial["filters"] <= 8
        hit(12, 2.25)
        for key in "torch":
            tap(key)
        tap("Return")
        matches = check("search")
        i = matches["shown"].index("default:torch")
        hit(11.08+i*1.04, 3.79)
        check("placed", mode="ordinary", grid=1, preview="default:torch 4")
        hit(7.22, 5.31)
        check("max", mode="max", grid=2, preview="default:torch 4")
        capture("max")
        shift_click(pos(9.55, 3))
        time.sleep(.6)
        check("consumed", mode=None, grid=0, torches=True, results="")
        return

    assert initial["filters"] == base_filters + 2
    hit(12.12, .48)
    check("primary filter", count=1, shown=["inv17_demo:sample"])
    hit(16.34, 2.29)
    hit(12.81, 6.555)
    hit(15.11, 9.84)
    check("not manually craftable", count=0, filter="only")
    hit(16.34, 2.29)
    hit(12.21, 9.84)
    hit(15.11, 9.84)
    hit(11.08, 3.79)
    check("machine", tab=book, selected="inv17_demo:sample", recipe="inv17_demo:press", grid=0)
    capture("press")
    move(pos(.83, 8.26))
    shot("preview", True)
    hit(.83, 8.26)
    check("fluid", selected="inv17_demo:binder", recipe="inv17_demo:wash", grid=0)
    capture("wash")
    move(pos(.83, 8.26))
    shot("large-preview", True)
    hit(.83, 8.26)
    check("reverse", recipe="inv17_demo:press")
    last = initial["filters"]-1
    hit(11.08+last%6*1.04, .48+last//6*.87)
    check("overlapping filter", count=1, shown=["inv17_demo:sample"], grid=0)


folder = Path(__file__).parent.resolve()
root = client.ROOT
for label in ("base", "provider"):
    client.ROOT = root / label
    addons = [folder / "inv17_demo"] if label == "provider" else []
    client.run(folder / "inv17_probe", "32764", [
        (label, "Standalone", 1920, 1080, 1.0, "en" if not addons else "ru")
    ], exercise, addons=addons, luantorio=False)
    for line in client.LOG.read_text().splitlines():
        if "INV17 PASS" in line:
            print(line.split("INV17 ")[1])
print("COMPLETE")
