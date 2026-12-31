"""Stock client checks for INV-10 preparation and INV-11 session lifetime."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shift_click, shot, tap

INV, BOOK = "sfinv:crafting", "luantorio_inventory:crafting"
GOLD, STICK, COPPER = "default:gold_ingot", "default:stick", "default:copper_ingot"
GEAR, BLANK = "inv10_probe:gear", "inv10_probe:blank"
EN, OFF, HIDE = "enabled", "disabled", "hidden"


def triple(n):
    suffix = " " + str(n) if n > 1 else ""
    return {"1": GOLD + suffix, "2": STICK + suffix, "3": STICK + suffix}


def exercise(label, width, height, language):
    def check(event, **expected):
        time.sleep(.25)
        s = sample_state()
        print(event, *(s[k] for k in ("phase", "tab", "recipe", "place", "max", "mode", "left", "crafts",
                                     "grid", "preview", "held")))
        for key, value in expected.items():
            assert s[key] == value, (event, key, value, s)
        return s

    def phase(i, **expected):
        move((40, 45))
        tap("Down")
        time.sleep(.4)
        return check("phase", phase=i, **expected)

    def capture(name, point=(40, 45)):
        move(point)
        return shot(name, True)

    image = capture("start")
    left = next(x for x in range(width) if image.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2 + unit*(x-8.5)), round(height/2 + unit*(y-5.825))

    if label == "cancelled":
        time.sleep(2.1)
        check("disconnect cancelled queued refill", phase=23, interrupted=3, selected=False,
              grid=False, pending=False, tab=INV)
        phase(24, max=OFF, preview="", grid={"1": COPPER})
        capture("invalid", pos(7.22, 5.31))
        return
    if label in ("restart", "reconnect"):
        check(label, tab=INV, grid=triple(2), selected=False, mode=False, max=OFF,
              preview=GEAR+" 2", recipe=False)
        if label == "reconnect":
            phase(19, mode="max", left=2)
        else:
            for i, selection, grid in ((20, False, False), (21, "single", {"1": COPPER}),
                                       (22, "triple", triple(1)), (23, "triple", False)):
                phase(i, mode="ordinary", selected="triple", preview=GEAR+" 2")
                capture("before-"+str(i))
                shift_click(pos(9.55, 3))
                time.sleep(.25 if i == 23 else .85)
                s = check("interrupt", selected=selection, grid=grid, pending=i == 23,
                          interrupted=min(i-19, 3), held="", crafts=i-19)
                if i == 22:
                    assert s["mode"] == "max" and s["left"] == 1
        return

    imax, place, bmax, output = pos(7.22, 5.31), pos(7.03, 6.03), pos(9.33, 6.03), pos(9.55, 3)
    refresh = pos(8.60, 1.55)
    book = pos(3.875, .45)

    def choose(kind):
        s = sample_state()
        order = s["order"]
        diff = order.index(kind) - order.index(s["recipe"])
        for _ in range(abs(diff)):
            click(pos(6.94 if diff < 0 else 9.74, 2.34))
        return check("choose", tab=BOOK, recipe=kind)

    def collect(n, result=GEAR+" 2"):
        click(output)
        check("native result", held=result, crafts=n)
        capture("held-"+str(n), pos(2.05, 7.8))
        click(pos(2.05, 7.8))
        capture("placed-"+str(n))
        check("deposited", held="", crafts=n)

    check("free valid", refresh=False, tab=INV, max=OFF, place=HIDE, selected=False, preview=GEAR+" 2")
    capture("free", imax)
    click(imax)
    check("free disabled", grid={"1": COPPER}, selected=False, moves=0)
    click(book)
    click(pos(12, 2.25))
    for ch in "probe":
        tap(ch)
    tap("Return")
    time.sleep(.36)
    i = sample_state()["shown"].index(GEAR)
    click(pos(11.08+i*1.04, 3.79))
    for k in ("cooking", "constructing"):
        s = choose(k)
        assert s["max"] == s["place"] == HIDE
    choose("triple")
    check("missing", max=OFF, place=EN)
    capture("missing", place)
    click(bmax)
    check("disabled", moves=0, grid={"1": COPPER}, selected=False, tab=BOOK)
    click(pos(8.9, 1.43))
    check("uses", focus=True, recipe="triple")
    click(place)
    check("all virtual", tab=INV, grid=False, main={"1": COPPER}, pink=True,
          selected="triple", max=OFF, preview="")
    capture("virtual")
    click(book)
    phase(1, max=OFF, place=OFF)
    capture("both", bmax)
    phase(2, max=OFF, place=OFF)
    capture("blocked", place)
    phase(3, max=EN, place=EN)
    capture("enabled")
    phase(4, tab=BOOK, max=OFF, place=EN, grid={"1": COPPER})
    click(place)
    check("partial", tab=INV, grid={"1": GOLD}, main={"2": COPPER}, pink=True,
          selected="triple", max=OFF, preview="")
    capture("partial")
    click(refresh)
    check("no sticks, copper alternative available", selected="triple", refresh=True,
          grid={"1": GOLD}, main={"2": COPPER}, preview="")
    click(book)
    phase(5, max=EN, place=EN)
    click(place)
    check("place", tab=INV, grid=triple(1), mode="ordinary", selected="triple", max=EN,
          crafts=0, preview=GEAR+" 2", main={"1": GOLD+" 2", "2": STICK+" 4", "3": COPPER})
    collect(1)
    check("replenished", grid=triple(1), mode="ordinary", main={"1": GOLD, "2": STICK+" 2",
          "3": COPPER, "10": GEAR+" 2"})
    for i, reason in ((6, "conflict"), (7, "short")):
        before = phase(i, max=OFF)
        capture(reason, imax)
        click(imax)
        assert check(reason+" disabled") == before
        assert before["refresh"]
        click(refresh)
        if i == 6:
            assert check("refresh conflict") == before
    check("refresh partial", refresh=True, selected="triple", grid={"1": GOLD, "2": STICK},
          main={"2": COPPER}, pink=True, preview="")
    capture("refresh-partial", refresh)
    phase(8, max=EN, pink=True, refresh=True, main={"1": STICK})
    capture("combined", imax)
    click(refresh)
    check("refresh complete", selected="triple", refresh=False, pink=False,
          grid=triple(1), main=False, preview=GEAR+" 2")
    capture("refresh-complete")
    phase(9, max=OFF, mode="ordinary", grid={"1": GOLD})
    phase(10, max=EN)
    click(imax)
    check("inventory max", mode="max", left=3, grid=triple(3), main=False, crafts=1)
    capture("batch")
    collect(2)
    phase(11, mode="max", grid=triple(2), left=2)
    phase(12, mode="max", grid=triple(3), left=2)
    shift_click(output)
    time.sleep(.6)
    done = check("bounded shift", mode=False, selected=False, max=OFF, grid=triple(1),
                 preview=GEAR+" 2", crafts=4, held="", pink=False)
    assert GEAR+" 4" in done["main"].values()
    capture("leftovers")
    phase(13)
    click(book)
    check("book retained", recipe="triple", max=EN, place=EN)
    click(bmax)
    check("book max", tab=INV, mode="max", left=3, grid=triple(3), main=False, crafts=4)
    shift_click(output)
    time.sleep(.6)
    check("shift all", held="", mode=False, grid=False, crafts=7, max=OFF)
    phase(14)
    click(book)
    choose("single")
    click(bmax)
    check("one", tab=INV, selected="single", mode="max", left=1, grid={"1": COPPER})
    collect(8)
    check("finished one", mode=False, max=OFF, grid=False)
    phase(15, mode="ordinary", grid=triple(3))
    shift_click(output)
    time.sleep(.65)
    s = check("multiple then partial", held="", mode="ordinary", max=OFF, crafts=11, pink=True)
    assert sorted(s["grid"].values()) == sorted([GOLD, STICK]) and GEAR+" 6" in s["main"].values()
    phase(16, mode="ordinary", preview=BLANK)
    collect(12, BLANK)
    s = check("bucket returned", mode="ordinary", preview=BLANK, grid={"1":"bucket:bucket_water","2":"default:sand"})
    assert "bucket:bucket_empty" in s["main"].values()
    phase(17, mode="max", left=3)
    collect(13)
    tap("Escape")
    time.sleep(.25)
    tap("i")
    check("reopen", mode="max", grid=triple(2), left=2)
    phase(18, mode="max", left=2, tab=BOOK)
    print("PASS controls, stale clicks, replenishment, replacement, repeated native crafts and finite batches")


fixture = Path(__file__).parent / "inv10_probe"
client.run(fixture, "32757", [(name, "Batch", 1920, 1080, 1.0, "en") for name in ("first", "reconnect")], exercise)
client.run(fixture, "32757", [(name, "Batch", 1920, 1080, 1.0, "en")
                            for name in ("restart", "cancelled")], exercise, restart=True)
