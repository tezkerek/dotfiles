from __future__ import annotations

import itertools
import os
import re
import sys
import threading
import time


class Style:
    CODES = dict(bold=1, dim=2, red=31, green=32, yellow=33, blue=34, magenta=35, cyan=36)

    def __init__(self, enabled: bool):
        self.enabled = enabled

    def __call__(self, text: str, *names: str) -> str:
        if not self.enabled or not text:
            return text
        codes = "".join(f"\x1b[{self.CODES[n]}m" for n in names)
        return f"{codes}{text}\x1b[0m"


colorize = Style((sys.stdout.isatty() or bool(os.environ.get("CLICOLOR_FORCE"))) and "NO_COLOR" not in os.environ)


class Spinner:
    FRAMES = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"

    def __init__(self) -> None:
        self.text = ""
        self.enabled = sys.stdout.isatty()
        self._lock = threading.Lock()
        self._done = threading.Event()
        self._thread = threading.Thread(target=self._spin, daemon=True)

    def __enter__(self) -> Spinner:
        if self.enabled:
            self._thread.start()
        return self

    def __exit__(self, *exc: object) -> None:
        self._done.set()
        if self.enabled:
            self._thread.join()
            sys.stdout.write("\r\x1b[2K")
            sys.stdout.flush()

    def print(self, line: str) -> None:
        with self._lock:
            if self.enabled:
                sys.stdout.write("\r\x1b[2K")
            print(line, flush=True)

    def _spin(self) -> None:
        for frame in itertools.cycle(self.FRAMES):
            with self._lock:
                if self.text:
                    sys.stdout.write(f"\r\x1b[2K{colorize(frame, 'cyan')} {self.text}")
                    sys.stdout.flush()
            if self._done.wait(0.08):
                return


_AGE_MARK = re.compile(r"@AGE:(\d+)@")
_AGE_UNITS = (("y", 365 * 86400), ("mo", 30 * 86400), ("w", 7 * 86400), ("d", 86400), ("h", 3600), ("m", 60))


def age(epoch: int) -> str:
    seconds = max(0, int(time.time()) - epoch)
    for unit, size in _AGE_UNITS:
        if seconds >= size:
            return f"{seconds // size}{unit}"
    return f"{seconds}s"


def fill_ages(text: str) -> str:
    return _AGE_MARK.sub(lambda m: age(int(m.group(1))), text)


def indent(text: str, n: int) -> str:
    return "\n".join(" " * n + line for line in text.splitlines())


UNPUSHED = "↑ not pushed"


def push_label(ahead: int, behind: int) -> str:
    parts = []
    if ahead:
        parts.append(colorize(f"↑{ahead}", "cyan"))
    if behind:
        parts.append(colorize(f"↓{behind}", "magenta"))
    return " ".join(parts)


def behind_label(n: int) -> str:
    return colorize(f"{n} behind trunk", "magenta") if n else ""


def parent_label(names: list[str]) -> str:
    return colorize(f"on {', '.join(names)}", "dim") if names else ""
