"""Starts the game out of the way: never over whatever's on the screen, and the focus handed back.

Godot shows its window normally as it starts, and Windows lets a new window take the focus once
nobody's touched the keyboard for a while (a film playing); the game's own -- --minimized only
minimizes it after it has loaded, too late. So this asks Windows, as it starts the process, to show
the window minimized and unfocused: it never appears. Godot still makes itself the foreground window
for an instant as it opens, and that can't be stopped from outside (its own no-focus setting makes it
ignore the minimized start, and it pulls a window placed off the screens back onto one: both tried
6 Dec), so this hands the focus straight back to whatever had it. It watches the window's first
seconds and says on one line whether it stayed out of the way.

  python tools/launch_quietly.py [--limit MINUTES] -- <Godot's arguments>
  python tools/launch_quietly.py --behind ...     (the picture's needed, but the user's window stays in front)
  python tools/launch_quietly.py --in-front ...   (the picture's needed: --stills; opens in front)
  python tools/launch_quietly.py --program <exported game .exe> -- ...   (the exported game, not the editor's Godot)

Godot's arguments as on its own command line (--path . ... -- --autoplay=2 --minimized ...).
--limit stops the game when it runs over, exit 124 (as `timeout`); otherwise the game's exit.
"""
import argparse
import ctypes
import ctypes.wintypes as wt
import os
import subprocess
import sys
import time

OFF_SCREEN = (20000, 20000)  # (Godot pulls it back to a screen's far corner: there if it's ever restored)
WATCH_SECONDS = 20.0  # (the window's first seconds: the splash, loading, the game minimizing itself)
SW_SHOWMINNOACTIVE = 7
SW_SHOWNOACTIVATE = 4  # (--behind: a plain window, on a screen, not made the one in front)

user32 = ctypes.windll.user32
user32.GetForegroundWindow.restype = wt.HWND
user32.GetWindowThreadProcessId.argtypes = [wt.HWND, ctypes.POINTER(wt.DWORD)]
user32.IsWindowVisible.argtypes = [wt.HWND]
user32.IsIconic.argtypes = [wt.HWND]
user32.GetWindowRect.argtypes = [wt.HWND, ctypes.POINTER(wt.RECT)]
user32.SetForegroundWindow.argtypes = [wt.HWND]
user32.GetSystemMetrics.argtypes = [ctypes.c_int]


def godot_path() -> str:
	here = os.path.dirname(os.path.abspath(__file__))
	with open(os.path.join(here, "godot_path.txt"), encoding="utf-8") as f:
		return f.read().strip()


def pid_of(hwnd) -> int:
	pid = wt.DWORD()
	user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
	return pid.value


def windows_of(pid: int) -> list:
	found = []
	callback_type = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)

	def each(hwnd, _param):
		if pid_of(hwnd) == pid and user32.IsWindowVisible(hwnd):
			found.append(hwnd)
		return True

	user32.EnumWindows(callback_type(each), 0)
	return found


def screens() -> tuple:
	"""The whole desktop across every screen: left, top, right, bottom."""
	left, top = user32.GetSystemMetrics(76), user32.GetSystemMetrics(77)  # (SM_XVIRTUALSCREEN, SM_YVIRTUALSCREEN)
	return left, top, left + user32.GetSystemMetrics(78), top + user32.GetSystemMetrics(79)


def on_a_screen(hwnd) -> bool:
	"""Whether any of the window is showing on a screen (not minimized, and inside the desktop)."""
	if user32.IsIconic(hwnd):
		return False
	rect = wt.RECT()
	user32.GetWindowRect(hwnd, ctypes.byref(rect))
	left, top, right, bottom = screens()
	return rect.right > left and rect.left < right and rect.bottom > top and rect.top < bottom


def watch(process, before) -> str:
	"""The window's first seconds: whether it ever showed on a screen, and the focus it took."""
	showed = seen = False
	where = ""
	took = 0  # (times it took the focus)
	gave_back = True
	began = time.time()
	end = began + WATCH_SECONDS
	while time.time() < end and process.poll() is None:
		for hwnd in windows_of(process.pid):
			seen = True
			if not showed and on_a_screen(hwnd):
				showed = True
				rect = wt.RECT()
				user32.GetWindowRect(hwnd, ctypes.byref(rect))
				where = " at %d,%d-%d,%d after %.1f s" % (rect.left, rect.top, rect.right, rect.bottom, time.time() - began)
		front = user32.GetForegroundWindow()
		if front and pid_of(front) == process.pid and before:
			took += 1
			gave_back = bool(user32.SetForegroundWindow(before)) and gave_back
		time.sleep(0.002 if time.time() - began < 5.0 else 0.05)  # (the focus is taken as it opens: hand it back fast)
	if not seen:
		return "no window seen in its first %d seconds (headless, or it ended)" % WATCH_SECONDS
	focus = "never took the focus"
	if took:
		focus = "the focus handed back %s" % ("(%d time%s)" % (took, "" if took == 1 else "s") if gave_back else "NOT: Windows refused")
	if showed:
		return "out of the way: NO: its window showed on a screen%s; %s" % (where, focus)
	return "out of the way: %s (never on a screen; %s)" % ("yes" if gave_back else "NO", focus)


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
	parser.add_argument("--in-front", action="store_true", help="a plain window, in front: for a run that needs the picture (--stills)")
	parser.add_argument("--behind", action="store_true", help="a plain window on a screen, but not brought forward, the focus handed back: for a run that needs the picture (--stills: drawn from the game's own render, so another window over it doesn't matter) while the user's window stays in front")
	parser.add_argument("--limit", type=float, default=0.0, help="minutes before the game's stopped (exit 124)")
	parser.add_argument("--program", default="", help="what to start instead of the editor's Godot (tools/godot_path.txt): an exported game")
	parser.add_argument("godot_args", nargs=argparse.REMAINDER)
	options = parser.parse_args()
	program = os.path.abspath(options.program) if options.program != "" else godot_path()
	rest = options.godot_args[1:] if options.godot_args[:1] == ["--"] else options.godot_args
	if options.in_front:
		process = subprocess.Popen([program] + rest)
		print("launch_quietly: in front, as asked (the picture's needed)", file=sys.stderr, flush=True)
	elif options.behind:
		info = subprocess.STARTUPINFO()
		info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
		info.wShowWindow = SW_SHOWNOACTIVATE
		before = user32.GetForegroundWindow()
		process = subprocess.Popen([program] + rest, startupinfo=info)
		print("launch_quietly: behind, on a screen (%s)" % watch(process, before), file=sys.stderr, flush=True)
	else:
		info = subprocess.STARTUPINFO()
		info.dwFlags |= subprocess.STARTF_USESHOWWINDOW
		info.wShowWindow = SW_SHOWMINNOACTIVE
		before = user32.GetForegroundWindow()
		process = subprocess.Popen([program, "--position", "%d,%d" % OFF_SCREEN] + rest, startupinfo=info)
		print("launch_quietly: %s" % watch(process, before), file=sys.stderr, flush=True)
	try:
		return process.wait(timeout=options.limit * 60 if options.limit > 0 else None)
	except subprocess.TimeoutExpired:
		process.kill()
		process.wait()
		print("launch_quietly: stopped at its limit of %g min" % options.limit, file=sys.stderr, flush=True)
		return 124


if __name__ == "__main__":
	sys.exit(main())
