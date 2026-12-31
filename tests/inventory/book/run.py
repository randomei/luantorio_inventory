"""Read-only Crafting book on a stock client with a populated native grid."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap

BOOK = "luantorio_inventory:crafting"
RAW, GEAR = "inv06_probe:plate", "inv06_probe:gear"


def exercise(label, width, height, language):
    move((40, 45))
    grid = shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width / 2 + unit * (x - 8.5)), round(height / 2 + unit * (y - 5.825))

    def capture(name):
        move((40, 45))
        return shot(name)

    def check(name=None, family=None, focus=None, page=None):
        state = sample_state()
        entry = state["current"]
        print(state["view"], entry and entry["name"], state.get("family", "-"),
              "page", entry and entry["page"], "uses", len(state["uses"] or []),
              "history", state["back"], state["forward"])
        if name:
            assert state["view"] == BOOK and entry["name"] == name, (name, entry)
        if family:
            assert state["family"] == family, state.get("family")
        if focus is not None:
            assert entry["focus"] == focus
        if page:
            assert entry["page"] == page
        return state

    def tab(i):
        click(pos(1.725 + 3.45*i, .45))

    def pick(text, name):
        click(pos(14.605, 2.29))
        click(pos(12, 2.25))
        for char in text:
            tap("space" if char == " " else char)
        tap("Return")
        time.sleep(.28)
        s = sample_state()
        assert name in s["shown"], s["shown"]
        i = s["shown"].index(name)
        click(pos(11.08 + i % 6 * 1.04, 3.79 + i // 6 * 1.04))
        state = check(name, focus=False)
        assert state["selected"] == name
        return state

    def usage(i, side=False):
        return pos((1.59 if side else .83) + (i % 6)*1.65, 8.26 + (i // 6)*1.26)

    def preview(i, title):
        before = sample_state()
        plain = capture("before-" + title)
        move(usage(i))
        hover = shot(title, hover=True)
        assert sample_state() == before
        # The tooltip must be visible over the diagram, far from the hovered tile.
        region = (*pos(.1, 1), *pos(10.2, 6.65))
        assert plain.crop(region).tobytes() != hover.crop(region).tobytes(), title
        print("PASS hover", title)

    assert not check()["current"]
    tab(1)
    raw = pick("temper", RAW)
    assert not raw["alternatives"] and len(raw["uses"]) == 3
    plain = capture("no-acquisition")
    move(pos(3.2, 1.42))
    tip = shot("title", hover=True)
    region = (*pos(2.8, .97), *pos(9, 3.9))
    assert plain.crop(region).tobytes() != tip.crop(region).tobytes()
    assert sample_state() == raw
    print("PASS English title and item ID on hover", language)
    for i, family in enumerate(("manual", "constructing", "fermenting")):
        preview(i, "hover-" + family)
        click(usage(i))
        row = check(GEAR if i < 2 else "ethanol", family)
        assert row["current"]["recipe"] == raw["uses"][i]["id"]
        capture(family)
        if i < 2:
            assert not row["uses"] and len(row["alternatives"]) == 2
        click(pos(.58, 1.42))
        check(RAW)
    lead = pick("lead lump", "luantorio:lead_lump")
    check("luantorio:lead_lump", "digging")
    capture("lead")
    click(pos(1.54, 4.69))
    ore = check("luantorio:stone_with_lead")
    dig = next(i for i, u in enumerate(ore["uses"]) if u["id"] == lead["current"]["recipe"])
    preview(dig, "hover-digging")
    click(usage(dig))
    check("luantorio:lead_lump", "digging")
    pick("flint", "default:flint")
    check("default:flint", "digging")
    capture("flint")
    pick("temper", RAW)
    if label != "en":
        return

    back, forward = pos(.58, 1.42), pos(1.36, 1.42)
    previous, following = pos(6.94, 2.34), pos(9.74, 2.34)
    click(pos(8.97, 1.43))
    check(RAW, focus=True)
    click(usage(1, True))
    check(GEAR, "constructing", focus=True)
    capture("uses-empty")
    click(back)
    check(RAW, focus=True)
    click(usage(0))
    check(GEAR, "manual", False)
    click(pos(2.67, 3.47))  # Virtual ingredient
    check(RAW, focus=False)
    click(back)
    check(GEAR, "manual")
    click(pos(3.37, 3.47))  # Ingredient's branch button
    check(RAW, focus=True)
    click(back)
    click(following)
    chosen = check(GEAR, "constructing", False)
    click(pos(4.9, 4.36))
    check("luantorio:constructor", focus=False)
    click(back)
    assert check(GEAR)["current"] == chosen["current"]
    click(forward)
    check("luantorio:constructor")
    click(back)
    click(pos(8.32, 4.6))
    check(GEAR, "manual", False)
    click(following)
    check(GEAR, "constructing")
    click(previous)
    check(GEAR, "manual")
    print("PASS input, output, machine, Uses, history and alternatives")

    tab(2)
    assert check()["view"] == "luantorio_inventory:mods"
    tree = pick("apple tree", "default:tree")
    saw = next(i for i, u in enumerate(tree["uses"]) if u["family"] == "sawing")
    preview(saw, "hover-sawmill")
    click(usage(saw))
    wood = check("default:wood", "sawing")
    capture("sawmill")
    assert len(wood["uses"]) > 18 and len(wood["alternatives"]) > 1
    click(pos(9.74, 7.08))
    second = check("default:wood", "sawing", True, 2)
    capture("page-two")
    click(usage(0))
    linked = check()
    assert linked["current"]["recipe"] == wood["uses"][18]["id"]
    click(back)
    assert check()["current"] == second["current"]
    click(forward)
    assert check()["current"] == linked["current"]
    click(back)
    tab(0)
    assert check()["view"] == "sfinv:crafting"
    capture("grid-after")
    tab(1)
    tap("Escape")
    time.sleep(.28)
    tap("i")
    time.sleep(.4)
    assert check()["current"] == second["current"]
    click(pos(6.94, 7.08))
    check("default:wood", "sawing", True, 1)
    print("PASS exact recipe and usage page restored through history, tab switch and reopening")

    tab(2)
    assert check()["view"] == "luantorio_inventory:mods"
    glass = pick("glass", "default:glass")
    cooking = next(i for i, recipe in enumerate(glass["alternatives"]) if recipe.startswith("cooking:"))
    for _ in range(cooking):
        click(following)
    check("default:glass", "cooking")
    capture("cooking")
    click(pos(8.97, 1.43))
    check("default:glass", "cooking", True)
    apple = pick("apple", "default:apple")
    ferment = next(i for i, u in enumerate(apple["uses"]) if u["family"] == "fermenting")
    click(usage(ferment))
    check("ethanol", "fermenting")
    capture("fermenter")
    click(pos(1.57, 5.25))
    check("water")
    click(back)
    click(pos(8.34, 4.04))
    check("luantorio:mulch")
    pick("turret ammo", "luantorio_warfare:turret_ammo")
    check("luantorio_warfare:turret_ammo", "manual")
    capture("shapeless")
    tab(0)
    assert check()["view"] == "sfinv:crafting"
    print("PASS Settings routing, furnace, liquids, byproducts and Warfare shapeless")

run(Path(__file__).parent / "inv06_probe", "32753", [
    ("en", "Book", 1500, 1030, 1.35, "en"),
    ("ru", "Book", 900, 640, 1.25, "ru"),
    ("4k", "Book", 3840, 2160, 1.66, "en"),
], exercise, addons=("luantorio_warfare",))
