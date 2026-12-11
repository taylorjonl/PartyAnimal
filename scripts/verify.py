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
PAGES = Path("docs/acceptance")
REGENERATE = "python scripts/verify.py --generate"


def render_page(spec, page, titles):
    link = Path(os.path.relpath(spec, page.parent)).as_posix()
    sections = []
    title = None
    steps = []
    for number, raw in enumerate(spec.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if title is None and line.startswith("-- Scenario: "):
            title = line.removeprefix("-- Scenario: ").strip()
            steps = []
        elif title is not None and re.match(r"^-- (Given|When|Then|And|But) ", line):
            steps.append(line[3:])
        elif title is not None or re.match(r"^it\s*\(", line):
            test = re.fullmatch(r"""it\((['"])(.+?)\1,\s*function\(\)""", line)
            if test is None or test[2] != title:
                raise ValueError(f"{spec}:{number}: Scenario block and test title must match")
            if title in titles:
                raise ValueError(f"{spec}:{number}: duplicate scenario title: {title}")
            if not all(any(step.startswith(word) for step in steps)
                       for word in ("Given ", "When ", "Then ")):
                raise ValueError(f"{spec}:{number}: expected Given, When and Then comments")
            titles.add(title)
            sections.extend(["", f"## {title}", ""])
            sections.extend(f"- {step}" for step in steps)
            title = None
    if title is not None or not sections:
        raise ValueError(f"{spec}: expected a complete scenario and test")
    header = [f"# {page.stem.capitalize()} scenarios", "", f"[Source spec]({link})"]
    return "\n".join(header + sections) + "\n"


def scenario_pages(generate):
    expected = {}
    titles = set()
    for spec in sorted(SPECS.rglob("*_spec.lua")):
        path = spec.relative_to(SPECS)
        page = PAGES / path.with_name(path.name.removesuffix("_spec.lua") + ".md")
        expected[page] = render_page(spec, page, titles)

    current = set(PAGES.rglob("*.md"))
    problems = []
    for page, text in expected.items():
        if page not in current:
            problems.append(f"Missing: {page}")
        elif page.read_text(encoding="utf-8") != text:
            problems.append(f"Stale: {page}")
        else:
            continue
        if generate:
            page.parent.mkdir(parents=True, exist_ok=True)
            page.write_text(text, encoding="utf-8", newline="\n")

    for page in sorted(current - expected.keys()):
        problems.append(f"Orphaned: {page}")
        if generate:
            page.unlink()
    if problems and not generate:
        print(*problems, f"Regenerate with: {REGENERATE}", sep="\n", file=sys.stderr)
        return False
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--generate", action="store_true", help="regenerate scenario pages and exit")
    args = parser.parse_args()
    os.chdir(ROOT)
    if not scenario_pages(args.generate):
        return 1
    if args.generate:
        return 0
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
