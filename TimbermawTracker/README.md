# Timbermaw Tracker

A small window that tells you how far you are from Exalted with **Timbermaw Hold**, for
World of Warcraft: Forever.

## What it shows

- Your current standing and progress in it, with a dial on top of the window.
- The Deadwood Headdress Feathers and Winterfall Spirit Beads you hold (bags and bank), how many
  turn-ins they make and the standing you reach by handing them in.
- How many Deadwood / Winterfall furbolgs you still have to kill before kills stop giving
  reputation.
- How many Deadwood / Winterfall furbolgs this character has killed since the addon was
  installed, kills after the reputation cap included. The total is kept in your `WTF` folder,
  so updating or reinstalling the addon does not reset it.
  **Enemy nameplates must be on (Ctrl+V by default) for kills to be counted**: the addon sees a
  furbolg die through its nameplate. The window reminds you when they are off.
- How many feathers or beads you still need for Exalted.

The window shimmers on every Timbermaw gain, and the kills line blinks when it goes down. It gets
more ornate as you climb: a green border at Friendly, laurels at Honored, the silver rare dragon at
Revered and the gold elite dragon at Exalted.

## Virtual kills

While the window is shown, a small furbolg pops up somewhere on your screen every 15 to 50 seconds
and runs for 1 to 10 seconds. Click it before it gets away: each catch is a virtual kill, counted
across all your characters. `/grume pop off` stops them, `/grume pop on` brings them back.
Virtual kills unlock cosmetic rewards:

| Virtual kills | Reward |
|---|---|
| 10 | Paw prints behind the running furbolg |
| 25 | Golden furbolgs (1 in 6, with a sound when one pops up), worth 10 virtual kills |
| 50 | A furbolg head and the title Furbolg Spotter |
| 100 | A furbolg companion on the window, roaring on every Timbermaw gain, and the title Furbolg Tracker. Drag it to move it |
| 200 | The Felwood theme, with falling leaves, and the title Deadwood Hunter. Furbolg swarms: about one pop in 15, at random, about sixty furbolgs pop up all over the screen for 10 seconds, each running for 1 to 3 seconds (1 in 10 golden, and 1 swarm in 6 is all golden) |
| 500 | Furbolg sounds and the title Winterfall Bane |
| 1000 | The Winterspring theme, with falling snow, and the title Timbermaw Champion. Giant furbolgs: about one pop in 90, at random, a furbolg as big as the window rises out of the shadows in front of it for 10 seconds; each click hits it, the first for 1 virtual kill, the next for 2, and so on up to 10 per click |
| 2000 | A crown for the companion, a golden statuette and the title Timbermaw Legend. The companion comes to life: every 20 seconds it walks or moves around, takes a nap or waves a Timbermaw flag |

## Commands

| Command | Effect |
|---|---|
| `/grume` or `/timbermaw` | Show or hide the window (drag it to move it, drag its bottom right corner to resize it) |
| `/grume cap honored` or `/grume cap revered` | Standing at which furbolg kills stop giving reputation (default: Revered) |
| `/grume diplo 0-5` | Your Diplomat legacy perk rank (+2% reputation per rank) |
| `/grume rewards` | Your virtual kills and the rewards unlocked |
| `/grume options` (or the gear in the window's top right corner) | Options window: furbolgs popping up, window theme and its falling leaves or snow, and which unlocked rewards show (paw prints, head, title, companion, giant furbolgs, crowns, statuette) |
| `/grume pop`, `/grume pop on` or `/grume pop off` | Toggle, turn on or turn off the furbolgs popping up on the screen |
| `/grume theme felwood`, `winterspring` or `off` | Window background theme, once unlocked |
| `/grume reset` | Move the window back to the center of the screen, at its default size, and the companion back to its place |

## Values used

- Normal furbolg kill: 5 reputation. Named and rare furbolgs are not counted.
- 5 feathers or 5 beads: 50 reputation.
- Kills are counted until Revered by default. Some sources say they stop at Honored on WoW
  Forever: if you no longer gain reputation from kills at Honored, use `/grume cap honored`.
- Severed Legashi Horns and Blackmaw Pouches are not tracked yet.

## Installation

Copy the `TimbermawTracker` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
