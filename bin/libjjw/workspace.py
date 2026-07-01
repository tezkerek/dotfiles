from __future__ import annotations

import os
from pathlib import Path
from typing import Optional

from .git import GitRepo
from .jj import JjRepo
from .proc import pmap, run
from .repo import Repo


def repo_at(path: Path, label: str = "") -> Optional[Repo]:
    path = Path(os.path.abspath(path))
    if (path / ".jj").is_dir():
        return JjRepo(path, label)
    if (path / ".git").exists():
        return GitRepo(path, label)
    return None


def current_root() -> Optional[Path]:
    for args in (["jj", "root", "--ignore-working-copy"], ["git", "rev-parse", "--show-toplevel"]):
        out = run(args)
        if out and out.strip():
            return Path(out.strip())
    return None


def child_dirs(path: Path) -> list[Path]:
    return sorted((p for p in path.iterdir() if p.is_dir() and not p.name.startswith(".")), key=lambda p: p.name.lower())


def child_repos(path: Path, depth: int, prefix: str = "") -> list[Repo]:
    repos = []
    for child in child_dirs(path):
        label = prefix + child.name
        repo = repo_at(child, label)
        if repo:
            repos.append(repo)
        elif depth > 1:
            repos.extend(child_repos(child, depth - 1, f"{label}/"))
    return repos


def discover(dirs: list[str]) -> list[Repo]:
    if dirs:
        candidates = [repo_at(Path(d)) for d in dirs]
    elif root := current_root():
        candidates = [repo_at(root)]
    else:
        candidates = child_repos(Path.cwd(), 2)
    repos = [r for r in candidates if r]
    stores = list(pmap(lambda r: r.store(), repos))
    seen: set[str] = set()
    unique = []
    for repo, store in zip(repos, stores):
        if store not in seen:
            seen.add(store)
            unique.append(repo)
    return unique
