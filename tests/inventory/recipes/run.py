"""INV-05 checks the same index on two cold starts and across client sessions."""
from pathlib import Path
import re
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client


def exercise(label, width, height, language):
    client.move((40, 45))
    grid = client.shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def click(x, y):
        client.click((round(width / 2 + unit * (x - 8.5)), round(height / 2 + unit * (y - 5.825))))

    def check(page, view="sfinv:crafting"):
        state = client.sample_state()
        assert state["page"] == page and state["view"] == view, state
        print(label, view, "page", page, "verified", state["total"], "recipes and unchanged sources")

    check(1)
    click(16.14, 11.17)
    check(2)
    click(3.875, .45)
    check(2, "luantorio_inventory:crafting")
    click(16.14, 11.17)
    check(3, "luantorio_inventory:crafting")
    client.tap("Escape")
    time.sleep(.25)
    client.tap("i")
    time.sleep(.35)
    check(3, "luantorio_inventory:crafting")


base = client.ROOT
digests = []
for number, sessions in enumerate([["first", "reconnect"], ["cold"]], 1):
    client.ROOT = base / str(number)
    client.run(Path(__file__).parent / "inv05_probe", "32751",
               [(label, "Recipes", 1200, 820, 1.0, "en") for label in sessions],
               exercise, addons=("luantorio_warfare",))
    log = client.LOG.read_text()
    assert log.count("[luantorio_inventory] Indexed ") == 1
    for line in log.splitlines():
        if "INV05 PASS" in line:
            print(line.split("INV05 ")[1])
    digests.append(re.search(r"INV05 digest (\w+)", log)[1])
assert digests[0] == digests[1]
print("PASS stable recipe IDs across cold starts", digests[0])
print("COMPLETE")
