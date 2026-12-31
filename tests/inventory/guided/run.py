"""INV-09 guided crafting on the stock client."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap

INV, BOOK = "sfinv:crafting", "luantorio_inventory:crafting"
TORCH, COAL, STICK = "default:torch", "default:coal_lump", "default:stick"
GOLD, GEAR = "default:gold_ingot", "inv09_probe:gear"


def exercise(label, width, height, language):
    def capture(name):
        move((40, 45))
        return shot(name, hover=True)

    grid = capture("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width/2 + unit*(x-8.5)), round(height/2 + unit*(y-5.825))

    def check(event, **expected):
        s = sample_state()
        print(event, s["view"], "moves", s["moves"], "crafts", s["crafts"], "opens", s["opens"],
              "grid", s["grid"], "raw", s["raw"], "preview", s["preview"], "icons", s.get("icons"), "main", s["main"])
        for k, v in expected.items():
            assert s[k] == v, (event, k, v, s)
        assert not s["result"]
        return s

    def search(text):
        click(pos(14.605, 2.29))
        click(pos(12, 2.25))
        for char in text:
            tap(char)
        tap("Return")
        time.sleep(.28)

    def pick(name):
        items = sample_state()["shown"]
        i = items.index(name)
        click(pos(11.08 + i%6*1.04, 3.79 + i//6*1.04))
        time.sleep(.2)

    def collect(destination, crafts):
        click(output)
        # Wait for the server to craft and for the client to receive the
        # native cursor stack before sending the separate placement click.
        held = sample_state()
        assert held["crafts"] == crafts and held["result"] == {"1": GEAR + " 2"}, held
        print("native craftresult", held["result"], "crafts", crafts)
        time.sleep(.4)
        click(destination)

    search("torch")
    pick(TORCH)
    tap("Down")
    time.sleep(.3)
    start = check("partial", view=INV, grid={"1": COAL}, mode="ordinary", icons=[4], preview="", pink=True)
    assert start["raw"] == "dye:black 4"
    selected = start["selected"]
    grid = capture("partial")
    slot, source, output = pos(5.15, 3), pos(.8, 6.55), pos(9.55, 3)
    move(slot)
    shot("missing", True)
    move(pos(5.45, 2.7))
    shot("hover", True)
    move(output)
    shot("output", True)

    def backing(image):
        return [(x, y) for x in range(pos(4.65, 2.5)[0], pos(5.65, 3.5)[0])
                for y in range(pos(4.65, 2.5)[1], pos(5.65, 3.5)[1])
                if image.getpixel((x, y)) == (120, 226, 237)]

    xs, ys = zip(*backing(grid))
    l, r, t, b = min(xs), max(xs), min(ys), max(ys)
    cx, cy = (l + r)//2, (t + b)//2
    print(label, "unit", round(unit, 2), "book bounds", (l, t, r, b))
    assert abs(r-l+1-unit*.4) < 2 and abs(b-t+1-unit*.4) < 2
    opens, moves = 0, start["moves"]
    tab = pos(1.275, .45)

    def partial(event):
        check(event, selected=selected, mode="ordinary", view=INV, moves=moves, opens=opens, icons=[4],
              crafts=0, main=start["main"], grid={"1": COAL}, preview="", pink=True, available=False)

    click(output)
    partial("unavailable")
    for edge, point in [("center", (cx, cy)), ("left", (l+1, cy)), ("bottom", (cx, b-1))]:
        for held in (False, True):
            if held:
                click(source)
                if edge == "center":
                    move(point)
                    shot("held", True)
            click(point)
            opens += 1
            s = check("book " + edge + " held=" + str(held), view=BOOK, selected=selected, mode="ordinary",
                      main=start["main"], grid={"1": COAL}, moves=moves, opens=opens, crafts=0, preview="")
            assert s["current"]["name"] == STICK and s["current"]["recipe"]
            if opens == 1:
                capture("book")
            click(tab)
            partial("returned")
            if held:
                tap("Escape")
                time.sleep(.2)
                tap("i")
                time.sleep(.32)
                partial("reopened")

    for edge, point, button in [("stack", slot, 1), ("left", (l-2, cy), 1),
                                ("below", (cx, b+2), 1), ("single", slot, 3)]:
        click(point)
        partial("empty " + edge)
        click(source)
        click(point, button)
        moves += 1
        if button == 3:
            click(source)
        assert not backing(capture(edge))
        main = {"2": GOLD + " 2"}
        if button == 3:
            main["1"] = STICK + " 4"
        check("placed " + edge, preview=TORCH + " 4", available=True, selected=selected, grid={"1": COAL,
              "4": STICK if button == 3 else STICK + " 5"}, main=main, icons=None, view=INV,
              opens=opens, moves=moves, pink=False, crafts=0)
        click(slot)
        click(source)
        moves += 1
        assert backing(capture("restored"))
        partial("removed " + edge)
    click(output)
    partial("final unavailable")
    print("PASS boundaries", label, opens, "opens", moves-start["moves"], "native moves")
    if label != "large":
        return

    # Incorrect ingredient and occupied empty cell are independently removable.
    extra, gold = pos(6.4, 1.75), pos(2.05, 6.55)
    click(gold)
    click(slot)
    capture("incompatible")
    check("incompatible", conflict=True, selected=selected, preview="", icons=None, pink=True)
    click(slot)
    click(gold)
    click(source)
    click(slot)
    click(gold)
    click(extra)
    capture("extra")
    check("extra", conflict=True, selected=selected, preview="", icons=None, pink=True)
    click(extra)
    click(gold)
    check("corrected", conflict=False, selected=selected, preview=TORCH + " 4", available=True)
    click(slot)
    click(source)

    search("probe")
    pick("inv09_probe:blank")
    capture("unknown")
    check("unknown", notice=True, view=INV, selected=selected, grid={"1": COAL}, main=start["main"])
    for item, family in [("casing", "constructing"), ("baked", "cooking")]:
        pick("inv09_probe:" + item)
        s = check(item, view=BOOK, selected=selected, grid={"1": COAL}, main=start["main"])
        assert s["current"]["recipe"].startswith(family + ":")
        capture(item)
        click(tab)

    tap("Down")
    time.sleep(.3)
    full = check("full", icons=[4])
    pick(GEAR)
    s = check("blocked replacement", view=BOOK, selected=selected, mode="ordinary",
              grid={"1": COAL}, main=full["main"])
    assert s["current"]["recipe"] == start["ids"][0]["id"]
    click(tab)
    check("blocked return", view=INV, icons=[4], selected=selected, grid={"1": COAL}, main=full["main"])
    tap("Down")
    time.sleep(.3)

    pick(GEAR)
    ids = start["ids"]
    assert [r["family"] for r in ids] == ["manual", "manual", "constructing"]
    step = [pos(5.05, 5.32), pos(5.98, 5.32)]

    def alternative(i):
        s = check("alternative " + str(i), view=INV, selected=ids[i]["id"], mode="ordinary",
                  preview=GEAR + " 2", available=True, crafts=0)
        assert s["grid"] == ({"1": GOLD, "2": STICK} if ids[i]["n"] == 2 else {"1": GOLD})
        return s

    alternative(0)
    capture("manual")
    for i in [1, 0, 1]:
        click(step[i])
        alternative(i)
    before = sample_state()
    click(step[1])
    s = check("machine alternative", view=BOOK, selected=ids[1]["id"], grid=before["grid"], main=before["main"])
    assert s["current"]["recipe"] == ids[2]["id"]
    click(tab)
    if ids[1]["n"] == 1:
        click(step[0])
    both = alternative(next(i for i in (0, 1) if ids[i]["n"] == 2))
    empty = next(i for i in range(1, 9) if str(i) not in both["main"])
    click(extra)
    click(pos(.8 + (empty-1)*1.25, 6.55))
    capture("same-output")
    click(output)
    check("same output different recipe", selected=both["selected"], raw=GEAR + " 2",
          preview="", crafts=0, grid={"1": GOLD}, icons=[2], pink=True)
    click(pos(.8 + (empty-1)*1.25, 6.55))
    click(extra)
    check("restored alternative", selected=both["selected"], preview=GEAR + " 2", available=True)
    collect(pos(2.05, 7.8), 1)
    s = check("guided collection", selected=both["selected"], grid={"1": GOLD, "2": STICK},
              pink=False, preview=GEAR + " 2", crafts=1, icons=None)
    assert s["main"]["10"] == GEAR + " 2"
    click(pos(9.06, 5.31))
    check("clear", selected=False, grid=False, pink=False, preview="", icons=None)
    s = sample_state()
    gold_index = next(int(i) for i, stack in s["main"].items() if stack.startswith(GOLD))
    click(pos(.8 + (gold_index-1)*1.25, 6.55))
    click(pos(5.15, 1.75))
    check("free recipe", preview=GEAR + " 2", selected=False)
    collect(pos(.8, 7.8), 2)
    s = check("free collection", selected=False, crafts=2)
    assert s["main"]["9"] == GEAR + " 2"
    capture("free")
    print("PASS conflicts, routes, exact alternatives, same-output guard and free crafting")

    tap("Down")
    time.sleep(.3)
    search("wood")
    pick("default:wood")
    wood = check("available wood", view=INV, grid={"1": "default:tree"},
                 preview="default:wood 4", available=True, crafts=2)
    index = wood["alternatives"].index(wood["selected"])
    assert index > 0
    capture("preferred")
    click(step[0])
    check("explicit unavailable alternative", selected=wood["alternatives"][index-1], preview="", icons=[1])
    pick("default:wood")
    restored = check("reselect available wood", selected=wood["selected"], preview="default:wood 4")
    click(pos(3.875, .45))
    pick("default:wood")
    book = check("read-only preference", view=BOOK, selected=wood["selected"], grid=wood["grid"],
                 main=restored["main"], moves=restored["moves"], crafts=2)
    assert book["current"]["recipe"] == wood["selected"]
    capture("preferred-book")
    click(tab)
    search("probe")
    pick("inv09_probe:panel")
    panel = check("best partial", grid={"1": "inv09_probe:blank", "2": STICK}, icons=[3],
                  preview="", view=INV, crafts=2)
    assert panel["selected"] == panel["alternatives"][1]
    capture("preferred-partial")
    print("PASS ready recipe, exact override, read-only grid supplies and best partial with repeated group")


scenarios = [("large", "Large", 1200, 820, 1.25, "en"),
             ("wide", "Wide", 1200, 820, 1.0, "en"),
             ("small125", "Small125", 900, 640, 1.25, "en"),
             ("small", "Small", 900, 640, 1.0, "en")]
run(Path(__file__).parent / "inv09_probe", "32756", scenarios, exercise)
