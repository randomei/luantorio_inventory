"""INV-12 native equipment and one-mesh preview checks on a private display."""
import os
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client
from stock_client import click, move, sample_state, shot, tap


def exercise(label, width, height, language):
    time.sleep(.55)
    move((40, 45))
    image = shot("start")
    left = next(x for x in range(width) if image.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y):
        return round(width/2 + unit*(x-8.5)), round(height/2 + unit*(y-5.825))

    points = {"main"+str(i): pos(.8+(i-1) % 8*1.25, 6.55+(i-1)//8*1.25) for i in range(9, 25)}
    for i in range(6):
        points["armor"+str(i+1)] = pos(.8 if i < 4 else 3.73, 1.75+i % 4*1.13)
    points["hand"] = pos(3.73, 5.15)

    def capture(name, hover=None):
        move(points[hover] if hover else (40, 45))
        return shot(name, True)

    state = sample_state()
    print(label, state)
    where = dict(state["at"])
    assert all(v == "main"+k for k, v in where.items())

    def check(event):
        time.sleep(.4)
        s = sample_state()
        print(label, event, s["at"], s["indices"], s["moves"], s["vetoes"], s["children"])
        assert s["at"] == where, (event, s, where)
        return s

    def transfer(item, target, allowed=True):
        source = where[str(item)]
        click(points[source])
        click(points[target])
        move((40, 45))
        if allowed:
            for k, v in where.items():
                if v == target:
                    where[k] = source
            where[str(item)] = target
        s = check(str(item)+" to "+target)
        if not allowed or source in where.values():
            # Release a rejected or swapped stack on the native client.
            tap("Escape")
            time.sleep(.2)
            tap("i")
            time.sleep(.3)
        return s

    def shift_return(item, index):
        client.shift_click(points[where[str(item)]])
        move((40, 45))
        capture("shift-"+str(item))
        where[str(item)] = "main"+str(index)
        return check("Shift return "+str(item))

    if not armor:
        capture("requires-armor", "armor1")
        transfer(9, "armor1", False)
    if not hand:
        capture("requires-hand", "hand")
        transfer(9, "hand", False)
    if not armor and not pack:
        tap("Down")
        time.sleep(.5)
        assert check("skin")["layers"] != state["layers"]
        capture("skin")
    if armor:
        transfer(10, "armor1", False)
        # 3d Armor accepts boots at any index. The presentation follows the element.
        click(points["main14"])
        click(points["armor1"])
        where["14"] = "armor4"
        boots = check("boots at first index")
        assert boots["indices"][0] == 4 and boots["layers"] != state["layers"]
        for i in (11, 12, 13):
            transfer(i, "armor"+str(i-10))
        click(points["main15"])
        click(points["armor6"])
        where["15"] = "armor5"
        assert check("shield at sixth index")["indices"][5] == 5
        capture("equipped")
        transfer(16, "armor6", False)
        bronze = transfer(16, "armor1")
        assert "helmet_bronze" in bronze["layers"][1]
        capture("swapped")
    if hand:
        assert transfer(10, "hand", False)["vetoes"] > 0
        if armor:
            transfer(18, "hand", False)
        transfer(9, "hand")
        capture("pick")
        transfer(17, "hand")
        capture("torch")
        shift_return(17, 1)
    if armor:
        transfer(16, "main11")
        shift_return(12, 2 if hand else 1)
        for i in (13, 14, 15):
            s = transfer(i, "main"+str(i))
        assert s["layers"] == state["layers"]
    capture("removed")
    assert check("removed")["children"]["hand"] == 0
    if armor and hand:
        # Appending equipment to the ring must preserve both original directions.
        client.shift_click(points["main10"])
        where["10"] = "craft1"
        check("shift main to craft")
        client.shift_click(pos(5.15, 1.75))
        where["10"] = "main3"
        check("shift craft to main")
    print("PASS exact wear, metadata, counts and live preview", label)


base = client.ROOT
provider = Path(os.getenv("ARMOR_PATH", client.REPO.parent / "3d_armor")).resolve()
for name, armor, hand, pack in (("combined", True, True, True), ("armor", True, False, False),
                                ("hand", False, True, False), ("pack", False, False, True),
                                ("base", False, False, False)):
    if os.getenv("INV12_CASE") not in (None, name):
        continue
    client.ROOT = base / name
    mods = []
    if armor:
        mods.extend(provider / m for m in ("3d_armor", "armor_steel", "armor_bronze", "shields"))
    if hand:
        mods.append("luantorio_offhand")
    if pack:
        mods.extend(["luantorio_character", "luantorio_character_mtg"])
        if armor:
            mods.append("luantorio_character_3darmor")
    client.run(Path(__file__).parent / "inv12_probe", "32758",
               [(name, "Gear", 1200, 820, 1.25, "ru" if name == "base" else "en")],
               exercise, addons=mods)
