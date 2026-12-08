# Plan: shortcut squares on recent items

Status: **done.** Kept for the record.
Mock-up: the "Bahnschrift, couleurs vives" artboard (variant 1) of the design canvas
https://claude.ai/artifact/NPa4K4A4nPPuaNZxyMiE6S

## What the person sees

When the box is empty, each of the 4 recent items gets a row of small coloured squares on its right side, one per key file that exists:

| Item | Squares |
|---|---|
| RD folder, client project | **D** (folder) and one per file button from `[Buttons]` in `RD_Browser.ini`: **M**, **S**, **R** … |
| Protocol | **P** (PDF) and **W** (Word) |

- **Letter:** the same key as with Ctrl (the button's `Shortcut`; a button with none shows its number).
- **Font:** Bahnschrift SemiBold, which comes with Windows 10 and 11.
- **Colour:** by file type: green Excel, blue Word, red PDF, theme colour for the folder. These are variant 1's brighter colours: Excel `#107C41`, Word `#185ABD`, PDF `#C42B1C`.
- **Shape:** 24 px squares with slightly rounded corners, 6 px apart.
- **Highlighted line:** the squares keep their colour, with a thin white outline.
- **Mouse over a square:** a dark outline, plus a tip with the file name and its key ("Manip · RD042_Manip.xlsx (Ctrl+M)").
- **Several files for one button:** a small number on the square, and the tip says "3 fichiers".
- **A file that doesn't exist:** no square, the same rule as everywhere in the bar.

## What it does

- **Click on a square:** acts on that item. One file: it opens, and the item moves to the top of the list. Several files: the bar shows the item with the list to choose from, as Ctrl+M does today. **D:** the folder opens in Explorer.
- **Click elsewhere on the card:** unchanged. The item comes back into the bar.
- **Keyboard:** ↑ ↓ to highlight a line, then Ctrl+M (etc.) acts like a click on that square. On a protocol, Ctrl+P and Ctrl+W.

## How it works

1. **Finding the files.** When the bar opens with an empty box, it reads the files of the 4 recent folders in the background, all at once. Folders are read the same way a folder is read today, and files are matched with the same rules as the shortcut column (`Pattern`, `Extensions`). Protocols need no reading: the bar's background list already knows their PDF and Word.
2. **No flicker, no wait.** The cards appear at once, as today. The squares appear as soon as their folder has been read, which on a normal network is too fast to notice. Between two openings, the bar keeps the last squares it found and shows them straight away, then corrects them if something changed.
3. **NAS slow or unreachable:** that card simply has no squares. Nothing else changes, and no error message is shown.
4. **A click reuses what exists.** A click brings the item back into the bar, as a click on the card does, then presses the matching shortcut for you as soon as its files are known. That code is already there for a key pressed while a slow folder is loading. So opening, choosing among several files and remembering the item all work exactly as they do today, with no new way of opening things.

## Changes to the code (`RD_Bar.ps1`)

- **Card design (`CardTpl`):** a row of small squares on the right. It's empty on the shortcut column, so that column looks the same as today.
- **"Récemment ouverts" section:** reads the recent folders in the background, builds each card's squares, and remembers the last result.
- **Clicks on the recent list:** a click on a square is told apart from a click on the card.
- **Keyboard:** Ctrl+letter also works in the recent list.
- **Colours:** the 3 new type colours (see the question below).

About 80 to 120 lines. No new settings file, and nothing to change in `RD_Browser.ini`.

## Documents

- **`README.md`:** one line in "Use".
- **`Setup/Nouveautes.txt`:** one line, so everyone sees the new squares once.

## Testing

- **Here (Linux, no Windows):** the whole script passes the syntax check. The part that finds a folder's key files is tested on sample folders: one file, several files, none, a missing folder, and a protocol.
- **On a Windows PC (you, using the usual release steps):** look and clicks, keyboard, a slow or unplugged NAS, light and dark mode.

## Decisions

- The new colours apply everywhere in the bar (shortcut column too), so one file type always has one colour.
- Highlight and folder colour: "Pétrole bleu" `#086F8E` (canvas board "Autour du pétrole"), as a new default colour scheme "Pétrole"; the application icon uses it too. "Sarcelle" stays in the colour picker, and people who chose a scheme keep it.
- Ctrl+letter with no matching square is passed on, so Ctrl+V still pastes in the search box.
