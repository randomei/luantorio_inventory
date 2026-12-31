# Inventory font scaling

[Workspace](../../../docs/architecture/inventory.md#native-workspace) · [Client checks](run.py) · [Original 4K measurements](evidence/before.txt) · [Updated measurements](evidence/results.txt)

Stock Luanti 5.18.1 Linux clients ran in English and Russian against a disposable Minetest Game world on 2026-12-27. The test used the default client font, a private KWin/Xwayland display and software rendering. No system or player settings were changed.

| Client window | GUI scale | Inventory tab, EN / RU | Clear, EN / RU | Result |
| --- | ---: | ---: | ---: | --- |
| 3840 × 2160 before | 1.66 | 18 / 18 px | 15 / 14 px | Baseline |
| 3840 × 2160 | 1.66 | 25 / 25 px | 19 / 18 px | Passed |
| 2560 × 1440 | 1.25 | 18 / 18 px | 15 / 14 px | Passed |
| 1920 × 1080 | 1.00 | 15 / 15 px | 12 / 12 px | Passed |
| 900 × 640 | 1.25 | 18 / 18 px | 15 / 14 px | Passed |

The measurements are visible glyph heights in client pixels. The driver submits `ingot`, checks that the server received the query and verifies the bright text stays inside the bounds of all four tabs, Clear, search, the category count and the page counter. The [small Russian window](evidence/small-ru.png) leaves little space around Инвентарь and Очистить. Other client fonts, custom font sizes and physical monitor DPI can affect the result.

## 4K comparison

Both crops show the same area at the original pixel size.

Before

![Original tabs](evidence/tabs-before.png)

After

![Updated tabs](evidence/tabs-after.png)

Full captures in [English](evidence/4k-en.png) and [Russian](evidence/4k-ru.png).

Run `tests/inventory/fonts/run.sh` from the repository root with the [catalog runner prerequisites](../catalog/README.md). The runner uses loopback port 32752 and a 4096 × 2304 virtual display. It prints the temporary output directory. The baseline was captured before the font update.

## Interface icons

On 2026-12-28 the stock Luanti 5.18.1 client passed all eight [display checks](evidence/icons/displays.txt) at the resolutions and GUI scales above. The virtual display used software rendering. The client used its default texture filtering. The [4K Russian inventory](evidence/icons/4k-ru.png) shows all eleven built-in filters and the test provider's Stairs and Slabs icon in the last position.

[Before](evidence/icons/filters-before.png) · [After](evidence/icons/filters-after.png) · [Search controls](evidence/icons/controls.png) · [Equipment](evidence/icons/armor.png) · [Crafting](evidence/icons/crafting.png)

- Checked the rendered category buttons, armor and offhand slots, crafting arrow and search controls. The old tint reduced a smooth gear to two colors including the background. The updated gear crop contained 208 colors. The 4K regression check requires more than ten colors per sampled icon to catch binary edges.
- Compared the [updated English search](evidence/icons/4k-en.png) with the [earlier 4K capture](evidence/4k-en.png) using ImageMagick absolute error. The catalog grid (`1036x1200+2260+662`) and main inventory including the hotbar (`1620x790+560+1121`) each had zero changed pixels.
- [Catalog interactions](evidence/icons/catalog.txt) passed in both languages and on reconnect. Verified the [active gear and tooltip](evidence/icons/components.png), extension category, search, clearing, repeated paging, selection and tab changes. The overflow control for more than twelve categories was exported but was outside this fixture.

Run [the exporter](https://github.com/randomei/luantorio/blob/main/tools/generate_inventory_icons.sh) with Bash and librsvg's `rsvg-convert` to regenerate the 22 packaged textures and the separate test provider texture. Repeated export with librsvg 2.63.5 produced identical files. Run `tests/inventory/fonts/run.sh` and `tests/inventory/catalog/run.sh` to repeat the checks. The add-on itself requires no graphics tools.
