# Plan: one search for every location

Status: **approved on 2026-12-10; built and checked here (PowerShell 7), not yet tried on Windows.** See "Result" at the end. Answers to the questions at the end: yes (client names are searched), yes (a number among words is exact, anywhere), and the test searches are built from common lab naming patterns (see "Checks").

## Why

The search was built for one folder of numbered folders (`RD042`). Client projects (`ALP002`) and protocols (`PR012`) were added on top, each with its own rule. Today there are four separate searches, and they don't combine:

| Typed | Today | Why |
|---|---|---|
| `pr12 elisa` | nothing | a number followed by a word is not understood |
| `rd42 essai` | nothing | same |
| `alp2 essai` | nothing | same |
| `essai` | nothing | words are only searched where `Words` is set (only Protocoles) |
| `elisa` | PR012 ELISA only | RD123 ELISA IL-6 is in RD, which has no `Words` |
| `il6` | nothing | `IL6` is taken for a client code and looked for in client folders only |
| `stabilte` (typo) | nothing | no tolerance for typing mistakes |
| `lyse` | PR003 Lyse, and any name with "ana**lyse**" | words longer than 3 letters match anywhere inside a word |
| `lys` | nothing | words of 3 letters or less must be whole words |

## Your decisions

1. **Words are searched in every location.** The `Words` option goes away (an INI that still has it keeps working, with no warning).
2. **Numbers keep their exact meaning while typing.** `RD4` means RD004 and opens it directly; it never lists RD042, RD043… `PR12` and `ALP2` work the same way.
3. **Typing mistakes are tolerated.** See "Typos" below for how this is kept from adding noise.
4. **Digits alone mean the RD location only.** `42` opens RD042, as today.

## What the bar will do

Examples from the test folders (RD007, RD042 Essai stabilité, RD123 ELISA IL-6, client ALPHA with ALP002 Essai, ALP010 Suite and ALB003 Autre, protocols PR012 ELISA, PR012 Western and PR003 Lyse stabilité):

| Typed | After the change |
|---|---|
| `42`, `rd 42`, `RD042` | RD042 opens (same as today) |
| `RD4` | "RD004 introuvable" (same as today: exact number) |
| `pr12` | the two PR012 (ELISA, Western) to choose from (same) |
| `pr12 elisa` | PR012 ELISA opens |
| `rd42 essai` | RD042 Essai stabilité opens |
| `alp2 essai` | ALP002 Essai opens |
| `essai` | RD042 Essai stabilité, ALP002 Essai |
| `elisa` | RD123 ELISA IL-6, PR012 ELISA |
| `il6`, `il-6`, `IL 6` | RD123 ELISA IL-6 opens |
| `lys`, `lyse` | PR003 Lyse stabilité (not "analyse") |
| `stabilte` | RD042 and PR003, labelled "résultats approchants" |
| `al` | ALB003, ALP002, ALP010 (codes starting with AL, as today) |
| `alpha` | the ALPHA projects (see question 1) |

## How it works

### 1. Preparing the list (out of sight)

The background reader already lists every folder and protocol about once a minute. It will also prepare each name for searching, so typing has nothing left to work out:

- **Plain form:** lower case, no accents (`Stabilité` → `stabilite`), `œ` → `oe`.
- **Split into words and numbers:** `RD042 Essai stabilité` → `rd`, `42`, `essai`, `stabilite`. Leading zeros are dropped, so `042` and `42` are the same number.
- **Codes:** a word followed by a number (with or without a space, `-` or `_` between them) also becomes a code: `rd#42`, `alp#2`, `il#6`.
- **The item's own number:** for an RD folder or a protocol, its leading code (`rd#42`, `pr#12`) is noted apart, so `42` finds RD042 but not a client folder that mentions RD042.
- **Look-up tables:** one from each code and number to its items, so `42`, `RD4`, `PR12` and `ALP2` are found instantly instead of by reading the whole list. Another holds every distinct word, for typos.

This costs about 0.2 s for 3,000 names, in the background reader, so the person never waits for it.

### 2. Reading what was typed

What was typed is split with **the same rule** as the names (step 1). That rule is written once: it is a small piece in C#, the language already used in the bar for the hotkey and the file picker. Being compiled once, it can be used both by the background reader and by the window. In PowerShell alone it would have to be passed to the reader as text, and its two copies could drift apart.

Then:

| What was typed | Meaning |
|---|---|
| empty, one letter, or a location prefix alone (`RD`, `PR`) | nothing yet (as today) |
| digits alone (`42`) | the RD folder with that number |
| a prefix and a number, with or without a space (`RD42`, `pr 12`) | that number in that location; any other words narrow it down |
| other letters joined to a number (`ALP2`, `ALP-002`, `IL-6`) | that exact code, in every location; other words narrow it down |
| letters, a space, a number (`alp 2`, `IL 6`, `essai 42`) | that exact code if a name has it (ALP002, as today); otherwise the word, and that exact number somewhere in the name |
| letters alone (`al`) | codes starting with them, and words starting with them |
| words (`lyse cell`) | names with **all** these words, each matched from its **start** |

A number is always exact: `2` never matches `20`. `alp 2` finds ALP002 alone, as today (not also "ALP010 Suite 2"). A single letter with a number (`v 2`) is only ever a code: if no name has it, it finds nothing, rather than every name with a 2.

One-letter words are ignored (`elisa w` shows the same as `elisa` until the second letter of `western`), so the list doesn't empty out between keys.

### 3. Finding and ranking

Results are ranked in groups, best first. This is the method used by the search boxes of VS Code, Alfred and similar tools: exact before beginning, beginning before approximate.

1. **Exact code or number** (`RD42`, `ALP2`, `PR12`). If there are any, they are the only results: `RD42` opens RD042 directly, as today.
2. **Every word typed is a whole word** in the name (`elisa` → "ELISA IL-6"; `alp` → ALP002, ALP010).
3. **Every word typed starts a word** in the name (`stab` → "stabilité"; `al` → ALB003, ALP002, ALP010).
4. **Approximate** (only if groups 1 to 3 found nothing): see "Typos".

Within a group: items you opened recently first, then the locations in the INI's order, then by name in natural order (RD7 before RD42 before RD123, whatever the zeros). Protocols with the same number stay ordered by subfolder, as today.

*Change while building:* a separate group for "codes starting with the letters" turned out to be unneeded. A code like ALP002 is also split into `alp` and `2`, so `al` finds it as a word start, and the natural order sorts codes by letters then number. As today:

- One result opens directly.
- Several results are listed, 30 at most.
- When there are more than 30, the message says how many and asks for another word: *"… Ajoutez un mot ou un numéro pour préciser"*.

### 4. Typos

Only when nothing else was found, and only for words of **5 letters or more** (short lab abbreviations such as `wb`, `if` or `il` are too close to each other).

- One mistake is allowed per word: a letter missing (`stabilte`), extra, wrong (`stabelite`) or two letters swapped (`stabiltie`). This rule (one edit, the Damerau-Levenshtein distance) is the default of most search engines.
- It also works while the word is still being typed: `stabli` finds "stabilité".
- These results are always shown as a list labelled **"résultats approchants"**, never opened directly, so you always see that the bar guessed.
- The check is in the same small C# piece: about 4 ms over 5,000 distinct words.

### 5. Speed

Measured here on 3,000 names, with words searched in every location in both cases (PowerShell 7; Windows PowerShell 5.1 will be measured on the test PC before merging):

| | Today | After |
|---|---|---|
| number or code (`42`, `PR12`, `ALP2`) | about 6 ms per key (the whole list is read) | instant (look-up table) |
| words, per key | about 6 ms | about 3.5 ms (names already split, no pattern matching) |
| words, with narrowing (below) | | about 1.5 ms |
| preparing the list | (in the background) | +0.2 s, in the background |

**Narrowing while typing (optional):** when the new text only adds letters or words to the previous one (`ess` → `essa` → `essai st`), only the previous results can still match, so only they need checking. Popular file finders work this way (Everything, fzf, VS Code). It doesn't apply when a number changes (`rd4` → `rd42` is a different number, not a narrower one). The full search is already faster than today's, so I'll only add narrowing if Windows PowerShell 5.1 turns out slow on your list (over about 20 ms per key). Without it, the code stays simpler.

Methods considered and left out:

- **Letters in order anywhere** (fzf style: `esb` finds "**E**ssai **s**ta**b**ilité"). Too many false matches between short lab names.
- **A search index on disk** (Windows Search style). Only worth it from about 50,000 names; the in-memory list is already fast.

## What changes for the person

- **Better:** every example in the first table above now finds what you meant.
- **Different:** a word only matches from its start. `lyse` no longer finds "analyse", and `stab` no longer finds "instable". This removes noise, but a search that relied on the middle of a word will need its start instead.
- **Longer lists for common words** (`essai`, `test`), since every location is searched. The ranking puts recent and exact matches first, and one more word narrows the list.

## Settings and documentation

- `RD_Browser.ini`: `Words` removed from the comment (line 12) and from the Protocoles line. Still accepted silently if present.
- `README.md`: the `[SearchPaths]` line drops `Words`; a short "How to search" paragraph with the examples above.
- `Setup/Nouveautes.txt`: a few lines on the new search for colleagues.
- This plan goes to `docs/archive/` once done, like the earlier plans.

## Code clean-up

Replaced by one reading of the typed text, one matcher with its ranking, and the typo fallback:

- `Get-Query`: four kinds of query.
- `Find-NumberedFolder`: a regular expression per name, at each key.
- `Find-Projects`: client codes only, a second regular expression.
- `Find-ByWords`: `Words` locations only, two rules depending on word length.

The prefix/number rule, written today in three places (the reader, `Find-NumberedFolder`, `Find-Projects`), will be written once. `Update-FromInput` keeps its role (search, then show) and gets shorter. Showing recent items again (`Find-Recent`), "Chargement…" while the list is read, and opening a single result directly are kept as they are.

## Checks

Before any change to the search, `tests/Check-RDBar.ps1` gets:

- **An expected-results table:** today's 12 search checks, plus every example above. Some of today's expectations change on purpose (`elisa`, `lys`); the old and new answers are both written in the check, so the difference is visible.
- **Test names built from common lab naming patterns** (no real list was given): accents (`stabilité`), a word containing another (`Analyse` / `lyse`), dates and versions (`Culture 2024-03 v2`), short abbreviations (`WB anti-GFP`), `_` and `-` as separators (`PR004_Extraction-ARN`, `BET-004`), plurals and swapped letters as typos (`essais`, `wesetrn`).
- **Old versus new on 3,000 names:** every number and code search must give the same result as today. Done once while building (the old code is removed afterwards), not kept as a check.
- **Typos:** found when nothing else is; never when an exact or start match exists; never for words under 5 letters.
- **Settings:** an INI with `Words` loads with no warning.
- **Speed:** per key, with and without narrowing; preparing the list; the window stays free (under 20 ms) when a new list arrives.

Then the usual review-and-fix rounds, and a test on your Windows PC, with a link pinned to the exact version and its check number.

## Order of work

1. Checks first, with the expected results above (they fail on today's code where the behaviour changes).
2. The shared C# piece: splitting names, the one-mistake check.
3. Preparing the list in the background reader (words, codes, look-up tables).
4. Reading the typed text, the matcher and its ranking. The four old functions are removed.
5. Typos.
6. Narrowing, only if the Windows measurements call for it.
7. Messages, INI, README, Nouveautés.
8. Old/new comparison, speed, review rounds, then your test on Windows, then merge.

## Risks

- **Windows PowerShell 5.1 compiles C# with an older compiler.** The C# piece will use only the simple language features the hotkey code already uses, and the check script compiles it too.
- **Speed on 5.1 is unknown** until measured on Windows; narrowing (step 6) is the fallback.
- **Your real names may hold surprises** that the test folders don't have (dates like `2024-03`, versions like `v2`, odd separators). Ten of your real searches, below, are the best protection.

## Questions before starting

1. **Client name as a search word.** Should `alpha` list all the projects of client ALPHA (and `alpha essai` narrow them)? I recommend yes. Protocol subfolders (A, B) would not be searchable as words.
2. **A number among words is exact, anywhere.** `essai 42` would find RD042 Essai, and also a client project named "Essai 42". Only digits **alone** are RD-only. Is that right?
3. **Ten real searches.** About ten things you or colleagues typically type, with what you expect to find. A rough count of folders (RD, client projects, protocols) would also help me measure the speed on a list of the right size.

## Result (2026-12-10)

- **Checks:** `tests/Check-RDBar.ps1` had 94 checks at first, all passing (1 skipped: Windows PowerShell 5.1 only), including 49 search cases, each with what the old search found when it differs. After the reviews below: 114 checks, 59 search cases.
- **Old versus new:** on the test folders, the "before" answers in the checks were confirmed by running the old search. On 3,000 names, all 121 number and code searches gave the same result.
- **Speed (PowerShell 7, 3,000 names):** word search about 4–5 ms per key (today about 4 ms, though it only searched Protocoles); number or code 0.5 ms; with a typing mistake about 8 ms; preparing the list about 0.4 s out of sight. When the list arrives, the window is busy about 6–12 ms.
- **Narrowing (step 6) not added:** the full search is already fast enough. To reconsider only if Windows PowerShell 5.1 turns out slow.
- **Code:** `Get-Query`, `Find-NumberedFolder`, `Find-Projects`, `Find-ByWords` and `Get-Plain` are replaced by `Read-Search`, `Find-Items`, `Find-Matching` and `Select-Matching`. The rules for names and typing mistakes are in C# (`$searchCode`), compiled with the file picker.
- **Windows PowerShell 5.1:** it compiles C# 5 with the basic libraries only. A first version used `HashSet` (in System.Core), which would have stopped the bar from starting on Windows; it was replaced, and a check now compiles the rules as C# 5 and refuses System.Core types.
- **Review (same day), all fixed:**
  - `alp 2` had become "the word alp and the number 2" and also listed ALP010 Suite 2: it is again the exact code first, as before (the word and the number only if no name has that code). A single letter with a number (`v 2`) no longer lists every name with a 2.
  - Two RD folders with the same number (an old copy kept beside it) had become a list: the number opens one again, as before (the one opened last, else the first by name; a recent item's square opens its own).
  - A code or protocol number not found made the bar re-read the list and show "Chargement…": as before, only an RD number does that (a folder just created).
  - `rd42 il6` ignored `il6`: a code typed after a number now counts.
  - Letters typed alone are shown in capitals again (`al` → AL), as before.
  - Natural order: numbers of any length are ordered as numbers (a 13-digit lot number after a 3-digit one).
  - A piece of C# that does not compile now stops the start, so the update safety net puts the previous version back (before, the bar would have started without its shortcut or search, and been marked as working).
  - New checks for each, and for a location that cannot be read. Now 110 checks, all passing; old and new still agree on the 121 number and code searches over 3,000 names.
- **Second review (same day), all fixed:**
  - `essai v 2` ignored `v 2` entirely (and `rd42 v 2` opened RD042): a single letter is still left out, but its number is now kept when something else was typed. `v 2` alone still finds nothing.
  - A prefix written with a sign (`Prefix=RD-`) is read as `RD` again, as the old search allowed.
  - Two names that differ only by case or signs are now always in the same order (name, then path, break the tie), so a shared number always opens the same one.
  - A long word joined to a number (`stabilite2`) is shown as typed, as before, not as STABILITE002.
  - The checks now compile the file picker and the search rules together, as the bar does at start, as C# 5 and with warnings counted as errors (as Add-Type does).
- **Third review (same day):** no fault in the search itself. The script's header and table of contents described the old search (now updated, with a "results" section header for the as-you-type part), and a check was added for reopening a recent item from a list.
- **Still to do:** a try on Windows (start-up, typing, the result lists and their messages).
