# metro-interlock

![The panel comparing two routes that conflict in block BLK_M1](docs/panel.png)

A small railway interlocking: the logic that refuses any request that could put two trains in the
same piece of track. The plan is to build it in SystemVerilog and prove the safety rules formally.

**So far: stage 1 only.** There is a proposed layout, a route table, a conflict table and a page to
explore them. There is no hardware yet and nothing has been proved.

## Try it

Open `ui/index.html` in a browser. There is nothing to install or build.

- Click a signal or a route to see its path, its blocks and the routes it shuts out.
- Click a block to park a train there and see which routes are refused.
- Click a square in the conflict table to compare two routes.
- "Quiz me on a pair" hides the answer until you guess.

Everything also works from the keyboard: Tab, Enter and the arrow keys in the conflict table.

## What is in here

| File | What it is |
|---|---|
| [docs/layout.md](docs/layout.md) | Drawing, names, tables, assumptions and open decisions |
| [docs/notes.md](docs/notes.md) | Notes that explain each idea with an example |
| ui/layout.js | The same tables as data, used by the page |

## What has been checked

| Claim | How | Status |
|---|---|---|
| The 6 routes are all the platform-to-platform trips the track allows | One-off script that walks the track | Checked |
| All 15 pairs are listed, and the conflicts match the blocks and points in the route table | One-off script | Checked |
| The page and docs/layout.md show the same tables | One-off scripts, page run in headless Edge | Checked |
| Two trains can never be sent into one block | Needs the RTL and SymbiYosys | Not started |

The scripts were throwaway and are not in this repo.

## Known limits

- The layout and names are a proposal and may change.
- The page shows rules from a table. It is not a simulation and does not move trains.
- The page does not remember where the points were left. When that matters, it says so.
- For learning only. It does not follow or claim to meet any railway safety standard.
