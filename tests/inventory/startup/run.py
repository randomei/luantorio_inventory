"""Run INV-02 with two real loopback clients, saved players and isolated conflict worlds."""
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
INVENTORY = Path(__file__).resolve().parents[3]
REPO = INVENTORY.parent / "luantorio"
GAME = Path(os.getenv("MTG_PATH", Path.home() / ".minetest/games/minetest_game")).resolve()
PORT = os.getenv("LUANTI_TEST_PORT", "32747")
SERVER = ROOT / "server"
D = display.Display()
(SERVER / "games").mkdir(parents=True)
(SERVER / "games/minetest_game").symlink_to(GAME)
clients = []


def start(user, log, args):
    with log.open("wb") as stream:
        return sp.Popen([*args, "--config", str(user / "config"), "--port", PORT,
                         "--logfile", "", "--color", "never"], cwd=ROOT, stdout=stream, stderr=sp.STDOUT,
                        env=os.environ | {"LUANTI_USER_PATH": str(user), "ALSOFT_DRIVERS": "null"})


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
    raise RuntimeError(log.read_text()[-2400:])


def event(message, offset=0):
    wait(lambda: "INV02 " + message in log.read_text()[offset:])
    print(message)


def boot(mode, conflict=None):
    global log, server
    world = ROOT / (conflict or "world")
    mods = world / "worldmods"
    if not world.exists():
        mods.mkdir(parents=True)
        (world / "world.mt").write_text("gameid = minetest\nbackend = sqlite3\nmod_storage_backend = sqlite3\n"
                                       "auth_backend = sqlite3\nplayer_backend = sqlite3\n")
        (mods / "luantorio").symlink_to(REPO)
        (mods / "luantorio_inventory").symlink_to(INVENTORY)
        if conflict:
            path = Path(os.environ.get(conflict.upper() + "_PATH", REPO.parent / conflict)).resolve()
            assert (path / "mod.conf").is_file(), path
            (mods / conflict).symlink_to(path)
        else:
            shutil.copytree(Path(__file__).parent / "inv02_pages", mods / "inv02_pages")
    elif mode == "disabled":
        (mods / "luantorio_inventory").unlink()
    (SERVER / "config").write_text("bind_address = 127.0.0.1\nserver_announce = false\nmg_name = singlenode\n"
                                  f"inv02_fixture = {mode}\nenable_damage = false\nstatic_spawnpoint = 0,1,0\n"
                                  "time_speed = 0\ndedicated_server_step = 0.03\n")
    log = ROOT / ((conflict or mode) + ".log")
    server = start(SERVER, log, ["luantiserver", "--world", str(world)])
    if conflict:
        try:
            assert server.wait(timeout=15) != 0
            reason = f"luantorio_inventory conflicts with {conflict}. Enable only one inventory replacement."
            assert reason in log.read_text(), log.read_text()[-1200:]
            print("PASS", reason)
        finally:
            stop(server)
    else:
        wait(lambda: "listening on 127.0.0.1:" in log.read_text())


def window(pid):
    for w in D.screen().root.query_tree().children:
        try:
            prop = w.get_full_property(D.intern_atom("_NET_WM_PID"), 0)
            if prop and prop.value[0] == pid and w.get_attributes().map_state == X.IsViewable:
                return w
        except error.BadWindow:
            continue  # SDL may retire its startup window between X requests.


def focus(w):
    w.configure(stack_mode=X.Above)
    w.set_input_focus(X.RevertToParent, X.CurrentTime)
    w.warp_pointer(550, 390)
    D.sync()
    time.sleep(.2)


def connect(name, label):
    user = ROOT / name
    user.mkdir(exist_ok=True)
    (user / "config").write_text("screen_w = 1100\nscreen_h = 780\ngui_scaling = 1\n"
                                "enable_sound = false\nfullscreen = false\nfps_max = 40\nvsync = false\n"
                                "language = en\nenable_clouds = false\n")
    offset = len(log.read_text())
    proc = start(user, ROOT / (label + ".log"), ["luanti", "--go", "--address", "127.0.0.1", "--name", name])
    clients.append(proc)
    w = wait(lambda: window(proc.pid))
    event(name + " ready", offset)
    focus(w)
    time.sleep(.45)
    return proc, w


def tap(key):
    code = D.keysym_to_keycode(XK.string_to_keysym(key))
    for k in (X.KeyPress, X.KeyRelease):
        xtest.fake_input(D, k, code)
        D.sync()
        time.sleep(.07)
    time.sleep(.3)


def click(w, x, y):
    w.warp_pointer(x, y)
    D.sync()
    time.sleep(.1)
    for k in (X.ButtonPress, X.ButtonRelease):
        xtest.fake_input(D, k, 1)
        D.sync()
        time.sleep(.08)
    time.sleep(.25)


def shot(w, label):
    raw = w.get_image(0, 0, 1100, 780, X.ZPixmap, 0xffffffff)
    Image.frombytes("RGB", (1100, 780), raw.data, "raw", "BGRX").save(ROOT / (label + ".png"))


def exercise():
    owner, a = connect("Owner", "first")
    tap("i")
    click(a, 557, 106)  # Settings, then the grouped fixture pages
    click(a, 464, 221)
    shot(a, "owner-a")
    event("Owner enter inv02_pages:A 1")
    click(a, 236, 289)
    event("Owner increment inv02_pages:A 1")
    event("Owner invalid and hidden targets rejected")
    tap("Escape")
    event("Owner close inv02_pages:A 1")
    event("Owner closed view rejected")
    tap("i")
    shot(a, "reopened")
    click(a, 236, 289)
    event("Owner increment inv02_pages:A 2")
    guest, b = connect("Guest", "second")
    tap("i")
    click(b, 557, 106)
    click(b, 464, 274)
    event("Guest enter inv02_pages:B 1")
    click(b, 236, 289)
    event("Guest increment inv02_pages:B 1")
    event("Guest cross-player events and context rejected")
    shot(b, "guest")
    focus(a)
    click(a, 611, 161)
    event("Owner leave inv02_pages:A 1")
    event("Owner enter inv02_pages:B 2")
    click(a, 236, 289)
    event("Owner increment inv02_pages:B 3")
    click(a, 474, 289)
    event("Owner armed")
    stop(owner)
    event("Owner left")
    _, rejoined = connect("Owner", "rejoined")
    event("Owner previous connection rejected")
    tap("i")
    shot(rejoined, "rejoined")
    event("Owner old callback cancelled")
    focus(b)
    click(b, 236, 289)
    event("Guest increment inv02_pages:B 2")
    stop(guest)
    event("Guest left")
    for proc in clients:
        stop(proc)
    stop(server)
    events = log.read_text()
    assert "ERROR[" not in events
    for action, expected in (("live callback", 3), ("enter inv02_pages:", 3),
                             ("leave inv02_pages:", 1), ("increment inv02_pages:", 5),
                             ("close inv02_pages:", 1)):
        assert events.count(action) == expected, action
    print("PASS single dispatch, rejoin and cancellation")
    boot("disabled")
    _, restored = connect("Owner", "restored")
    tap("i")
    click(restored, 382, 455)
    click(restored, 449, 455)
    event("Owner native move with wear and metadata")
    click(restored, 443, 70)
    event("Owner enter inv02_pages:A 1")
    click(restored, 400, 220)
    event("Owner increment inv02_pages:A 1")
    shot(restored, "disabled")


try:
    for provider in ("unified_inventory", "i3"):
        boot("conflict", provider)
    boot("enabled")
    exercise()
finally:
    for client in clients:
        stop(client)
    if "server" in globals():
        stop(server)
for label in ("first", "second", "rejoined", "restored", "disabled"):
    assert "ERROR[" not in (ROOT / (label + ".log")).read_text()
print("PASS restored SFINV and saved stacks")
print("COMPLETE")
