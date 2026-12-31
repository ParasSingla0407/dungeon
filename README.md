# Dungeon Escape

A turn-based dungeon crawler that runs in your terminal, written in PowerShell.

Explore randomly generated dungeons, collect treasure, fight monsters, find the key and escape through 3 levels.

## Features
- Randomly generated maps
- Enemies that chase you
- Health, attacks and health potions
- Treasure and a key to collect
- 3 dungeon levels
- High-score table
- Game-over and victory screens

## Requirements
- Windows with PowerShell
- A terminal window of at least 60 x 25

## How to run
1. Download `dungeon.ps1` from the Releases page.
2. Open PowerShell in the folder where you saved it.
3. Run:

       .\dungeon.ps1

If Windows blocks the script, run this instead:

    powershell -ExecutionPolicy Bypass -File .\dungeon.ps1

## Controls
| Key | Action |
|---|---|
| W A S D or arrows | Move and attack |
| H | Drink a potion |
| Space | Wait one turn |
| Q | Quit |

## Symbols
`@` you, `M` monster, `$` treasure, `K` key, `E` exit, `+` potion

## AI use
The game design and code were made with AI help (Claude wrote most of the code).
