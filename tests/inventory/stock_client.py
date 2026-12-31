"""Shared workspace and catalog client driver on the private X server created by run.sh."""
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import time

from PIL import Image
from Xlib import X, XK, display, error
from Xlib.ext import xtest

ROOT = Path(os.environ["INV_ROOT"])
if not __debug__ or os.environ["DISPLAY"] != ":" + (ROOT / "display").read_text().strip():
    raise RuntimeError("Run through run.sh with assertions enabled on the private display")
GAME = Path(os.getenv("MTG_PATH", Path.home() / ".minetest/games/minetest_game")).resolve()
D = display.Display()
INVENTORY = Path(__file__).resolve().parents[2]
REPO = INVENTORY.parent / "luantorio"


def setup(fixture, tag, port, addons, inventory, luantorio=True):
    global PORT, SERVER, WORLD, LOG
    PORT = os.getenv("LUANTI_TEST_PORT", port)
    SERVER = ROOT / "server"
    WORLD = ROOT / "world"
    LOG = ROOT / "server.log"

    (SERVER / "games").mkdir(parents=True)
    (SERVER / "games/minetest_game").symlink_to(GAME)
    shutil.copytree(fixture, WORLD / "worldmods" / fixture.name)

    if luantorio:
        (WORLD / "worldmods/luantorio").symlink_to(REPO)
    if inventory:
        (WORLD / "worldmods/luantorio_inventory").symlink_to(INVENTORY)
    for mod in addons:
        source = REPO / "addons" / mod  # Also accept an absolute path for third-party providers.
        (WORLD / "worldmods" / source.name).symlink_to(source)
    (WORLD / "world.mt").write_text("gameid = minetest\nbackend = sqlite3\nmod_storage_backend = sqlite3\n"
                                  "auth_backend = sqlite3\nplayer_backend = sqlite3\n")
    (SERVER / "config").write_text("bind_address = 127.0.0.1\nserver_announce = false\nmg_name = singlenode\n"
                                  f"{tag.lower()}_disposable_world = true\n"
                                  "enable_damage = false\nstatic_spawnpoint = 0,1,0\ntime_speed = 0\n"
                                  "dedicated_server_step = 0.03\n")


def start(user, log, args, lang="en"):
    locale = "ru_RU.UTF-8" if lang == "ru" else "en_US.UTF-8"
    with log.open("wb") as stream:
        return sp.Popen([*args, "--config", str(user / "config"), "--port", PORT,
                         "--logfile", "", "--color", "never"], cwd=ROOT, stdout=stream, stderr=sp.STDOUT,
                        env=os.environ | {"LUANTI_USER_PATH": str(user), "ALSOFT_DRIVERS": "null",
                                          "LANG": locale, "LC_ALL": locale, "LANGUAGE": lang})


def stop(proc):
    if proc.poll() is None:
        proc.terminate()
        proc.wait(timeout=12)


def wait(check, timeout=20):
    end = time.monotonic() + timeout
    while time.monotonic() < end and server.poll() is None:
        value = check()
        if value:
            return value
        time.sleep(.04)
    raise RuntimeError(LOG.read_text()[-2200:])


def window(pid):
    for w in D.screen().root.query_tree().children:
        try:
            prop = w.get_full_property(D.intern_atom("_NET_WM_PID"), 0)
            if prop and prop.value[0] == pid and w.get_attributes().map_state == X.IsViewable:
                return w
        except error.BadWindow:
            continue  # SDL may retire a startup window between X requests.


def tap(key):
    code = D.keysym_to_keycode(XK.string_to_keysym(key))
    for event in (X.KeyPress, X.KeyRelease):
        xtest.fake_input(D, event, code)
        D.sync()
        time.sleep(.055)


def move(point):
    win.warp_pointer(*point)
    D.sync()
    time.sleep(.055)


def click(point, button=1):
    print("click", point, "LMB" if button == 1 else "RMB")
    move(point)
    for event in (X.ButtonPress, X.ButtonRelease):
        xtest.fake_input(D, event, button)
        D.sync()
        time.sleep(.055)
    time.sleep(.115)


def shot(label, hover=False):
    time.sleep(.35 if hover or label in ("armor", "offhand", "inventory") else .16)
    raw = win.get_image(0, 0, width, height, X.ZPixmap, 0xffffffff)
    image = Image.frombytes("RGB", (width, height), raw.data, "raw", "BGRX")
    image.save(user / (label + ".png"))
    return image


def sample_state():
    offset = LOG.stat().st_size
    tap("Up")

    marker = (tag + " sample ").encode()

    def read():
        with LOG.open("rb") as stream:
            stream.seek(offset)
            for line in stream:
                if marker in line and line.endswith(b"\n"):
                    return json.loads(line.split(marker)[1])

    state = wait(read, 3)
    assert state["user"] == name
    return state


def shift_click(point):
    key = D.keysym_to_keycode(XK.string_to_keysym("Shift_L"))
    xtest.fake_input(D, X.KeyPress, key)
    D.sync()
    click(point)
    xtest.fake_input(D, X.KeyRelease, key)
    D.sync()


def drag(source, target):
    print("drag", source, target)
    move(source)
    xtest.fake_input(D, X.ButtonPress, 1)
    D.sync()
    time.sleep(.15)
    move(target)
    xtest.fake_input(D, X.ButtonRelease, 1)
    D.sync()
    time.sleep(.3)


def run(fixture, port, scenarios, exercise, addons=(), restart=False, inventory=True, luantorio=True, server_config=''):
    global tag, server, name, user, width, height, win
    tag = fixture.name.split("_")[0].upper()
    if restart:
        LOG.rename(ROOT / "before-restart.log")
    else:
        setup(fixture, tag, port, addons, inventory, luantorio)
    if server_config:
        with (SERVER / "config").open("a") as stream:
            stream.write(server_config)
    server = start(SERVER, LOG, ["luantiserver", "--world", str(WORLD)])
    try:
        wait(lambda: "listening on 127.0.0.1:" in LOG.read_text())
        for label, name, width, height, scale, language in scenarios:
            user = ROOT / label
            user.mkdir()
            (user / "config").write_text(f"screen_w = {width}\nscreen_h = {height}\ngui_scaling = {scale}\n"
                                        "enable_sound = false\nfullscreen = false\nfps_max = 40\nvsync = false\n"
                                        f"language = {language}\nenable_clouds = false\ntooltip_show_delay = 200\n")
            offset = len(LOG.read_text())
            client = start(user, user / "client.log", ["luanti", "--go", "--address", "127.0.0.1", "--name", name], language)
            try:
                win = wait(lambda: window(client.pid))
                wait(lambda: f"{tag} ready {name}" in LOG.read_text()[offset:])
                win.set_input_focus(X.RevertToParent, X.CurrentTime)
                D.sync()
                g = win.get_geometry()
                assert (g.width, g.height) == (width, height)
                time.sleep(.55)
                tap("F2")
                tap("i")
                exercise(label, width, height, language)
                assert "ERROR[" not in (user / "client.log").read_text()
                print("PASS", label)
            finally:
                stop(client)
    finally:
        stop(server)
    assert "ERROR[" not in LOG.read_text()
    print("COMPLETE")
