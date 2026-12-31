"""Native catalog clicks with privilege changes during one live session."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap

INV, BOOK = "sfinv:crafting", "luantorio_inventory:crafting"
TORCH, BAKED, PICK = "default:torch", "invgive_probe:baked", "default:pick_steel"


def exercise(label, width, height, language):
    move((40, 45))
    image = shot("start")
    left = next(x for x in range(width) if image.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def hit(x, y):
        click((round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))))

    def check(event, tab=INV, **expected):
        time.sleep(.2)
        s = sample_state()
        print(event, s["tab"], s["phase"], s["give"], s["creative"], s["totals"], s["hand"], s["book"])
        assert s["tab"] == tab and (s["totals"] or {}) == totals, s
        for key, value in expected.items():
            assert s[key] == value, (key, value, s)
        return s

    def search(query):
        hit(14.605, 2.29)
        hit(12, 2.25)
        for ch in query:
            tap(ch)
        tap("Return")
        time.sleep(.3)

    def pick(item):
        i = sample_state()["items"].index(item)
        hit(11.08+i%6*1.04, 3.79+i//6*1.04)
        move((40, 45))

    def advance(i):
        tap("Down")
        time.sleep(.4)
        return check("privileges", phase=i, give=i == 1 or i >= 4, creative=i >= 3)

    totals = {}
    search("torch")
    pick(TORCH)
    initial = check("ordinary torch", give=False, creative=False)
    assert advance(1)["marker"] == initial["marker"]
    pick(TORCH)
    totals[TORCH] = 99
    check("give only", book=False, selected=TORCH)
    search("baked")
    pick(BAKED)
    totals[BAKED] = 17
    check("cooking item", book=False)
    hit(3.87, .45)
    pick(BAKED)
    check("give browsing", BOOK, book=BAKED)
    hit(1.3, .45)
    rendered = check("return")
    assert advance(2)["marker"] == rendered["marker"]
    pick(BAKED)
    check("revocation opens recipe", BOOK, book=BAKED)
    hit(1.3, .45)
    advance(3)
    search("pickaxe")
    pick(PICK)
    totals[PICK] = 1
    check("creative tool")
    shot("granted", True)
    hit(3.87, .45)
    pick(PICK)
    check("creative browsing", BOOK, book=PICK)
    hit(1.3, .45)
    search("torch")
    totals = {TORCH: 98, "default:stone": 31*99}
    advance(4)
    pick(TORCH)
    check("no partial grant", notice=True)
    shot("full", True)
    totals = {}
    advance(5)
    pick(TORCH)
    totals[TORCH] = 11
    check("both privileges, matching Offhand", hand="default:torch 99", notice=False)
    pick(TORCH)
    totals[TORCH] += 99
    check("one more click", hand="default:torch 99")
    print("PASS Inventory grants only, privilege changes, capacity, exact grid and Crafting")


run(Path(__file__).parent / "invgive_probe", "32760", [("en", "Grant", 1200, 820, 1.25, "en")],
    exercise, addons=["luantorio_offhand"])
