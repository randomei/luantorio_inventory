"""Check inventory icons and measure rendered text on the stock client."""
from pathlib import Path
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from stock_client import click, move, run, sample_state, shot, tap


def exercise(label, width, height, language):
    move((40, 45))
    grid = shot("inventory")
    left = next(x for x in range(width) if grid.getpixel((x, height//2)) == (32, 43, 54))
    unit = (width - 2*left) / 17

    def pos(x, y):
        return round(width / 2 + unit * (x - 8.5)), round(height / 2 + unit * (y - 5.825))

    def icon_colors(x, y, size):
        tile = grid.crop(pos(x, y) + pos(x+size, y+size))
        return len(tile.getcolors(tile.width * tile.height))

    filters = [icon_colors(10.79 + i % 6 * 1.04, .18 + i // 6 * .87, .58) for i in range(12)]
    equipment = [icon_colors(.45, 1.4 + i * 1.13, .7) for i in range(4)]
    controls = [icon_colors(3.38, 4.8, .7), icon_colors(8.34, 2.74, .52),
                icon_colors(14.4, 2.085, .41), icon_colors(15.215, 2.05, .48),
                icon_colors(16.095, 2.04, .5)]
    assert min(filters + equipment + controls) >= 2, (label, filters, equipment, controls)
    if height == 2160:
        # A binary (aliased) tint produces only background and foreground.
        assert min(filters + equipment + controls) > 10, (filters, equipment, controls)
        print(label, "4K icon color counts", filters, equipment, controls)

    click(pos(12, 2.25))
    for char in "ingot":
        tap(char)
    tap("Return")
    time.sleep(.35)
    move((40, 45))
    result = shot("search")
    assert sample_state()["query"] == "ingot"

    def measure(x, y, w, h):
        crop = result.crop(pos(x, y) + pos(x+w, y+h))
        # Bright red channel separates glyphs from the dark control background.
        bounds = crop.getchannel("R").point(lambda p: 255 if p > 128 else 0).getbbox()
        assert bounds, (label, x, y)
        l, t, r, b = bounds
        assert min(l, t, crop.width-r, crop.height-b) > 0, (label, x, y, bounds, crop.size)
        return b-t

    # The inset active tab's gold underline starts at y = .80.
    tabs = [measure(i*3.45, 0, 3.45, .78) for i in range(3)]
    print(label, "unit", round(unit, 1), "tab heights", tabs,
          "Clear", measure(8.07, 4.98, 1.98, .67), "search", measure(10.61, 1.94, 3.54, .63),
          "category", measure(10.61, 2.68, 6.14, .56), "pager", measure(12, 10.7, 3.4, .95))


scenarios = [(f"{h}-{lang}", "Font" + lang, w, h, scale, lang)
             for w, h, scale in [(3840, 2160, 1.66), (2560, 1440, 1.25), (1920, 1080, 1.0),
                                 (900, 640, 1.25)]
             for lang in ("ru", "en")]
run(Path(__file__).resolve().parents[1] / "catalog/inv04_probe", "32752", scenarios, exercise)
