"""Install the PartyAnimal runtime into a local WoW Forever installation."""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
MARKER = ".partyanimal-local"
SIGNATURE = "Installed by PartyAnimal scripts/install_local.py\n"


def install_candidates():
    if sys.platform == "darwin":
        yield Path("/Applications/World of Warcraft/_forever_")
    elif sys.platform == "win32":
        import winreg

        key = r"SOFTWARE\Blizzard Entertainment\World of Warcraft"
        for view in (winreg.KEY_WOW64_32KEY, winreg.KEY_WOW64_64KEY):
            try:
                with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, key, 0, winreg.KEY_READ | view) as handle:
                    path, _ = winreg.QueryValueEx(handle, "InstallPath")
            except FileNotFoundError:
                continue
            base = Path(path)
            yield base if base.name.lower() == "_forever_" else base / "_forever_"
        for variable in ("ProgramFiles(x86)", "ProgramFiles", "ProgramW6432"):
            if os.environ.get(variable):
                yield Path(os.environ[variable]) / "World of Warcraft" / "_forever_"


def select_install(explicit, candidates):
    if explicit is not None:
        path = explicit.expanduser().resolve()
        if path.name.lower() == "_forever_" and path.is_dir():
            return path
        raise ValueError(f"--wow-dir must point to an existing _forever_ directory: {path}")

    found = sorted({path.resolve() for path in candidates if path.is_dir()})
    if len(found) == 1:
        return found[0]
    locations = ", ".join(map(str, found)) or "none"
    raise ValueError(f'WoW Forever installations found: {locations}. Use --wow-dir "<path to _forever_>".')


def install(source, wow):
    addons = wow / "Interface" / "AddOns"
    addons.mkdir(parents=True, exist_ok=True)
    target = addons / "PartyAnimal"
    # Stage the whole copy before swapping. An exclusive directory also keeps
    # simultaneous installers from changing the destination under one another.
    work = addons / ".PartyAnimal-install"
    try:
        work.mkdir()
    except FileExistsError:
        raise ValueError(f"Install already running or interrupted; inspect {work} before retrying.") from None

    previous = work / "previous"
    staged = work / "new"
    try:
        refresh = target.exists()
        if target.is_symlink() or target.resolve() != addons.resolve() / "PartyAnimal":
            raise ValueError(f"Refusing to replace a linked installation: {target}")
        if refresh:
            marker = target / MARKER
            if not marker.is_file() or marker.read_bytes() != SIGNATURE.encode():
                raise ValueError(f"Unfamiliar installation; left untouched: {target}")

        staged.mkdir()
        shutil.copy2(source / "PartyAnimal.toc", staged)
        shutil.copytree(source / "src", staged / "src")
        (staged / MARKER).write_bytes(SIGNATURE.encode())
        if refresh:
            target.rename(previous)
        try:
            staged.rename(target)
        except OSError:
            if refresh:
                previous.rename(target)
            raise
        if refresh:
            shutil.rmtree(previous)
    finally:
        # Preserve the previous copy if restoring or removing it failed.
        if not previous.exists():
            shutil.rmtree(work)
    return target


def checkout_revision():
    try:
        return subprocess.check_output(
            ["git", "describe", "--always", "--dirty"], cwd=ROOT,
            text=True, stderr=subprocess.DEVNULL,
        ).strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        return "unknown (Git revision unavailable)"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wow-dir", type=Path, help="select an existing _forever_ directory")
    args = parser.parse_args()
    wow = select_install(args.wow_dir, install_candidates())
    target = install(ROOT, wow)
    print(f"Installed PartyAnimal at {target} (checkout: {checkout_revision()})")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        sys.exit(str(error))
