# PartyAnimal

Open **PartyAnimal** in the addon compartment by the minimap to see the other members of your World of Warcraft Forever party. Each light starts gray (status unknown) and turns green when that character's addon sends a compatible reply. Close and reopen the roster to refresh the names and start a new check.

The [proposed session protocol](docs/session-protocol.md) describes joining, declining and leaving a party session. These actions are not implemented yet.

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

1. Note the revision printed by the installer. Start the client, enable **PartyAnimal** in the AddOns list, and log in solo. The roster should be closed.
2. Open **PartyAnimal** from the addon compartment. The panel should say “You are not in a party.”
3. Close the panel and join a party. It should stay closed. Open it again: each other member should appear once, with no row for you. A member who hasn't replied should have a gray light.
4. With the same revision loaded on two party members, open only one roster. Check that the other character's light turns green without moving their name or opening their roster. Close the roster, leave the party and reopen it: only the solo message should remain.
5. After reinstalling an edit, use `/reload` on both clients to load the updated Lua and repeat the check.

## Run the roster tests

The headless tests exercise [opening and closing the roster](docs/acceptance/roster/open.md) and [discovering a peer](docs/acceptance/roster/discovery.md) between simulated party members. Use the two-client check above to verify message delivery and the rendered light in game.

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
