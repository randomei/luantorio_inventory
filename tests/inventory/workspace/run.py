"""INV-03 stock-client tests on the private X server created by run.sh."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, drag, move, run, sample_state, shift_click, shot, tap


def sample(label):
    state = sample_state()
    print(label, state["view"], "moves", state["moves"], "crafts", state["crafts"],
          "wield", state["wield"], state["item"], state["lists"].get("craft", {}),
          state["lists"].get("craftpreview", {}))
    return state


def borders(grid, centers, unit):
    # Native items can cover the middle of a textured edge (e.g. a torch).
    # Probe the middle and both quarter points of every side.
    pixel = grid.load()
    rectangles = []
    for x, y in centers:
        def edge(dx, dy):
            for d in range(int(unit/2)-5, int(unit/2)+6):
                if any(pixel[x+dx*d+dy*k, y+dy*d+dx*k] == (101, 119, 137)
                       for k in (0, -round(unit/4), round(unit/4))):
                    return d
            raise AssertionError((x, y, dx, dy))
        l, r = x - edge(-1, 0), x + edge(1, 0)
        t, b = y - edge(0, -1), y + edge(0, 1)
        assert abs(r-l-unit) < 4 and abs(b-t-unit) < 4, (l, r, t, b)
        for a, c, e, f in rectangles:
            assert r < a or l > c or b < e or t > f
        rectangles.append((l, r, t, b))
    print(len(rectangles), "distinct bordered slots, unit", round(unit, 2))


def exercise(label, width, height, language):
    move((40, 45))
    grid = shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width / 2 + unit * (x - 8.5)), round(height / 2 + unit * (y - 5.825))

    def main(i):
        return pos(.8 + ((i-1) % 8)*1.25, 6.55 + ((i-1) // 8)*1.25)

    def craft(i):
        return pos(5.15 + ((i-1) % 3)*1.25, 1.75 + ((i-1)//3)*1.25)

    result = pos(9.55, 3)
    trash = pos(9.55, 4.25)
    borders(grid, [main(i) for i in range(1, 33)] + [craft(i) for i in range(1, 10)] + [result, trash], unit)
    move(trash)
    shot("trash", hover=True)
    # The empty fourth cell keeps the same transparent corners on hover.
    move(craft(4))
    hover = shot("hover", hover=True)
    assert grid.getpixel(craft(4)) == (52, 68, 83)
    assert hover.getpixel(craft(4)) == (86, 110, 128)
    for frame in (grid, hover):
        assert frame.getpixel(pos(4.65, 2.5)) == (32, 43, 54)
    move((40, 45))
    baseline = sample("initial")
    assert baseline["view"] == "sfinv:crafting" and baseline["wield"] == 1
    assert baseline["lists"]["craftpreview"] == {"1": "default:pick_diamond"}
    assert baseline["moves"] == baseline["crafts"] == 0
    print("main", baseline["lists"]["main"])
    # Exclude the moving world behind the rounded outer corners.
    region = (*pos(10.43, .04), *pos(16.8, 11.6))
    if language == "ru":
        move(pos(.8, 1.75))
        shot("armor")
        move(pos(3.73, 5.15))
        shot("offhand")
    for idx, label in [(1, "crafting"), (2, "settings"), (0, "back")]:
        click(pos(1.725 + 3.45 * idx, 0.45))
        move((40, 45))
        page = shot(label)
        assert page.crop(region).tobytes() == grid.crop(region).tobytes()
        expected = ("sfinv:crafting", "luantorio_inventory:crafting", "luantorio_inventory:mods")[idx]
        assert sample(label) == baseline | {"view": expected}
    if language == "ru":
        drag(main(4), trash)
        del baseline["lists"]["main"]["4"]
        assert sample("creative trash") == baseline | {"discarded": 20}
        return
    click(main(8))  # Repeat with a real stack selected on the client.
    click(pos(3.875, .45))
    move((40, 45))
    shot("held")
    assert sample("held") == baseline | {"view": "luantorio_inventory:crafting"}
    click(pos(1.275, .45))
    assert sample("held return") == baseline
    tap("Escape")
    time.sleep(.25)
    tap("8")
    time.sleep(.25)
    tap("i")
    time.sleep(.4)
    baseline.update(wield=8, item="default:apple 6")
    assert sample("reopened") == baseline

    stacks = baseline["lists"]["main"]

    def check(label, moves, crafts=1, **lists):
        state = sample(label)
        assert state["lists"] == {"main": stacks, **lists}, state
        assert state["moves"] == moves and state["crafts"] == crafts, state
        assert state["item"] == stacks.get("8", "") and state["wield"] == 8

    click(result)
    click(main(32))
    stacks["32"] = "default:pick_diamond"
    check("collected pick", 1)
    click(main(8))
    click(main(25))
    stacks["25"] = stacks.pop("8")
    check("move out of wield slot", 2)
    drag(main(25), main(8))
    stacks["8"] = stacks.pop("25")
    check("drag back to wield slot", 3)
    click(main(8), 3)
    click(main(26))
    stacks["8"] = stacks["26"] = "default:apple 3"
    check("split", 4)
    shift_click(main(17))
    coal = stacks.pop("17")
    check("shift to grid", 5, craft={"1": coal}, craftpreview={"1": "dye:black 4"})
    shift_click(craft(1))
    stacks["17"] = coal
    check("shift back", 6)

    click(main(7))
    click(craft(1))
    click(main(20))
    click(craft(2))
    filled = {"1": stacks.pop("7"), "2": stacks.pop("20")}
    check("manual recipe", 8, craft=filled, craftpreview={"1": "default:clay"})
    move((40, 45))
    shot("water")
    click(result)
    click(main(31))
    stacks["31"] = "default:clay"
    check("replacement", 9, 2, craft={"1": "bucket:bucket_empty"})
    move((40, 45))
    shot("empty")
    drag(main(5), trash)
    del stacks["5"]
    expected = sample("discard 36 cobble")
    assert expected["discarded"] == 36 and expected["lists"] == {
        "main": stacks, "craft": {"1": "bucket:bucket_empty"}}
    click(main(26), 3)
    click(trash)
    stacks["26"] = "default:apple"
    expected["lists"]["main"] = stacks
    expected["discarded"] += 2
    assert sample("discard split stack") == expected
    click(craft(1))
    click(trash)
    del expected["lists"]["craft"]
    expected["discarded"] += 1
    assert sample("discard from grid") == expected
    drag(main(1), trash)
    assert sample("veto protected tool") == expected | {"vetoes": 1}
    move((40, 45))
    shot("discarded")
    print("final main", stacks)


scenarios = []
for width, height, scale, language in [
    (1920, 1080, 1.0, "en"),
    (900, 640, 1.25, "ru"), (900, 640, 1.0, "en"), (900, 640, 1.25, "en"),
    (1200, 820, 1.0, "en"), (1200, 820, 1.25, "en"),
]:
    name = "InvRU" if language == "ru" else f"Inv{width}x{height}s{int(scale * 100)}"
    scenarios.append((name, name, width, height, scale, language))
run(Path(__file__).parent / "inv03_probe", "32748", scenarios, exercise)
