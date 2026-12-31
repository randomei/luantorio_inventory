"""Quick access privileges, toolbar actions and third-party registration."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap


def exercise(label, width, height, language):
    move((40, 45))
    grid = shot("initial", True)
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width-2*left)/17

    def pos(x, y=11.30):
        return round(width/2+unit*(x-8.5)), round(height/2+unit*(y-5.825))

    def check(**expected):
        time.sleep(.25)
        state = sample_state()
        print(label, state)
        for key, value in expected.items():
            assert state[key] == value, (key, value, state)

    check(gift=False, sun=False, demo=False, give=False)
    tap("Down")
    check(gift=True, sun=False)
    tap("Down")
    check(gift=False, sun=True)
    tap("Down")
    check(gift=True, sun=True, time=12000)
    move(pos(.67))
    shot("grant", True)
    click(pos(.67))
    check(gift=True, give=True)
    move((20, 20))
    shot("active", True)
    move(pos(.67))
    shot("revoke", True)
    click(pos(.67))
    check(gift=True, give=False)
    move(pos(1.49))
    shot("morning", True)
    click(pos(1.49))
    check(time=6000, give=False)
    click(pos(5.17, .45))
    check(gift=False, sun=False)
    click(pos(1.72, .45))
    check(gift=True, sun=True)
    tap("Down")
    check(sun=False, demo=True, time=12000)
    click(pos(1.49))
    check(calls=1)
    tap("Down")
    check(gift=False, sun=False, demo=False, give=False)
    tap("Down")
    check(more=True, last=False)
    click(pos(.67 + 11 * .82))
    check(more=True, last=True)
    click(pos(1.49))
    check(calls=14)
    click(pos(.67 + 11 * .82))
    check(more=True, last=False)
    tap("Down")
    check(gift=True, more=False, give=False)
    tap("Down")
    check(gift=False, give=False)


run(Path(__file__).parent / "invquick_probe", "32767",
    [(lang, "Quick"+lang, 1920, 1080, 1.0, lang) for lang in ("en", "ru")],
    exercise, luantorio=False)
