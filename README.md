# PartyAnimal

PartyAnimal shows your current World of Warcraft Forever party on demand. Open **PartyAnimal** in the addon compartment by the minimap. Close the roster and reopen it to refresh the names.

## Install locally

From the checkout on the PC or Mac where you play, run this with Python 3.10+ (`python3` on macOS):

```sh
python scripts/install_local.py
```

The installer looks for `_forever_` using the WoW registry entry and usual Program Files locations on Windows, or `/Applications/World of Warcraft/_forever_` on macOS. If it finds none or more than one, select the installation explicitly:

```sh
python scripts/install_local.py --wow-dir "path/to/_forever_"
```

It prints the destination and checkout revision. Edit files in the checkout and run the command again: it replaces its own marked copy of `Interface/AddOns/PartyAnimal` and stops if it finds an unfamiliar installation there. No Lua test tools are needed to install.

### Check in WoW Forever

1. Start the client, enable **PartyAnimal** in the AddOns list, and log in solo. The roster should be closed. Record the installer revision and the output of `/run print(_VERSION, GetBuildInfo())`.
2. Open **PartyAnimal** from the addon compartment. The panel should say “You are not in a party.”
3. Close the panel and join a party. It should stay closed. Open it again and compare the names with your party: yours and each other member's should appear once.
4. After reinstalling an edit, use `/reload` to load the updated Lua and repeat the check.

## Run the roster tests

The headless tests exercise the roster's open and close commands with a supplied party. [Read the roster scenarios](docs/acceptance/roster/open.md). Rendering and the party data supplied by the game require a separate in-game check.

### Set up the tools once

Use Python 3.10+ with pip, Git, network access and a C build toolchain. The commands below install Lua 5.1.5 and Busted 2.3.0 outside the checkout. They need neither WoW nor a running IDE.

**Windows:** Use PowerShell with the VS 2022 x64 C++ build tools and Windows SDK environment loaded (`cl` on PATH).

```powershell
$tools = "$env:LOCALAPPDATA\PartyAnimal-tools"
python -m pip install --no-input --target "$tools/bootstrap" hererocks==0.25.1
python "$tools/bootstrap/hererocks.py" "$tools/env" -l 5.1.5 -r 3.8.0 --downloads "$tools/cache"
$env:PATH = "$tools/env/bin;$env:PATH"
luarocks install busted 2.3.0
```

**macOS / Linux:** Use a C compiler, `make`, and development headers (including readline on Linux). These are the corresponding shell commands; only Windows has been tested.

```sh
tools="$HOME/.local/share/PartyAnimal-tools"
python3 -m pip install --no-input --target "$tools/bootstrap" hererocks==0.25.1
python3 "$tools/bootstrap/hererocks.py" "$tools/env" -l 5.1.5 -r 3.8.0 --downloads "$tools/cache"
export PATH="$tools/env/bin:$PATH"
luarocks install busted 2.3.0
```

### Verify from the checkout root

In a new shell, add the same `env/bin` to PATH again. Use `python3` below if that is your Python command. CI can run the same setup and then this single verification command; it checks the scenario pages, tests the installer in temporary directories, and runs all Lua specs, returning nonzero on failure.

```sh
python scripts/verify.py
```

To run one acceptance scenario, copy the heading from its page into Busted's name filter. The anchors match the whole title (escape any Lua pattern punctuation with `%`).

```sh
busted --output=plainTerminal --filter="^Reopen the roster after a party change$" tests/acceptance
```

### Update scenario pages

Write each acceptance scenario as a top-level `it("Title", function()` in a feature spec, with a matching `-- Scenario: Title` and Given/When/Then comments immediately above it. Titles are unique across the acceptance suite. Edit descriptions in the spec, then regenerate and commit the pages alongside it:

```sh
python scripts/verify.py --generate
```

`docs/acceptance/` is reserved for generated Markdown. Regeneration updates changed pages and removes pages whose spec was moved or deleted. Normal verification only reports these differences.
