"""Run from a PartyAnimal checkout with Busted on PATH."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
SPECS = Path("tests/acceptance")


def validate_spec(spec, titles):
    found_test = False
    title = None
    steps = set()
    for number, raw in enumerate(spec.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if title is None and line.startswith("-- Scenario: "):
            title = line.removeprefix("-- Scenario: ").strip()
            steps.clear()
        elif title is not None and (step := re.match(r"^-- (Given|When|Then|And|But) ", line)):
            steps.add(step[1])
        elif title is not None or re.match(r"^it\s*\(", line):
            test = re.fullmatch(r"""it\((['"])(.+?)\1,\s*function\(\)""", line)
            if test is None or test[2] != title:
                raise ValueError(f"{spec}:{number}: Scenario block and test title must match")
            if title in titles:
                raise ValueError(f"{spec}:{number}: duplicate scenario title: {title}")
            if not {"Given", "When", "Then"}.issubset(steps):
                raise ValueError(f"{spec}:{number}: expected Given, When and Then comments")
            titles.add(title)
            found_test = True
            title = None
    if title is not None or not found_test:
        raise ValueError(f"{spec}: expected a complete scenario and test")


def main():
    argparse.ArgumentParser(description=__doc__).parse_args()
    os.chdir(ROOT)
    titles = set()
    for spec in sorted(SPECS.rglob("*_spec.lua")):
        validate_spec(spec, titles)

    busted = shutil.which("busted")
    if not busted:
        raise ValueError("Busted is missing from PATH; see README.md for setup")
    installer_tests = subprocess.run(
        [sys.executable, "-B", "-m", "unittest", "discover", "-s", "tests/installer"]
    )
    if installer_tests.returncode:
        return installer_tests.returncode
    return subprocess.run([busted, "--output=plainTerminal", "tests"]).returncode


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as error:
        sys.exit(str(error))
