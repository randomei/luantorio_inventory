"""Info pages on stock clients with different world generation settings."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shot, tap


def exercise(label, width, height, language):
    move((20, 20))
    grid = shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))

    def capture(name):
        move((20, 20))
        shot(name, True)

    def check(name, info=None, family=None):
        state = sample_state()
        print(label, state.get("name"), state.get("info"), state.get("family"))
        assert state["name"] == name and state.get("info") == info
        if family:
            assert state.get("family") == family

    def pick(text, name):
        click(pos(14.605, 2.29))
        click(pos(12, 2.25))
        for char in text:
            tap("space" if char == " " else char)
        tap("Return")
        time.sleep(.28)
        i = sample_state()["shown"].index(name)
        click(pos(11.08 + i % 6 * 1.04, 3.79 + i // 6 * 1.04))

    iron = "default:stone_with_iron"
    click(pos(5.17, .45))
    pick("iron ore", iron)
    if label in ("off", "single"):
        check(iron)
        return
    check(iron, 1)
    capture("iron")
    move(pos(7.5, 4))
    shot("depth", True)
    move(pos(7.5, 4.82))
    shot("tools", True)
    for y, item in [(3.3, "default:stone"), (4.82, "default:pick_stone"), (5.62, "default:iron_lump")]:
        click(pos(7.5, y))
        check(item)
        click(pos(.58, 1.42))
        check(iron, 1)
    click(pos(1.36, 1.42))
    check("default:iron_lump", family="digging")
    click(pos(1.55, 4.69))
    check(iron, 1)
    if label == "v7":
        pick("lead ore", "luantorio:stone_with_lead")
        check("luantorio:stone_with_lead", 1)
        capture("lead")
    pick("mese block", "default:mese")
    check("default:mese", 1)
    click(pos(9.74, 2.34))
    check("default:mese", 2)
    click(pos(9.74, 2.34))
    check("default:mese", family="manual")
    click(pos(6.94, 2.34))
    check("default:mese", 2)


root = client.ROOT
for label, mg, lang in [("v7", "v7", "en"), ("v6", "v6", "ru"),
                        ("off", "v7", "en"), ("single", "singlenode", "en")]:
    client.ROOT = root / label
    config = f"mg_name = {mg}\n"
    if label == "off":
        config += "mg_flags = noores\ninvinfo_noores = true\n"
    client.run(Path(__file__).parent / "invinfo_probe", "32766", [
        (label, "Info", 1920, 1080, 1.0, lang)
    ], exercise, luantorio=label in ("v7", "off"), server_config=config)
    for line in client.LOG.read_text().splitlines():
        if "INVINFO PASS" in line or " iron " in line and "INVINFO" in line:
            print(line.split("INVINFO ")[1])
print("COMPLETE")
