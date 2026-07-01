from __future__ import annotations

import os
import shlex
import subprocess
from pathlib import Path
from typing import Optional

from .jj import JjRepo, Workspace
from .proc import pmap
from .style import colorize

REPOS_ENV = "JJW_REPOS"
KEYS = "enter: cd · tab: select · ctrl-t: all to trunk · ctrl-u: idle to trunk · ctrl-d: delete selected"
STATES = {"wip": ("●", "yellow"), "idle": ("○", "dim"), "trunk": ("✓", "green")}


def is_current(ws: Workspace) -> bool:
    cwd, root = Path(os.path.realpath(os.getcwd())), Path(os.path.realpath(ws.root))
    return cwd == root or root in cwd.parents


def rows(repos: list[JjRepo]) -> list[str]:
    out = []
    for repo, workspaces in zip(repos, pmap(lambda r: r.workspaces(), repos)):
        for ws in workspaces:
            glyph, color = STATES[ws.state]
            name = colorize(ws.name, "green") + (" " + colorize("(here)", "dim") if is_current(ws) else "")
            display = f"{colorize(glyph, color)} {colorize(repo.name, 'bold', 'cyan')}  {name}  {ws.line}"
            out.append("\t".join([str(repo.path), ws.name, ws.root, display]))
    return out


def move(repos: list[JjRepo], idle_only: bool) -> list[tuple[JjRepo, str, str]]:
    def run(repo: JjRepo) -> list[tuple[JjRepo, str, str]]:
        targets = [ws for ws in repo.workspaces() if ws.state == "idle" or (ws.state == "wip" and not idle_only)]
        return [(repo, *repo.move_to_trunk(ws)) for ws in targets]

    return [r for results in pmap(run, repos) for r in results]


def delete(repo: JjRepo, name: str, root: str) -> tuple[str, str]:
    ws = Workspace(name, root, "", "")
    if is_current(ws):
        return "failed", f"workspace {colorize(name, 'green')}  {colorize('current workspace; kept', 'red')}"
    return repo.delete_workspace(ws)


def pick(jjw: str, repos: list[JjRepo]) -> Optional[str]:
    def cmd(*args: str) -> str:
        return shlex.join([jjw, "i", *args])

    reload = f"reload({cmd('--list')})"

    def move_to_trunk(scope: str) -> str:
        progress = f"{KEYS}\nMoving {scope} workspaces to trunk…"
        return (
            f"change-header({progress})"
            """+transform-search(printf '%s' "$FZF_QUERY")+wait"""
            f"+transform-header({cmd('--trunk', scope)})+{reload}"
        )

    binds = [
        f"start:{reload}",
        f"ctrl-t:{move_to_trunk('all')}",
        f"ctrl-u:{move_to_trunk('idle')}",
        f"ctrl-d:execute({cmd('--delete')} {{+}})+clear-selection+{reload}",
        "enter:clear-selection+accept",
    ]
    revset = ("trunk() | working_copies() | trunk()..working_copies() | (trunk()..working_copies())-"
              " | fork_point(working_copies() | trunk())")
    preview = f"jj -R {{3}} --ignore-working-copy --color=always log -r '{revset}'"
    env = {**os.environ, REPOS_ENV: os.pathsep.join(str(r.path) for r in repos), "CLICOLOR_FORCE": "1"}
    with subprocess.Popen(
        ["fzf", "--ansi", "--multi", "--reverse", "--delimiter", "\t", "--with-nth", "4..", "--accept-nth", "3",
         "--header", KEYS, "--preview", preview, "--preview-window", "down,60%",
         *(arg for b in binds for arg in ("--bind", b))],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env,
    ) as fzf:
        while True:
            try:
                stdout, _ = fzf.communicate()
                return stdout.strip() or None
            except KeyboardInterrupt:
                continue
