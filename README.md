# FastFile Professional

**The professional tool to open, search and edit multi-gigabyte text files instantly on Windows.**

**FastFile Professional** is a native, professional-grade Windows desktop tool written in Delphi for working
with very large text files (logs, CSV/TSV exports, SQL dumps, data extracts) that make ordinary editors freeze
or run out of memory. Files are indexed by line and read through memory-mapped I/O, so a 10 GB file opens and
scrolls as smoothly as a 10 KB one.

> **Edition: Professional.** FastFile is not a hobby viewer: it is a professional product built for analysts,
> DBAs, developers and support teams who handle production-size data every day — with safe atomic writes,
> a full session log, an AI agent with reviewed proposals, data anonymization and 30 UI languages.

![FastFile Professional main window](Docs/screenshot-main.png)

## Professional features

- **Huge files, instantly** – line index + memory-mapped files (MMF); *Zero Scan* mode opens giant files without a full pre-scan.
- **Search and replace** – fast find, filters, Replace All in one streaming pass, for files larger than RAM.
- **Internal glob / grep** – path wildcards or content searches, cancellable paged results and bookmark integration; separate buttons in Find, Filter and Bookmarks. Type just `grep` or `glob` for examples and optional AI command help. Recent commands stay in a searchable list. Review generated commands before running them.
- **Line limits you can see** – Options shows the default for anonymize, merge, translate, export, insert and split. The screen that uses a limit shows the same number. An empty value returns to the default.
- **Split by lines** – preview of the range, the same line tools as the file list, and a save that scans the original file instead of loading the range as a list.
- **Edit safely** – line editing, batch delete, atomic writes (temp file + swap) and a session log.
- **File tools** – split, merge, compare (line diff engine) and extract parts of a file.
- **Navigation** – bookmarks, go to line, filtered views, zoom.
- **Python macros** – run scripts against the open file through the built-in script engine. Keep a macro as a recipe with parameters, preview it on lines from the beginning, middle and end, and write the full result to a new file.
- **AI assistant** – ask questions about the file content (optional Python companion).
- **AI agent on files** (Ctrl+Alt+G) – describe a request in plain words or SQL (`SELECT … GROUP BY / SUM / COUNT`, `UPDATE`, `DELETE`…) over one or many files; every change is shown as a proposal and only written after you accept it, within a configurable time limit. It can profile each file, follow which files you named, join two CSV files with SQL (preview only), and run a Python macro on each line after a preview. **Pause time** stops the countdown while you read, and a run history keeps requests, tools and decisions.
- **AI diagnosis** (Ctrl+Alt+U) – read-only review of files and folders (inventory, structure, content, SQL, privacy, actions). FastFile itself counts ERROR/WARN lines and personal data, compares two folders without AI, opens a finding at its line and resumes an interrupted run. Edits stay on the AI agent.
- **Your own AI server** – Preferences accepts an internal gateway or a local Ollama address for every AI request.
- **AI Developer** (Ctrl+Alt+B) – wizard tab to generate source with AI. Pick the open file, selected or checked lines, or extra files, choose a language (Python, JavaScript, TypeScript, React, Java, Go, C#, PHP, C, C++, JSON, HTML, SQL, Pascal, or Other), then generate, validate syntax, and fix. Validation never runs the code. Save or export writes the draft; the open production file stays unchanged until then.
- **Fast line edit** – insert, replace and delete on large files through the existing line index, with a recovery log that restores the file if the app stops mid-edit, and a before/after preview of the lines that change.
  Fast-path indexed byte-encoded replacements update the original file directly. Same-size batches save only the edited spans in the recovery file; changing a line's byte length requires moving and saving the following bytes for recovery, which can require substantial time and free space. Small files, other encodings and paths without a valid index may still use the full-file fallback.
- **Anonymize data** (Ctrl+Alt+D) – replace private values with fake ones of the same type and length, with preview and undo.
- **FastMerge (Ctrl+Alt+H), two-file diff and merge** – compare two files of any size side by side with limited memory, copy blocks, lines or all differences, and save in one pass; a failed or cancelled save keeps the original. Colour legend, in-place editing, comparison by key, column rules, merge by rule, three-way merge with a base file, patch apply, export of only the differences (by side and type) and an AI summary. Every operation can be cancelled, a save can be undone and redone, and an optional log records times and results.
- **Customizable main toolbar** – drag buttons to reorder them; right-click to move, hide, lock or restore the default. The layout is kept between sessions.
- **Session history details** – before/after of every change, field-by-field compare, restore the previous state of a line, export to TXT/CSV/JSON.
- **Source check** – JSON, HTML and SQL inside FastFile; Java, Go and C# with the compiler already on this PC.
- **Regex examples** – Filter and the line editor show a few patterns and can ask the AI for one. The proposal is not run until you use it.
- **Encoding and line endings** – choose the defaults for new files (UTF-8, UTF-16, ANSI or a regional character set; CR LF, LF or CR). Convert one file, many files or a whole folder (Ctrl+Alt+F) in the background, with a preview of the lines that would lose characters, an optional `.bak` copy, Cancel and a report.
- **Error messages and log** – errors appear as one short sentence in your language. The details go to the log of each tab and window (Help > View log, or right-click a tab), which never records the content of your files and is saved to disk only if you ask.
- **OneDrive, Dropbox and Google Drive folders** – open the folders synced to this computer from the File menu or Recent Files. Before reading a file whose content is only in the cloud, FastFile tells its size and downloads it with progress and Cancel.
- **Recent languages** – the language list keeps the ones you used first. Type to search. The list closes while the new language loads. Each name has a country flag.
- **Right to left** – Arabic and Hebrew mirror forms, dialogs and controls. File text stays left to right. In those languages the file-list columns read from the right.
- **Equal parts on the toolbar** – the button sits right after Merge files (Ctrl+Shift+P) and opens Split file into equal parts.
- **30 languages** – English, Português (BR/PT), Español, Français, Deutsch, Italiano, Polski, Română, Magyar, Čeština, 日本語, 简体中文, 繁體中文, العربية, עברית, हिन्दी, Русский, 한국어, Nederlands, Türkçe, Українська, ไทย, Ελληνικά, Norsk, Svenska, Dansk, Íslenska, Suomi, Tiếng Việt.
- **Unicode localization** – Hindi, Russian, Korean, Dutch, Turkish, Ukrainian, Thai, Greek, Norwegian, Swedish, Danish and Icelandic use left-to-right layouts. Translation catalogs are generated offline with checks for missing entries, format parameters and separators.
- **Skinnable UI** – AlphaSkins themes and adjustable UI scaling (PPI) for high-DPI monitors.

Current version: **FastFile Professional 3.0.5.333** (2027-01-02) — see [src/CHANGELOG_IMPLEMENTACOES.md](src/CHANGELOG_IMPLEMENTACOES.md).

## glob / grep quick start

```text
grep "casa"
grep -i "casa" --limit 500
glob "*.txt"
grep "casa" "C:\dados\arquivo grande.txt"
glob "*.txt" "C:\dados\arquivo grande.txt"
```

The file operand is **optional**: main-window/Assistant/typed-agent commands use
the filename field first. An explicit file is validated and loaded before the
command runs; invalid paths produce errors. `glob` matches paths, not content.
AI-generated suggestions never execute automatically; diagnosis/model tools
remain restricted to their authorized sources.

Content searches read blocks, stop at the hit cap and report partial results.
Each physical line is limited to **16,777,216 decoded characters**, with an
explicit error on overflow. Sparse **80 GiB** regression fixtures verify
64-bit positions, glob, early-hit termination, cancellation and GUI Instant
Open—not full-file throughput. The existing opening policy is preserved:
choose **Instant Open** to avoid initial indexing of giant files.

See the [full command guide](src/README.md#internal-glob--grep-commands)
and general **F1** help (30 languages). Internal history entries **.240–.244**
separate commands, modal AI, launchers, optional-file validation and column
sort. Entries **.245–.249** add compact bars, command history, split preview,
visible line limits, regex examples and recent languages. Entries **.250–.254**
add right-to-left layout, Arabic and Hebrew, language flags and Equal parts
on the main toolbar. Entries **.255–.261** expand localization to 22 languages,
keep equal-parts processing on mapped chunks, localize the editing context
menu, and add a polished, reusable next-steps guide with improved Preferences.
Entries **.262–.265** add Thai, Greek, Norwegian, Swedish, Danish and Icelandic
(28 languages), a button to the left of Copy that reopens the next-steps guide,
and next steps that follow the current activity, with more follow-up actions.
Entries **.275–.280** cover UTF-16 LE round-trips, soft ribbon toggles, Recent
Files session column, Close all tabs, soft selection/bookmarks, per-tab
Ctrl+wheel zoom and Shift+click range selection. Entries **.281–.290** cover
the exact line count in Instant Open, AI Developer, AI run history, local log
and privacy counts, SQL joins, checked line indexes and recoverable edits on
giant files, parallel scans, F7/F8 in Compare and Python macro recipes.
Entry **.291** adds the two-file diff and merge for files of any size.

## Requirements

| Item | Details |
|------|---------|
| OS | Windows 7 or later (Win64 recommended; Win32 also supported) |
| IDE | Embarcadero Delphi 10.4.2 Sydney (`src/FastFile.dproj`). Legacy Delphi 7 build is still kept (`src/FastFile.dpr`). |
| AlphaControls | Commercial VCL suite – **not included** in this repository. Expected at `..\..\acnt_reg` relative to `src` (see `DCC_UnitSearchPath` in the project). Get it from [alphaskins.com](https://www.alphaskins.com/). |
| FindFile | Component expected at `..\..\Findfile` relative to `src`. |
| FastMM4 / FastCode | Included (`src/FastMM4-master`, `src/FastCode.Libraries-0.6.4`). |

## Building

1. Install AlphaControls and make sure the paths above resolve (or adjust the unit search path in the project options).
2. Open `src/FastFile.dproj` in Delphi 10.4.2.
3. Select platform **Win64** (or Win32) and build.
4. The executable is written to `src/Build/<Platform>/FastFile.exe`.

Command-line build:

```bat
call "C:\Program Files (x86)\Embarcadero\Studio\21.0\bin\rsvars.bat"
cd src
msbuild FastFile.dproj /t:Build /p:Config=Release /p:Platform=Win64
```

On first run FastFile Professional extracts its default configuration (`ASkin.ini`), skins and assets from embedded
resources into the executable folder.

## Repository layout

| Path | Contents |
|------|----------|
| `src/` | Delphi sources, forms, resources and the project files |
| `src/README.md` | Detailed technical documentation (architecture, threading, indexing, INI keys, AI plugins) |
| `Skins/` | AlphaSkins themes |
| `Images/`, `Resources/` | Icons and image assets |
| `Docs/` | Notes and documentation |
| `tools/` | Helper scripts (i18n, encoding maintenance) |

## Documentation

See **[src/README.md](src/README.md)** for in-depth technical documentation: core units, threading model,
index file format, Zero Scan decision logic, atomic writes, diff engine, internationalization and
configuration keys.

## License

See [src/LICENSE](src/LICENSE).

Copyright © 2025–2026 Hamden Vogel.
