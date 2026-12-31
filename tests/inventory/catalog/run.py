"""INV-04 stock-client interactions with a disposable category provider."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap


def sample(label, **expected):
    state = sample_state()
    print(label, state["view"], "category", state["category"], repr(state["query"]),
          "page", state["page"], "/", state["pages"], "items", state["visible"], "/", state["count"],
          "selected", state["selected"] or "-")
    for key, value in expected.items():
        assert state[key] == value, (key, value, state)
    return state


def exercise(label, width, height, language):
    move((40, 45))
    grid = shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width / 2 + unit * (x - 8.5)), round(height / 2 + unit * (y - 5.825))

    def capture(label):
        move((40, 45))
        return shot(label)

    def category(i):
        return pos(11.08 + ((i-1) % 6)*1.04, .485 + ((i-1)//6)*.87)

    def item(i):
        return pos(11.08 + ((i-1) % 6)*1.04, 3.79 + ((i-1)//6)*1.04)

    # This fixture requires an unchanged torch grid. Inventory clicks now
    # prepare recipes, so exercise read-only selection through Crafting.
    def browse(i):
        click(pos(3.875, .45))
        click(item(i))
        click(pos(1.275, .45))

    def search(text, enter=True):
        if not text.isascii():
            # The probe pre-fills only the edit box. Submit through the real client.
            tap("Down")
            time.sleep(.25)
        click(pos(12, 2.25))
        if text.isascii():
            for char in text:
                tap(char)
        if enter:
            tap("Return")
            time.sleep(.22)
        else:
            click(pos(15.455, 2.29))

    clear, prev, nxt = pos(14.605, 2.29), pos(11.22, 11.17), pos(16.14, 11.17)
    baseline = sample(label, category=1, query="", page=1, selected="", visible=42, view="sfinv:crafting")
    if label == "reconnect":
        # Repeated clicks at the same coordinate, without moving away to
        # take screenshots. Check the client has received each new marker.
        move(nxt)
        shot("hover-next", hover=True)
        for number in [2, 3, 4, 5]:
            click(nxt)
            sample("repeat next", page=number)
        for number in [4, 3, 2, 1]:
            click(prev)
            sample("repeat previous", page=number)
        click(pos(3.875, .45))
        move(item(42))
        shot("last-cell", hover=True)
        click(item(42))
        sample("last cell after hover", selected=baseline["shown"][-1])
        return
    if language == "ru":
        click(category(3))
        search("СЛИТОК")
        state = sample("Russian uppercase", category=3, query="СЛИТОК", count=16)
        assert "default:steel_ingot" in state["shown"] and "luantorio:steel_ingot" in state["shown"]
        browse(state["shown"].index("default:steel_ingot") + 1)
        sample("iron", selected="default:steel_ingot")
        shot("iron", hover=True)
        click(clear)
        search("Железный слиток", enter=False)
        sample("mixed case", count=1, shown=["default:steel_ingot"])
        capture("exact")
        return

    counts = []
    for i, example in enumerate(["default:stone", "default:steel_ingot", "luantorio:iron_gear",
                                 "luantorio:constructor", "luantorio:conveyor", "luantorio:cable_lv",
                                 "luantorio:wrench", "binoculars:binoculars", "default:apple", "default:book"], 2):
        click(category(i))
        state = sample("filter", category=i, page=1, query="")
        counts.append(state["count"])
        if state["pages"] == 1:
            assert example in state["shown"], state
        if i == 4:
            shot("components", hover=True)
    assert sum(counts) == baseline["count"] and min(counts) > 0
    # Exercise selection on every workspace tab. Leave the last tab with
    # the partial page selected for the later close and reconnect checks.
    for idx, tab in [(1, "crafting"), (2, "settings")]:
        click(pos(1.725 + 3.45*idx, .45))
        click(item(idx))
        sample("pick on " + tab, selected=state["shown"][idx - 1], view="luantorio_inventory:crafting")
    click(pos(1.275, .45))
    click(category(3))
    search("ingot")
    state = sample("English", category=3, query="ingot", count=16)
    slot = state["shown"].index("luantorio:steel_ingot") + 1
    browse(slot)
    sample("steel", selected="luantorio:steel_ingot")
    shot("steel", hover=True)
    capture("selection")
    click(category(4))
    sample("zero", count=0, visible=0, page=1, pages=1, query="ingot", selected="luantorio:steel_ingot")
    capture("zero")
    click(clear)
    sample("clear", query="", page=1, selected="luantorio:steel_ingot")
    click(category(12))
    sample("extension", category=12, count=148, pages=4)
    shot("extension", hover=True)
    for page in [2, 3, 4]:
        click(nxt)
        sample("next", page=page)
        capture("extension-page-" + str(page))
    search("stair", enter=False)
    first = sample("narrow", page=1, pages=3, count=111, query="stair", visible=42)
    click(nxt)
    sample("replay", page=2, selected="luantorio:steel_ingot")
    click(prev)
    assert sample("previous") == first
    click(nxt)
    sample("page two again", page=2)
    capture("second")
    click(nxt)
    last = sample("last", page=3, visible=27)
    assert all(x.startswith("stairs:stair_") for x in last["shown"])
    browse(27)
    saved = sample("select last", page=3, selected=last["shown"][-1])
    final = capture("partial")
    # Exclude the moving world behind the rounded outer corners.
    region = (*pos(10.43, .04), *pos(16.8, 11.6))
    for idx, tab in [(1, "crafting"), (2, "settings"), (0, "inventory")]:
        click(pos(1.725 + 3.45*idx, .45))
        view = ("sfinv:crafting", "luantorio_inventory:crafting", "luantorio_inventory:mods")[idx]
        assert sample(tab) == saved | {"view": view}
        page = capture("tab-" + tab)
        assert page.crop(region).tobytes() == final.crop(region).tobytes()
    tap("Escape")
    time.sleep(.25)
    tap("i")
    time.sleep(.35)
    assert sample("reopen") == saved
    assert capture("reopen").crop(region).tobytes() == final.crop(region).tobytes()


run(Path(__file__).parent / "inv04_probe", "32750", [
    ("ru", "CatalogRU", 900, 640, 1.25, "ru"),
    ("en", "CatalogEN", 1200, 820, 1.25, "en"),
    ("reconnect", "CatalogEN", 1200, 820, 1.25, "en"),
], exercise)
