"""INV-08 server failure injection and native Clear with a stock Luanti client."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client


def exercise(label, width, height, language):
    def check(phase, **expected):
        state = client.sample_state()
        print(label, state)
        assert state["offhand"] == (world == "offhand") and state["phase"] == phase
        for field, value in expected.items():
            assert state[field] == value, state

    def capture(name):
        client.move((35, 40))
        return client.shot(name, hover=True)

    if label == "reconnect":
        check("done", selected=False)
        for line in client.LOG.read_text().splitlines():
            if "INV08 PASS " in line:
                print(line.split("INV08 ")[1])
        return

    check("full", selected=True)
    grid = capture("full")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width/2 + unit*(x-8.5)), round(height/2 + unit*(y-5.825))

    for phase, before, after in (("full", 99, 5), ("partial", 97, 3)):
        check(phase, selected=True, grid=5, coal=before, preview="", crafts=0)
        client.click(pos(9.06, 5.31))
        capture(phase + "-cleared")
        check(phase, selected=False, grid=after, coal=99, preview="dye:black 4", crafts=0)
        client.tap("Down")
        time.sleep(.35)
    check("collect", selected=False)
    client.click(pos(9.55, 3))
    client.click(pos(2.05, 6.55))
    capture("collected")
    check("collect", selected=False, grid=2, crafts=1)
    for phase in ("veto", "free"):
        client.tap("Down")
        time.sleep(.35)
        check(phase, selected=False, grid=2, coal=96)
        client.click(pos(9.06, 5.31))
        capture(phase)
        cleared = phase == "free"
        check(phase, selected=False, grid=0 if cleared else 2, coal=98 if cleared else 96, crafts=1)
    client.tap("Down")
    time.sleep(.35)
    check("rejoin", selected=True)


base = client.ROOT
for world, addons in (("base", ()), ("offhand", ("luantorio_offhand",))):
    client.ROOT = base / world
    lang = "ru" if addons else "en"
    client.run(Path(__file__).parent / "inv08_probe", "32755", [
        (label, "Grid", 1200, 820, 1.0, lang) for label in ("first", "reconnect")
    ], exercise, addons=addons)
