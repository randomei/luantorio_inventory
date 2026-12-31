"""Run identical read-only player planner checks with and without Offhand."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import stock_client as client


def exercise(label, width, height, language):
    state = client.sample_state()
    assert state["offhand"] == (label == "offhand")
    assert state["crafts"] == 2
    for line in client.LOG.read_text().splitlines():
        if "INV07 PASS " in line:
            print(line.split("INV07 ")[1])


base = client.ROOT
for label, addons in (("base", ()), ("offhand", ("luantorio_offhand",))):
    client.ROOT = base / label
    client.run(Path(__file__).parent / "inv07_probe", "32754", [
        (label, "Planner", 1200, 820, 1.0, "en"),
    ], exercise, addons=addons)
