#!/usr/bin/env python3
"""VCS sweeps over the repos of a workspace.

Repos: the given dirs; else the repo that contains PWD; else every repo one or
two levels below PWD. Workspaces of the same repo are used once.

commands:
  st    show the ref of each repo, and its commits when on a feature (default)
  pull  fetch each repo, and move it to trunk when that is safe
  wip   show local work in progress per repo, with GitHub PR state
  wip-rebase  rebase unpushed bookmarks on trunk, then update stale workspaces
  i     manage the workspaces of jj repos with fzf
"""

from __future__ import annotations

import argparse
import os
import sys
from typing import Callable, Optional

from libjjw import interactive
from libjjw.jj import JjRepo
from libjjw.proc import pmap
from libjjw.repo import Repo
from libjjw.style import Spinner, colorize
from libjjw.workspace import discover, repo_at


WIP_COMMITS = 3
GLYPHS = {"changed": ("✓", "green"), "failed": ("✗", "red"), "plan": ("→", "cyan"), "undo": ("↶", "magenta")}


def report_line(repo: Repo, status: str, message: str) -> str:
    glyph, color = GLYPHS.get(status, ("·", "dim"))
    return f"{colorize(glyph, color)} {colorize(repo.name, 'bold', 'cyan')}  {message}"


def report(repo: Repo, status: str, message: str) -> None:
    print(report_line(repo, status, message), flush=True)


def cmd_st(repos: list[Repo], args: argparse.Namespace) -> None:
    for out in pmap(lambda r: r.st(), repos):
        print(out, flush=True)


def cmd_pull(repos: list[Repo], args: argparse.Namespace) -> None:
    results = pmap(lambda r: r.pull(), repos)
    with Spinner() as spinner:
        for repo in repos:
            spinner.text = f"{colorize(repo.name, 'bold', 'cyan')}  {colorize('fetching', 'dim')}"
            spinner.print(report_line(repo, *next(results)))


def cmd_wip(repos: list[Repo], args: argparse.Namespace) -> None:
    results = pmap(lambda r: r.wip(not args.no_gh, None if args.full else WIP_COMMITS), repos)
    printed = False
    with Spinner() as spinner:
        for i, repo in enumerate(repos):
            spinner.text = f"{colorize(repo.name, 'bold', 'cyan')}  {colorize(f'{i + 1}/{len(repos)}', 'dim')}"
            out = next(results)
            if out:
                spinner.print(f"\n{out}" if printed else out)
                printed = True
    if not printed:
        print(colorize("nothing in progress", "dim"))


def cmd_wip_rebase(repos: list[Repo], args: argparse.Namespace) -> None:
    printed = False
    for repo, results in zip(repos, pmap(lambda r: r.wip_rebase(args.branch, args.all, args.fetch, args.dry_run), repos)):
        for status, message in results:
            printed = True
            report(repo, status, message)
    if not printed:
        print(colorize(f"no bookmark {args.branch}" if args.branch else "nothing to rebase", "dim"))


def cmd_i(repos: list[Repo], args: argparse.Namespace) -> None:
    jj_repos = [r for r in repos if isinstance(r, JjRepo)]
    if args.list:
        print("\n".join(interactive.rows(jj_repos)))
    elif args.trunk:
        results = interactive.move(jj_repos, args.trunk == "idle")
        print("\n".join([interactive.KEYS, *(report_line(*r) for r in results)] if results else
                        [interactive.KEYS, colorize("nothing to move", "dim")]))
    elif args.delete:
        targets = [row.split("\t")[:3] for row in args.delete]
        print("\n".join(f"  {name}  {root}" for _, name, root in targets))
        try:
            answer = input(f"delete {len(targets)} workspace(s)? [y/N] ")
        except KeyboardInterrupt:
            print()
            return
        if answer.strip().lower() != "y":
            return
        failed = False
        for repo_path, name, root in targets:
            repo = repo_at(repo_path)
            status, message = interactive.delete(repo, name, root)
            report(repo, status, message)
            failed = failed or status == "failed"
        if failed:
            input("press enter")
    else:
        root = interactive.pick(os.path.realpath(__file__), jj_repos)
        if root:
            print(root)


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(prog="jjw", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.set_defaults(fn=cmd_st, dirs=[])
    sub = parser.add_subparsers(metavar="{st,pull,wip,wip-rebase,i}")

    def command(name: str, fn: Callable[[list[Repo], argparse.Namespace], None]) -> argparse.ArgumentParser:
        p = sub.add_parser(name)
        p.set_defaults(fn=fn)
        return p

    command("st", cmd_st).add_argument("dirs", nargs="*")
    command("pull", cmd_pull).add_argument("dirs", nargs="*")

    wip = command("wip", cmd_wip)
    wip.add_argument("dirs", nargs="*")
    wip.add_argument("--no-gh", action="store_true", help="skip GitHub PR data")
    wip.add_argument("--full", action="store_true", help=f"show all commits; default is {WIP_COMMITS} per bookmark")

    rebase = command("wip-rebase", cmd_wip_rebase)
    rebase.add_argument("branch", nargs="?", help="rebase only this bookmark, also when pushed")
    rebase.add_argument("-a", "--all", action="store_true", help="also rebase pushed bookmarks")
    rebase.add_argument("-f", "--fetch", action="store_true", help="fetch trunk first")
    rebase.add_argument("-n", "--dry-run", action="store_true", help="show what would be rebased")

    i = command("i", cmd_i)
    i.add_argument("dirs", nargs="*", default=[d for d in os.environ.get(interactive.REPOS_ENV, "").split(os.pathsep) if d])
    i.add_argument("--list", action="store_true", help=argparse.SUPPRESS)
    i.add_argument("--trunk", choices=("all", "idle"), help=argparse.SUPPRESS)
    i.add_argument("--delete", nargs="+", metavar="ROW", help=argparse.SUPPRESS)

    args = parser.parse_args(argv)

    repos = discover(args.dirs)
    if not repos:
        print("jjw: no repos found", file=sys.stderr)
        return 1
    args.fn(repos, args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
