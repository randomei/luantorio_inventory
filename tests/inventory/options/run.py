"""Catalog filter and sort, live inventory changes and two connected players."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, drag, move, sample_state, shot, tap
from Xlib import X

HOME, BOOK, SETTINGS = "sfinv:crafting", "luantorio_inventory:crafting", "luantorio_inventory:mods"


def exercise(label, width, height, language):
    def capture(name):
        move((40, 45))
        return shot(name, True)

    grid = capture("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))

    def hit(x, y):
        click(pos(x, y))

    def check(event, **expected):
        time.sleep(.25)
        s = sample_state()
        print(label, event, s)
        for k, v in expected.items():
            assert s.get(k) == v, (k, v, s)
        return s

    def change():
        tap("Down")
        time.sleep(.6)

    def search(text):
        hit(14.605, 2.29)
        hit(12, 2.25)
        for ch in text:
            tap(ch)
        tap("Return")
        time.sleep(.25)

    def options():
        hit(16.345, 2.29)

    def menu(x, y):
        hit(10.61+x, 3.26+y)

    def mode(i):
        menu(2.2, 1.875+.71*i)

    def done():
        menu(4.5, 6.58)

    check("default", tab=HOME, mode="all", sort="name", menu=False, rev=False, query="", page=1)
    if label == "rejoin":
        return
    if label == "en":
        folder = client.ROOT / "peer"
        folder.mkdir()
        (folder / "config").write_text((client.user / "config").read_text())
        global peer
        peer = client.start(folder, folder/"log", ["luanti", "--go", "--address", "127.0.0.1", "--name", "Peer"])
        client.wait(lambda: "INV16 peer filtered" in client.LOG.read_text())
        client.win.configure(stack_mode=X.Above)
        client.win.set_input_focus(X.RevertToParent, X.CurrentTime)
        client.D.sync()
        time.sleep(.4)

    options()
    check("opened", menu=True)
    capture("menu")
    if label == "en":
        change()
    mode(1)
    check("available first", mode="first")
    capture("first")
    menu(4.35, 4.33)
    check("open sort", drop=True)
    capture("sorting")
    menu(4.35, 4.92)
    check("by mod", sort="mod", drop=False)
    menu(2, 5.32)
    check("reverse", rev=True)
    menu(4.35, 4.33)
    menu(4.35, 5.62)
    check("category", sort="category", mode="first", rev=True)
    capture("category")
    menu(1.6, 6.58)
    check("reset", sort="name", mode="all", rev=False, menu=True)
    mode(2)
    check("manual only", mode="only", menu=True)
    capture("only")
    done()
    check("closed", menu=False)
    capture("filtered")
    search("sample")
    ready = ["alpha", "beta", "gamma"] if language == "en" else ["beta", "gamma", "alpha"]
    check("group matching", names=ready, count=3, mode="only")
    capture("sample")
    if label == "ru":
        hit(12.12, 3.79)
        check("creative", tab=HOME, gamma=99, selected="inv16_probe:gamma", names=ready)
        hit(5.17, .45)
        hit(11.08, 3.79)
        check("book", tab=BOOK, selected="inv16_probe:beta", gamma=99, mode="only")
        return

    hit(5.17, .45)
    hit(13.16, 3.79)
    check("preferred alternative", tab=BOOK, selected="inv16_probe:gamma")
    hit(12.12, .48)
    check("empty category", count=0, category=2, query="sample", mode="only")
    capture("empty")
    hit(11.08, .48)
    hit(8.625, .45)
    change()
    check("direct change on Settings", count=4, tab=SETTINGS)
    hit(5.17, .45)
    hit(11.08, 3.79)
    check("book", tab=BOOK, selected="inv16_probe:alpha", mode="only")
    hit(14.605, 2.29)
    change()
    s = check("rich supplies", tab=BOOK, page=1, mode="only")
    assert s["pages"] > 1
    hit(16.14, 11.17)
    check("second", page=2)
    change()
    check("clamped", page=1, pages=1, selected="inv16_probe:alpha")
    hit(1.725, .45)
    search("sample")
    drag(pos(.8, 6.55), pos(9.55, 4.25))
    check("trash", names=["gamma"], count=1)
    change()
    check("empty after setup", count=0)
    search("torch")
    check("torch ready", count=1)
    hit(11.08, 3.79)
    check("grid counts", count=1, preview="default:torch 4")
    hit(9.55, 3)
    time.sleep(.45)
    hit(.8, 6.55)
    time.sleep(.55)
    check("craft consumes", count=0, torches=4)
    capture("crafted")
    change()
    check("new supplies", count=1)
    tap("Escape")
    time.sleep(.42)
    tap("q")
    time.sleep(.55)
    tap("i")
    check("drop", count=0)
    options()
    mode(1)
    menu(2, 5.32)
    menu(5.54, .4)
    check("close x", mode="first", rev=True, menu=False, count=1)
    tap("Escape")
    time.sleep(.35)
    tap("i")
    check("reopened", mode="first", rev=True, query="torch")


peer = None
try:
    client.run(Path(__file__).parent / "inv16_probe", "32762", [
        ("en", "Options", 1920, 1080, 1.0, "en"),
        ("rejoin", "Options", 1920, 1080, 1.0, "en"),
        ("ru", "Russian", 1920, 1080, 1.0, "ru"),
    ], exercise)
finally:
    if peer:
        client.stop(peer)
