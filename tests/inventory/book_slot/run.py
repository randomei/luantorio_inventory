"""INV-01 stock-client tests on the private X server created by run.sh."""
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import time

from PIL import Image
from Xlib import X, XK, display
from Xlib.ext import xtest

ROOT = Path(os.environ["INV_ROOT"])
if not __debug__ or os.environ["DISPLAY"] != ":" + (ROOT / "display").read_text().strip():
    raise RuntimeError("Run through run.sh with assertions enabled on the private display")
GAME = Path(os.getenv("MTG_PATH", Path.home() / ".minetest/games/minetest_game")).resolve()
PORT = os.getenv("LUANTI_TEST_PORT", "32745")
SERVER = ROOT / "server"
WORLD = ROOT / "world"
LOG = ROOT / "server.log"
D = display.Display()
(SERVER / "games").mkdir(parents=True)
(SERVER / "games/minetest_game").symlink_to(GAME)
shutil.copytree(Path(__file__).parent / "inv01_probe", WORLD / "worldmods/inv01_probe")
(WORLD / "world.mt").write_text("gameid = minetest\nbackend = sqlite3\nmod_storage_backend = sqlite3\n"
                              "auth_backend = sqlite3\nplayer_backend = sqlite3\n")
(SERVER / "config").write_text("bind_address = 127.0.0.1\nserver_announce = false\nmg_name = singlenode\n"
                              "inv01_disposable_world = true\n"
                              "enable_damage = false\nstatic_spawnpoint = 0,1,0\ntime_speed = 0\n"
                              "dedicated_server_step = 0.03\n")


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
    raise RuntimeError(LOG.read_text()[-2200:])


def window(pid):
    for w in D.screen().root.query_tree().children:
        prop = w.get_full_property(D.intern_atom("_NET_WM_PID"), 0)
        if prop and prop.value[0] == pid and w.get_attributes().map_state == X.IsViewable:
            return w


def tap(key):
    code = D.keysym_to_keycode(XK.string_to_keysym(key))
    for event in (X.KeyPress, X.KeyRelease):
        xtest.fake_input(D, event, code)
        D.sync()
        time.sleep(.07)


def move(point):
    win.warp_pointer(*point)
    D.sync()
    time.sleep(.08)


def click(point, button=1):
    print("click", point, "LMB" if button == 1 else "RMB")
    move(point)
    for event in (X.ButtonPress, X.ButtonRelease):
        xtest.fake_input(D, event, button)
        D.sync()
        time.sleep(.08)
    time.sleep(.19)


def shot(label):
    time.sleep(.4)
    raw = win.get_image(0, 0, width, height, X.ZPixmap, 0xffffffff)
    image = Image.frombytes("RGB", (width, height), raw.data, "raw", "BGRX")
    image.save(user / (label + ".png"))
    return image


def inspect(label, opens, moves, count=0, book=False):
    offset = LOG.stat().st_size
    tap("Up")  # Native inventory form submits key_up without clicking another control.
    def sample():
        with LOG.open("rb") as stream:
            stream.seek(offset)
            for line in stream:
                if b"INV01 " in line and line.endswith(b"\n"):
                    state = json.loads(line.split(b"INV01 ")[1])
                    if state["event"] == "inspect" and state["user"] == name:
                        return state
    state = wait(sample, 3)
    print(label, state["view"], "opens", state["opens"], "moves", state["moves"], state["lists"])
    lists = {"craft": {"2": "default:coal_lump"}}
    if count < 5:
        lists["main"] = {"1": f"default:stick {5-count}"}
    if count:
        lists["craft"]["5"] = "default:stick" if count == 1 else f"default:stick {count}"
        lists["craftpreview"] = {"1": "default:torch 4"}
    assert state["selected"] == "default:torch" and state["crafts"] == 0, state
    assert (state["opens"], state["moves"], state["lists"]) == (opens, moves, lists), state
    assert state["view"] == ("default:stick" if book else "grid"), state


def exercise():
    move((40, 45))
    grid = shot("grid")
    # Derive the actual GUI scale from the panel width, including window clamping.
    line = [x for x in range(width) if grid.getpixel((x, height//2)) == (36, 46, 56)]
    unit = (line[-1] - line[0] + 1) / 10.5
    def pos(x, y):
        return round(width / 2 + unit * (x - 5.25)), round(height / 2 + unit * (y - 3.75))
    slot = pos(2.2, 3.55)
    source = pos(.95, 6.6)
    back = pos(1.7, 6.55)
    output = pos(5.05, 3.55)
    # Locate cyan pixels in the button backing, away from the native slot border.
    def backing(image):
        return [(x, y) for x in range(pos(1.7, 3.05)[0], pos(2.7, 4.05)[0])
                for y in range(pos(1.7, 3.05)[1], pos(2.7, 4.05)[1])
                if image.getpixel((x, y)) == (120, 163, 177)]
    pixels = backing(grid)
    xs, ys = zip(*pixels)
    left, top, right, bottom = min(xs), min(ys), max(xs), max(ys)
    cx, cy = (left + right) // 2, (top + bottom) // 2
    print(name, "unit", round(unit, 2), "book", (left, top, right, bottom), "slot", slot)
    assert abs(right - left + 1 - unit * .4) < 2 and abs(bottom - top + 1 - unit * .4) < 2
    inspect("before", 0, 0)
    click(output)
    inspect("unavailable", 0, 0)
    move(slot)
    shot("missing")
    move((cx, cy))
    shot("hover")
    opens = moves = 0
    for label, point in [("center", (cx, cy)), ("left", (left+1, cy)), ("bottom", (cx, bottom-1))]:
        for held in (False, True):
            if held:
                click(source)
                if label == "center":
                    move((cx, cy))
                    shot("held")
            click(point)
            opens += 1
            inspect(f"book {label} held={held}", opens, moves, book=True)
            if opens == 1:
                shot("book")
            click(back)
            inspect("return", opens, moves)
            if held:
                # A switch of form can clear or retain the client's selection.
                tap("Escape")
                time.sleep(.2)
                tap("i")
                time.sleep(.3)
    for label, point, button in [("stack", slot, 1), ("left", (left-2, cy), 1),
                                 ("below", (cx, bottom+2), 1), ("single", slot, 3)]:
        click(point)
        inspect("empty " + label, opens, moves)
        click(source)
        click(point, button)
        moves += 1
        inspect("place " + label, opens, moves, 5 if button == 1 else 1)
        if button == 3:
            click(source)  # Return the four still selected on the client.
        move((40, 45))
        assert not backing(shot(label))
        click(slot)
        click(source)
        moves += 1
        inspect("remove " + label, opens, moves)
        move((40, 45))
        assert backing(shot("restored"))
    click(output)
    inspect("final", opens, moves)


server = start(SERVER, LOG, ["luantiserver", "--world", str(WORLD)])
try:
    wait(lambda: "listening on 127.0.0.1:" in LOG.read_text())
    for width, height, scale in [(900, 640, 1.0), (900, 640, 1.25),
                                 (1200, 820, 1.0), (1200, 820, 1.25)]:
        name = f"Inv{width}x{height}s{int(scale * 100)}"
        user = ROOT / name
        user.mkdir()
        (user / "config").write_text(f"screen_w = {width}\nscreen_h = {height}\ngui_scaling = {scale}\n"
                                    "enable_sound = false\nfullscreen = false\nfps_max = 40\nvsync = false\n"
                                    "language = en\nenable_clouds = false\ntooltip_show_delay = 200\n")
        client = start(user, user / "client.log", ["luanti", "--go", "--address", "127.0.0.1", "--name", name])
        try:
            win = wait(lambda: window(client.pid))
            wait(lambda: f'"{name}"' in LOG.read_text())
            win.set_input_focus(X.RevertToParent, X.CurrentTime)
            D.sync()
            g = win.get_geometry()
            assert (g.width, g.height) == (width, height)
            time.sleep(.55)
            tap("i")
            exercise()
            assert "ERROR[" not in (user / "client.log").read_text()
            print("PASS", name)
        finally:
            stop(client)
finally:
    stop(server)
assert "ERROR[" not in LOG.read_text()
print("COMPLETE")
