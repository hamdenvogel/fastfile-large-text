# FastFile Professional

**Professional high-performance text file editor for large files — Delphi 7 / Win32**

> Edition: **Professional** — FastFile is a professional-grade product for production-size data.  
> Version: **`3.0.5.333`** — **FastFile Professional 3.0.5** (OneDrive, Dropbox and Google Drive folders, with a question before downloading files that are only in the cloud; a card that explains buttons and fields on every screen, and display options in Preferences; FastMerge clickable marks for each difference on the position map; FastMerge fast scrolling by dragging the position map, and path completion in both file boxes; FastMerge arrows between the panes, review before saving, sessions, reviewed marks and a notice when a file changes on disk; FastMerge buttons with text and a [Modified] mark on each side; FastMerge opens with nothing selected; FastMerge shows the same differences as WinMerge; edit several selected lines at once; whole program usable from 800x600; batch conversion of encoding and line endings with preview; default encoding and line ending for new files; background encoding conversion with loss warning; two-file diff and merge for files of any size; Python macro recipes; AI run history; AI Developer; SQL joins; parallel scans; recoverable edits on giant files; UTF-16 LE round-trips; soft ribbon toggles; Recent Files session column; Close all tabs; soft selection/bookmarks; per-tab Ctrl+wheel zoom; Shift+click ranges; search-dock accordion and More overflow; RTL dialogs clickable; First/page navigation after Last; 30 UI languages including Finnish and Vietnamese; shorter next-steps guide; Read icon in the path field; Arabic and Hebrew right-to-left; Equal parts on the main toolbar; refreshed Preferences; visible line limits; split-by-lines preview; regex examples with AI; recent languages; CSV column sort; grep named groups; internal glob/grep; read-only AI diagnosis)  
> Developer: Hamden Vogel  
> Copyright © 2025–2026. All rights reserved.

---

## Table of Contents

1. [Overview](#overview)
2. [Key design principles](#key-design-principles)
3. [Building the project](#building-the-project)
4. [Project structure](#project-structure)
5. [Core units reference](#core-units-reference)
6. [Threading model](#threading-model)
7. [File indexing and MMF](#file-indexing-and-mmf)
8. [Open mode and Zero Scan](#open-mode-and-zero-scan)
9. [Atomic write pattern](#atomic-write-pattern)
10. [Segmented heavy operations](#segmented-heavy-operations)
11. [Session log](#session-log)
12. [Compare / Merge and diff engine](#compare--merge-and-diff-engine)
13. [Internationalization](#internationalization)
14. [Files on disk](#files-on-disk)
15. [INI configuration keys (ASkin.ini)](#ini-configuration-keys-askinini)
16. [Async log](#async-log)
17. [AI Chat plugins (ConsumerAI / ConsumerRAG)](#ai-chat-plugins-consumerai--consumerrag)
18. [Third-party libraries](#third-party-libraries)
19. [Global constants (UnConsts)](#global-constants-unconsts)

---

## Overview

FastFile Professional is a **professional viewer and line editor** designed for very large plain-text files (tested above 14 GB on 32-bit Windows). It never loads the full file into memory: instead it builds a compact **line-offset index** (`temp.txt`) on first open and uses **Memory-Mapped File** windows for all subsequent reads. All heavy operations run in background threads and write atomically to a temporary file before replacing the original. Optional Python companions add **SQL AI chat** (DuckDB) and **semantic RAG Q&A** (local embeddings + LanceDB + Groq) over the open file.

Product overview (PT-BR marketing): [`apresentacao_fastfile.md`](apresentacao_fastfile.md).

### Internal glob / grep commands

The **Find (Occurrences)** and **Filter / Grep** input fields accept internal
commands in addition to their unchanged plain-text searches. **Find
(Occurrences)**, **Filter / Grep** and **Bookmarks** each have separate **grep**
and **glob** buttons that open the shared modal directly, without another input
dialog. Type only `grep` or `glob` (case-insensitive, surrounding whitespace
allowed) and apply/search to open the same modal with mode-specific examples,
AI help and suggestions, without starting a scan or requiring sources.
Incomplete commands with options, such as `grep -i`, still report the missing
pattern instead of searching for an empty string.
Complete commands open a shared,
cancellable result window with 40 results per page, **Open**, **Copy**, and
**Bookmark hits in the open file**. They do **not** invoke a shell or external
executable, and do not replace an existing plain-text filter.

In the **main-window search tools, Assistant and typed AI-agent commands**, a
file operand is optional.
`grep "casa"` uses the main filename field (`edtFileName`) first, even if another
file was previously loaded. `glob "*.txt"` uses the same default. If that field
is empty, the current file is used, then the agent's selected sources.
A nonempty invalid filename is an error, never a reason to silently search
different sources.

One explicit file may follow the pattern: `grep "casa" "C:\logs\arquivo.txt"`.
The main window validates existence, regular-file status and read access, loads
that file using the existing open/index/Instant Open policy, and executes the
command only after successful loading. A file edited or suggested inside the
modal follows the same flow after **Run command**. Relative operands resolve
against the application's working directory. Quote paths containing spaces;
directories, wildcard file operands, empty operands and multiple files are
not accepted. Use a selected folder plus `--glob` for multi-file searches.

Read-only **AI agent/diagnosis tools** retain their selected-source boundary:
an explicit operand can narrow the authorized file list, not grant new access.
User-typed agent commands use the same main-window modal/loading bridge.
The diagnosis modal remains scoped to its own sources.
For folder sources, the agent's mask, recursion, maximum depth and file-count
settings remain in force; `**` does not enable recursion by itself.

| Command | Purpose |
|---|---|
| `glob "**\*.log"` | Find log paths, including subfolders enabled in the source settings |
| `glob "report_202?.csv" --limit 500` | Match one character with `?` |
| `grep "casa"` | Search the filename-field file, with no file operand required |
| `grep -i "casa" "C:\logs\arquivo grande.txt"` | Validate and open the explicit file before searching |
| `glob "*.txt" "C:\logs\arquivo grande.txt"` | Open the explicit file, then match its path without reading its content |
| `grep -i "erro" --glob "**\*.log"` | Find literal text, ignoring case, in selected log files |
| `grep -n -E "erro\|falha" --glob "*.txt"` | Search with a PCRE regular expression (the pattern is `erro` OR `falha`) |
| `grep -v -F "DEBUG"` | Keep lines that do not contain the literal text |
| `grep -iw "Maria" --mark --limit 10000` | Add bookmarks to matching lines in the open file; existing bookmarks stay set |
| `grep --bookmarks -E "^[0-9]+"` | Search only bookmarked lines of the open file |
| `grep -- "-pending"` | Search a pattern starting with `-` |
| `grep --help` | Show help and examples in the current UI language |

`grep` defaults to **literal, case-sensitive** matching; this is a documented
internal dialect, not GNU grep's basic-regex syntax. `-F` selects literal text,
`-E` PCRE regex, `-i` ignores case, `-s` matches case, `-w` selects whole words,
and `-v` inverts the match. `-n` is accepted; results always contain the path and
physical 1-based line number. Quotes preserve spaces and backslashes; there is
no shell expansion, piping or redirection. `glob` matches paths only: `*` stays
within a path component, `?` matches one character, and `**` crosses folders.

The **global** result limit is 200 by default (`--limit 1..10000`).
Previews retain at most 400 characters per line; **Open** navigates to the
original line. Partial and cancelled results are explicitly identified and
must not be interpreted as exact totals. The AI tool additionally bounds its
text output and reports truncation with `partial=True`. Bookmark operations
require the open file to have been read with its line index; hits from other
files or beyond the existing 10,000-bookmark limit are reported as skipped.
The scan uses encoding-aware **64K-character blocks** on a worker, with 64-bit
physical line numbers and file offsets. It never buffers the entire file.
Cancellation is checked between blocks, including inside long physical lines.
Each line is limited to **16,777,216 decoded characters** to bound memory;
larger lines fail explicitly, with file and line number, instead of exhausting
memory or reporting a false negative. This is a per-line limit, not a file-size
limit. `glob` inspects paths only. `grep` stops as soon as its requested hit cap
is reached, marking the result partial even if that hit happens to be the last.
An uncapped/no-match search still requires reading all eligible content;
80-GB traversal time depends on storage, encoding, patterns and line lengths.
This command reader supports UTF-8, UTF-16 LE/BE and recognized Windows code
pages; UTF-32 is rejected explicitly rather than searched using the wrong encoding.
Regex execution has PCRE work/recursion limits; exceeding them is an error, not
a negative match.

The **AI agent** accepts typed commands without an LLM call. Its model can also
emit `{"tool":"search_command","command":"glob \"**\\*.log\""}` or a `grep`
command. Bookmark requests use the existing `app_action/apply_filter` bridge;
the **Assistant** uses `apply_filter` with the entire command in `filter_text`.
The prompt contracts distinguish filenames from content and preserve the
user's search text in every UI language. For example, “find CSV files” maps to
`glob "*.csv"`, while “find errors in logs” maps to
`grep -i "error" --glob "**\*.log"`. Model-dependent natural-language choices
still require a configured AI provider; typed commands run locally.
Bare `grep` and `glob` also open the modal directly from the **Assistant** and
**AI agent**, without contacting the provider or first enumerating sources.
The capability lists ("What can I do?") on the Assistant, agent and diagnosis
include the command features and examples in all 14 languages.

**AI diagnosis** supports the same bounded, local `search_command` tool for its
specialists. Inventory can use `glob` paths only; content-capable specialists
can use `grep`. Complete typed commands run locally and produce a report without
an LLM call. Bare names open the interactive modal using the **diagnosis's own
selected sources and scan settings**, even before sources are chosen. Diagnosis
remains read-only: `--mark` and `--bookmarks` are rejected because it has no
main-window bookmark snapshot. Use the main-window search tools for bookmarks.
The diagnosis modal can generate/edit commands and open matching files/lines,
but cannot change bookmarks. Model requests to broaden sources, run a shell,
or change bookmark state are not executed by diagnosis.

The **glob / grep modal itself** also has an AI command helper, including when
opened with `grep --help`. Describe the search in your language (for example,
"find errors in log files, ignoring case" or "search only my bookmarks") and
click **Generate with AI**. It uses the existing FastFile AI gateway and returns
an editable command, an explanation and up to three alternative command
suggestions. An ambiguous request asks for clarification rather than inventing
a search pattern. Select a suggestion or edit the command, then click
**Run command**: AI generation never executes a search or changes bookmarks.
Commands and regexes from the model are validated before being offered.
Only the entered request and current command are sent to AI, not file contents
or the selected source list. Provider errors are displayed in the modal;
manual commands and built-in examples remain usable without AI.
While AI is pending, closing/stopping waits for the current gateway request
to finish or time out, then discards its reply. Local scans retain their
existing cancellation behavior.

Help, input hints, result messages and errors cover all 14 UI languages in
[`uI18n.pas`](uI18n.pas); command names and options are language-independent.
Implementation: [`uSearchCommands.pas`](uSearchCommands.pas),
[`uSearchCommandDialog.pas`](uSearchCommandDialog.pas).
Regression tests: [`SearchCommandTest.dpr`](../tests/agent/SearchCommandTest.dpr).
Run [`build-search.cmd`](../tests/agent/build-search.cmd) with an optional
absolute output directory for command, agent and protocol tests. The VCL
[`SearchCommandDialogTest.dpr`](../tests/agentlayout/SearchCommandDialogTest.dpr)
also exercises result paging, opening a hit, marking, idempotence and the
main form's Find/Assistant bridge. Modal AI tests use an injected provider
to cover generation, review before execution, suggestion selection,
clarification, invalid replies, transport errors, cancellation and bookmark
index/source guards without making network requests.
They also cover all six bar launch buttons, bare commands through Find, Filter,
Assistant, agent and diagnosis, and button layout in all 14 UI languages at
600/800/1200 logical-pixel widths. Search-agent tests cover the diagnosis tool's
read-only/inventory guards, selected-source scope and bounded output.
Capacity regressions use a temporary **80 GiB sparse file** (without physically
writing 80 GiB) to verify 64-bit offsets, path-only glob, immediate grep hit-limit
termination and cancellation. Boundary tests cover CR/LF across decoded blocks,
the exact per-line capacity and its explicit overflow error. This is **not**
a benchmark or certification of a full 80-GiB scan. VCL tests also verify loading
another file before execution, filename-field precedence, modal-edited operands
and missing-file rejection, plus 80-GiB GUI opening with the **Instant Open**
policy explicitly selected, path-only glob and an early-limit grep. The existing
automatic/indexed opening policy may build a full line index before running
the command; this change does not silently override that user preference.

### Latest releases (**3.0.5.333** · 3.0.5.332 · 3.0.5.331 · 3.0.5.330 · 3.0.5.329 · 3.0.5.328 · 3.0.5.327 · 3.0.5.326 · 3.0.5.325 · 3.0.5.324 · 3.0.5.323 · 3.0.5.322 · 3.0.5.321 · 3.0.5.320 · 3.0.5.319 · 3.0.5.318 · 3.0.5.317 · 3.0.5.316 · 3.0.5.315 · 3.0.5.314 · 3.0.5.313 · 3.0.5.312 · 3.0.5.311 · 3.0.5.310 · 3.0.5.306 · 3.0.5.305 · 3.0.5.304 · 3.0.5.303 · 3.0.5.302 · 3.0.5.301 · 3.0.5.300 · 3.0.5.291 · 3.0.5.290 · 3.0.5.280 · 3.0.5.274 · 3.0.5.269 · 3.0.5.268 · 3.0.5.265 · 3.0.5.261 · 3.0.5.254 · 3.0.5.249 · 3.0.5.244 · 3.0.5.243 · 3.0.5.239 · 3.0.5.232 · 3.0.5.225 · 3.0.5.210 · 3.0.5.100 · 3.0.5.0 · 3.0.4.0 · 3.0.3.0 · 3.0.2.0 · 3.0.1.0 · 3.0.0.0 · 2.1.7.31 · 2.1.7.30 · 2.1.7.29 · 2.1.7.25 · 2.1.7.21 · 2.1.7.17 · 2.1.7.13 · 2.1.7.11 · 2.1.7.9 · 2.1.7.7)

- **★ 3.0.5.333 (current) — OneDrive, Dropbox and Google Drive folders:** the folders synced to this computer open from the File menu, Recent Files and the folder lists of the AI agent and diagnosis. Files whose content is only in the cloud are downloaded only after a question, with progress and Cancel; folder operations ask once, or continue without them. New preference and new test (`CloudFilesTest`). EXE metadata and `APPLICATION_VERSION` are **3.0.5.333**.
- **★ 3.0.5.332 — Speed:** FastMerge compares, merges and searches small files faster (read memory follows the file size); preparing a very long text for the AI no longer takes minutes. `tools/run_tests.ps1 -Changed` runs only the tests of the changed units. EXE metadata and `APPLICATION_VERSION` were **3.0.5.332**.
- **★ 3.0.5.331 — Tools on files of any size:** Delete Duplicate Lines and Extract Frequent Strings were rewritten (limited memory, lines kept byte by byte); files with long runs of zeros are no longer taken for UTF-16; Character Code Value is correct beyond 2 GB; Anonymize and UTF-16 line counting are faster. New test: `BigFileToolsTest` (over 4 GB). EXE metadata and `APPLICATION_VERSION` were **3.0.5.331**.
- **★ 3.0.5.330 — Routines that write files:** splitting files over 4 GB no longer stops early; Replace All keeps the original on Cancel, never replaces a text twice and runs in a single pass; split by pattern and regex tools handle UTF-16, accents and very long lines; deleting, editing and merging lines is about 4 times faster. New tests: `RewriteTest` and `BigFileWriteTest` (over 4 GB). EXE metadata and `APPLICATION_VERSION` were **3.0.5.330**.
- **★ 3.0.5.329 — Translations and tests:** messages that were in English in every language are translated; each part of `DiffPanelTest` runs in its own folder, and the part that measures cancel times runs alone. EXE metadata and `APPLICATION_VERSION` were **3.0.5.329**.
- **★ 3.0.5.328 — Errors, log and waits:** standardized, translated error messages (`uAppErrors`); one log for every tab and window (`uAppLog`, Help > View log); events held while a task runs (`uInputGuard`) and a single wait with progress and Cancel (`uAsyncWork`); missing settings files recreated one by one. Fixed: in files over 128 MB, deleting, editing or merging lines could cut the beginning of a line at a read-window border; deleting lines is also much faster. EXE metadata and `APPLICATION_VERSION` were **3.0.5.328**.
- **★ 3.0.5.327 — Internal, test scripts:** `tools\build_test.cmd <TestName>` compiles one test into `tests\i18ndump`; `powershell -ExecutionPolicy Bypass -File tools\run_diffpanel_tests.ps1` compiles and runs the FastMerge tests in parallel (`-Parts paths,undo`, `-Parallel 2`, `-NoBuild`); `tests\i18ndump\build_tests.cmd` runs every test in sequence. EXE metadata and `APPLICATION_VERSION` were **3.0.5.327**.
- **★ 3.0.5.326 — Internal:** test for pasting a path in the FastMerge file boxes. EXE metadata and `APPLICATION_VERSION` were **3.0.5.326**.
- **★ 3.0.5.325 — FastMerge, Esc on a slow network:** while the path suggestions are still being searched, however long it takes, Esc gives up the search instead of closing the tab. EXE metadata and `APPLICATION_VERSION` were **3.0.5.325**.
- **★ 3.0.5.324 — FastMerge, Esc in the file boxes:** right after typing a path, Esc gives up the suggestion list instead of closing the tab; the next one closes it. EXE metadata and `APPLICATION_VERSION` were **3.0.5.324**.
- **★ 3.0.5.323 — List of compared files beside the program:** `DiffPairs.txt` is now next to the EXE, no longer in `fastfile_temp`; the existing list is moved when the program starts. EXE metadata and `APPLICATION_VERSION` were **3.0.5.323**.
- **★ 3.0.5.322 — Edit history and `.delta` files beside the program:** `FastFileSessionHistory` and `fastfile_deltas` are now next to the EXE, no longer in `fastfile_temp`; existing files are moved when the program starts. EXE metadata and `APPLICATION_VERSION` were **3.0.5.322**.
- **★ 3.0.5.321 — Saved sessions in their own folder:** `.ffsession` files moved from `fastfile_temp` to `fastfile_sessions`, beside the EXE; existing ones are moved when the program starts. EXE metadata and `APPLICATION_VERSION` were **3.0.5.321**.
- **★ 3.0.5.320 — Preferences beside the program:** `DiffMerge.ini` (FastMerge) and `ToolTabs.ini` (Split, Merge and Convert tabs) moved from `fastfile_temp` to the folder of the EXE, like the other `.ini` files; existing choices are kept. EXE metadata and `APPLICATION_VERSION` were **3.0.5.320**.
- **★ 3.0.5.319 — Internal:** each run of the FastMerge tests uses its own preferences file. EXE metadata and `APPLICATION_VERSION` were **3.0.5.319**.
- **★ 3.0.5.318 — FastMerge, undoing a save:** near the start or the end of the file, the screen goes back to exactly where it was. EXE metadata and `APPLICATION_VERSION` were **3.0.5.318**.
- **★ 3.0.5.317 — Cards that explain the controls:** stop the mouse on a button or field of any screen to see its name, what it does and its shortcut. "Line Hints" moved from the screen to **Options > Preferences**, next to word wrap and the AI Assistant panel, which also stay on the screen; word wrap is now remembered. F1 `FF_HELP.RecentFeaturesBlock22`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.317**.
- **★ 3.0.5.316 — FastMerge, copying the selection:** runs in the background, with progress and Cancel; the screen stays free with very long lines or huge selections. EXE metadata and `APPLICATION_VERSION` were **3.0.5.316**.
- **★ 3.0.5.315 — FastMerge, marks on the map:** every difference has a mark that can be seen and clicked, also a single line among millions; a click goes to exactly that line, and the status line tells which difference is under the mouse. EXE metadata and `APPLICATION_VERSION` were **3.0.5.315**.
- **★ 3.0.5.314 — FastMerge, path completion:** both file boxes suggest folders and files with the full path while you type; the arrows choose, **Enter** compares, **Esc** closes the list. F1 `FF_HELP.RecentFeaturesBlock21`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.314**.
- **★ 3.0.5.313 — FastMerge, faster scrolling:** drag the position map on the left like a scroll bar; each jump reads only what the screen needs, in files of any size.
- **★ 3.0.5.312 — FastMerge, after saving:** the cursor stays on the same difference, at the same height of the screen, also after undoing or redoing a save. EXE metadata and `APPLICATION_VERSION` were **3.0.5.312**.
- **★ 3.0.5.311 — FastMerge fixes:** [Modified] and the disk change notice keep their colors with any skin; after opening a session, the keys go to the panes at once; same size boxes in the review. EXE metadata and `APPLICATION_VERSION` were **3.0.5.311**.
- **★ 3.0.5.310 — FastMerge, arrows, review and sessions:** arrows between the panes copy a difference with one click (307); before saving, a list shows before and after, and unchecked changes stay pending (307); **Tools > Save session** keeps everything in a `.ffmerge` file and opens again without comparing (308); **Space** marks a difference as reviewed, with progress and an option to hide them (309); a notice appears when a file changes on disk after the comparison (310). F1 `FF_HELP.RecentFeaturesBlock20`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.310**.
- **★ 3.0.5.306 — FastMerge, clearer navigation:** the buttons have text; **2 / 15** shows the position and goes to the first or last difference; **Copy more** has the other copies. The bottom line explains the button under the mouse, also with hints off. **[Modified]** with the file name above each side that has unsaved changes. F1 `FF_HELP.RecentFeaturesBlock19`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.306**.
- **★ 3.0.5.305 — FastMerge opens with nothing selected:** every difference is yellow until you click or navigate. **Options > Go to the first difference after comparing** brings back the previous way. **Clear selection** (Ctrl+D) in Options and in the right-click menu. F1 `FF_HELP.RecentFeaturesBlock18`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.305**.
- **★ 3.0.5.304 — FastMerge aligned with WinMerge:** differences among repeated lines appear in the same places, with the same count (GNU diff algorithm). Long codes without spaces get one highlight, from the first to the last changed character. F1 `FF_HELP.RecentFeaturesBlock17`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.304**.
- **★ 3.0.5.303 — Edit several lines at once:** select lines and use the right-click menu or Ctrl+Shift+Y. Each row shows its line number, with a before/after preview, one-pass save and a single undo, also in files opened instantly. Limit in **Options > Preferences** (100 by default, 1 to 10000). Fixes: undo message, file left closed after a canceled save, line editor text in dark themes. F1 `FF_HELP.RecentFeaturesBlock16`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.303**.
- **★ 3.0.5.302 — Small windows, from 800x600:** compact top bars in low windows; every tab, side panel and dialog fits or scrolls. AI Assistant panel scrolls; AI Agent actions that do not fit go to a **More** menu. Fixes: a freeze of about 25 s when opening a small file in a small window; CSV mode columns in files opened instantly. F1 `FF_HELP.RecentFeaturesBlock15`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.302**.
- **★ 3.0.5.301 — Convert many files at once:** new **Convert encoding and line endings** screen (Ctrl+Alt+F): files or a folder, encoding and line ending in one pass, preview of the lines that would lose characters, optional `.bak` copy, result for each file and CSV report. New-file window with name, encoding and line ending. Notice for mixed line endings. F1 `FF_HELP.RecentFeaturesBlock14`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.301**.
- **★ 3.0.5.300 — Encoding and line endings; FastMerge, recent files and search:** internal tracks **.292** (FastMerge tab, Ctrl+Alt+H; customizable toolbar), **.293** (word wrap with real line heights; one edited line saved as several), **.294** (one row per occurrence; Go to beginning; filter in Instant Open), **.295** (new Split, Merge files and Merge lines screens), **.296** (file operations and AI in Recent files), **.297** (compare by key, rules, three-way merge, patch), **.298** (Cancel, undo of saves, log), **.299** (Clear; export only the differences), **.300** (defaults for new files applied; UTF-16 and character sets; background conversion with Cancel and loss warning; BOM kept). F1 `FF_HELP.RecentFeaturesBlock13`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.300**.
- **★ 3.0.5.291 — Two-file diff and merge for files of any size:** side-by-side view with limited memory; copies blocks, selected lines or all differences; one-pass save that keeps the original on failure or cancel; HTML report or patch; percentage and Cancel in long operations; block-based Find. Instant Open runs Python macros and Tail from the progressive index. F1 `FF_HELP.RecentFeaturesBlock12`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.291**.
- **★ 3.0.5.290 — Python macro recipes, AI run history, AI Developer, giant-file safety and speed:** internal tracks **.281** (faster line edits on GB files), **.282** (exact line count in Instant Open; log severity colors; JSON preview), **.283** (AI Developer, Ctrl+Alt+B; PHP and C/C++ syntax checks), **.284** (run history; clickable findings; Continue in AI agent), **.285** (local log and privacy counts; compare folders; resume; two-file SQL joins; Pause time; own AI server or Ollama), **.286** (sparse and outdated line indexes checked before use; recoverable growing edits; 16 MB line cap), **.287** (parallel block reader for counts, log, privacy and SQL; web access logs; exact long numbers), **.288** (block totals for repeated counts), **.289** (F7/F8 in Compare; restore a line from the session history; regional formats), **.290** (recipes with parameters; output file chosen by the user; ScriptEngine 6; docs/F1 sync). F1 `FF_HELP.RecentFeaturesBlock11`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.290**.
- **★ 3.0.5.280 — UTF-16 LE, soft ribbon, Recent Files session, Close all, soft selection:** internal tracks **.275** (UTF-16 LE display/save round-trips; trailing blank line; no double paste), **.276** (soft ON ribbon toggles with check; click closes tab; square tiles), **.277** (Recent Files Saved session column and toolbar button), **.278** (Close all tabs; pale soft selection; per-tab Ctrl+wheel zoom; tab-strip skin refresh), **.279** (soft peach bookmarks; Shift+click range in list/checklist; RTL column paint), **.280** (docs/F1 sync). F1 `FF_HELP.RecentFeaturesBlock10`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.280**.
- **★ 3.0.5.274 — search dock accordion, More overflow, RTL dialogs, list navigation:** internal tracks **.270** (Find/Filter/Bookmarks accordion with loading cover), **.271** (F3 without Find cover flicker; More only while panels are open), **.272** (clickable RTL confirmation dialogs; Line # column after language/bidi change), **.273** (First/page keep working after Last; Occurrences page caption follows the UI language), **.274** (docs/F1 sync). F1 `FF_HELP.RecentFeaturesBlock9`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.274**.
- **★ 3.0.5.269 — 30 UI languages:** Finnish and Vietnamese (left to right) bring the interface to 30 languages.
- **★ 3.0.5.268 — shorter next-steps guide and Read in the path field:** internal tracks **.266** (the guide stays on one shorter row so the file list stays visible), **.267** (a Read icon inside the path field, left of the clear X), **.268** (same Read glyph as the toolbar, hosted so it stays visible). F1 `FF_HELP.RecentFeaturesBlock8`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.268**.
- **★ 3.0.5.265 — 28 languages and activity-based next steps:** internal tracks **.262** (Thai, Greek, Norwegian, Swedish, Danish and Icelandic; 28 UI languages, all left to right), **.263** (a file-list button to the left of Copy reopens the next-steps guide), **.264** (next steps follow the current activity instead of one fixed list), **.265** (each activity offers more follow-up actions). F1 `FF_HELP.RecentFeaturesBlock7`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.265**.
- **★ 3.0.5.261 — Preferences and reusable next-steps guide:** refreshed Preferences and added **Show guide now**, which reopens the guide without reading another file. F1 `FF_HELP.RecentFeaturesBlock6` covers the 22 languages of that release.
- **★ 3.0.5.255–260 (internal) — workflow, split and localization:** .255 adds Hindi, Russian, Korean, Dutch, Turkish and Ukrainian (22 UI languages); .256 processes equal-parts output from memory-mapped chunks without loading the whole file and leaves the split tab active; .257 localizes the editing context menu and revises session-history wording; .258 adds the next-steps guide and Preferences option to suppress it; .259 removes resizing flicker and refreshes the panel; .260 fixes guide initialization before a file read.
- **★ 3.0.5.255–261 (internal tracks through 3.0.5.261) — 22 languages and the next-steps guide:** six additional languages; equal-parts processing over mapped chunks with the split tab retained; localized editing context menu; next-steps guide with a Preferences toggle and **Show guide now**; stable, flicker-free guide initialization; refreshed Preferences. F1 `FF_HELP.RecentFeaturesBlock6`.
- **★ 3.0.5.254 — right-to-left UI, Arabic and Hebrew, Equal parts on the toolbar:** internal tracks **.250** (`uBidiLayout` mirrors forms, dialogs and controls created in code; file text stays left to right), **.251** (Arabic and Hebrew fully translated in `uI18nRtl.pas`; 16 UI languages at that time; choosing either turns right-to-left on), **.252** (a country flag beside each language name), **.253** (file-list columns read from the right in Arabic and Hebrew; the language menu widens so names are not cut off), **.254** (Equal parts sits on the main toolbar right after Merge files, Ctrl+Shift+P, and still under More tools). F1 `FF_HELP.RecentFeaturesBlock5`. EXE metadata and `APPLICATION_VERSION` were **3.0.5.254**.
- **★ 3.0.5.249 — visible limits, split preview, regex examples, recent languages:** internal tracks **.245** (Find, Filter and Bookmarks open compact, with a bottom grip and Close beside Clear), **.246** (glob/grep recent commands in `mru_search_cmd.ini`; Ask AI docks beside the active page), **.247** (Split by lines preview and the file-list tool strip; saving scans the file and writes a new one), **.248** (Options line limits with the default on the field; mouse wheel scrolls the page), **.249** (recent languages in `LanguageMRU`; Filter and the line editor show regex examples; Ask AI proposes a pattern and does not run it). F1 `FF_HELP.RecentFeaturesBlock4`. EXE metadata and `APPLICATION_VERSION` are **3.0.5.249**.
- **★ 3.0.5.243 — internal glob/grep and optional file operands:** internal tracks **.240** (parser, path/content matching, paged results and bookmarks), **.241** (modal AI suggestions with explicit execution), **.242** (bare-name launchers, six bar buttons, Assistant/agent/diagnosis), **.243** (validate/load optional file, bounded GB streaming). See the [command guide](#internal-glob--grep-commands) for examples, source authorization, per-line limits and exact 80-GiB sparse-test scope. F1 shares the localized command help; that release synced EXE metadata and `APPLICATION_VERSION` to **3.0.5.243**.
- **★ 3.0.5.239 (previous release) — AI diagnosis, fast line edit, parallel Win64 index, source check:** **AI diagnosis** (toolbar, Tools, **Ctrl+Alt+U**; `uAgentHub` / `uAgentHubWorkspace` / `uAgentDiscovery` / `uAgentHubModel`) is read-only: specialists for inventory, structure, content, SQL, privacy and actions (Discovery → Plan → Delegate → Evaluate → Aggregate → Synthesize). Edits stay on the AI agent. **Fast line edit** from 32 MB (`uFastLineEdit`: in place, shift or rewrite via the existing line index; `.ffj` recovery log replayed at startup) and a before/after list of only the lines that change (`uLinesChangePreview`). **Win64 parallel line index** from 128 MB (`uLineIndexScan`: SSE2 bit maps, bounded RAM; sequential SWAR below that and on Win32); index temps via `TTemporaryFileStream`. Line editor **Extract** (`uLineExtract`) and a short Python preview before the full run (`uScriptRunPreview`). **Source check** without running user code (`uSourceValidators`: JSON/HTML/SQL in-process; Java/Go/C# via javac, gofmt, csc) and **Source code with AI** help (`uSourceCodeHelpDlg`). Agent **describe_files** (`uAgentDescribe`), which-files inference in 14 languages (`uAgentTargets`), and a per-line Python macro after Accept (preview; original file unchanged). Multi-folder picker (`uFolderPickDlg`) and **What can I do?** (`uAICapabilitiesDlg`) on the Assistant, the agent and diagnosis. Internal tracks **3.0.5.233–239** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.RecentFeaturesBlock3` · `DOC_TREADFILETHREAD_EXECUTE.md`.
- **★ 3.0.5.232 (previous within 3.0.5) — AI agent on files, anonymize, history details, custom PPI:** new **AI agent** (toolbar, Tools menu, **Ctrl+Alt+G**; `uAgentWorkspace` / `uAgentLoop` / `uAgentProtocol` / `uAgentTools` / `uAgentActions` / `uAgentBridge` / `uAgentPrefs`): pick files/folders, describe the request in plain words (14 languages) or **SQL** (`uAgentSql`: SELECT with WHERE / GROUP BY / ORDER BY / SUM / COUNT; UPDATE / DELETE / INSERT / ALTER become proposals; typed SQL runs without AI), whole-word vs partial matching (`uAgentMatchIntent`); tabs Answer / Proposed edits / Revised prompt / Files found; nothing is written before **Accept**, accepted edits use the core streaming routines (`uAgentPatch`, GB files, Cancel); **time to decide** (20 s, 5..600 s in Preferences) with timer badge; replace-all pre-count (0 hits = nothing proposed); no false "done" claims; replies in the UI language; buttons enabled only when there is content; "File(s) generated successfully" window (`uExportDoneDlg`, "Folder:" / "File:") + "Last generated file"; UTF-16 read fix. **Anonymize data** (`uAnonymize` / `uAnonymizeDialog`, **Ctrl+Alt+D** or whole file; same type and length, preview, undo/redo, before/after in history). Session-history **event details** (`uHistLineDetailDlg`: double-click/Enter, F3 / Shift+F3, field-by-field compare, export TXT/CSV/JSON). **Custom PPI** toolbar button synced with the status-bar zoom; language switch retranslates on-screen texts; layout follows display changes (`FfFitCaptions`, `WM_DISPLAYCHANGE`); split-view refresh fix. Internal tracks **3.0.5.226–232** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.RecentFeaturesBlock2`.
- **★ 3.0.5.225 (previous within 3.0.5) — session history, Line editor, EOL policy, fast merge, stability:** **Find Occurrences** bar after Ctrl+F (F3 / Shift+F3, paged clickable hits, Load more) and **Search tools** gallery (`uFindOccurrencesBar`, `UnitPopupFileSearchGallery`); AI-First **post-action pipeline** ("What next?" chips + bridge memory, `uAssistantPostAction` / `uAssistantPipelineStore`); EOL/encoding detect + convert (`uFileFormatConvert`); docked **Bookmarks** bar (Ctrl+B, `uBookmarkBar`); professional message boxes (`uFastFileMsgDlg`); **Options** dialog (`uUserPrefs` / `uPrefsDialog`); MRU partial find (`uMruFind`); exception guard + hang/memory **watchdog** (`uFastFileAppGuard` / `uFastFileWatchdog`); **paged RAM-safe history preview** (`uHistPagedPreview`), Ctrl+wheel in history, export by legend; faster startup with many tabs and cancellable language switch; **CR+LF / LF / CR** in all routines (`uEolPolicy`); compare/merge history rework (substring highlight, paged **Changed lines** index `uHistChangedIndex`, merge-history MRU, dockable panels); diff synced scroll + threaded cancellable **apply left↔right** for 50 GB files (`uMergeApply`); **drag-to-reorder tabs**; renewed **Line editor** (find/replace F3/F4/Shift+F4, undo/redo, clear, previous/next line Alt+↑/↓, Ask AI); session history **checkboxes / select all / delete**, sort by line or date, **date range** with AlphaSkins `TsDateEdit`, export TXT/CSV, Ask AI, legend-colored selection; time messages translated and **17 units saved as UTF-8 with BOM** (no garbled accents). Internal tracks **3.0.5.211–225** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.RecentFeaturesBlock`.
- **★ 3.0.5.210 (previous within 3.0.5) — 14 UI languages + lazy-load i18n:** **Japanese** (12th) and **Chinese Simplified / Traditional** (13th/14th, `zh-CN` / `zh-TW`) with full `uI18n` **Set14** coverage; language combo + Assistente + Windows `LANG_CHINESE` detection. Startup fills **English + active language only** (`PutNV` allow-list; other languages load on first switch). Internal tracks **3.0.5.207–210** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.AssistantBlock`.
- **★ 3.0.5.100 (previous within 3.0.5) — FilterBar MRU, status-bar toggles, assistant polish, count_matching, More tools gradient:** **Ctrl+L** opens a docked **FilterBar** (pattern combo, Apply/Continue/Clear/Hide, peek strip; MRU last **20** patterns in `ASkin.ini` `[FilterRecentPatterns]`). Click status-bar **Mode/Wrap/Tail/Filter/Marks/View** to toggle. Assistant soft chrome (`TsPanel` CustomColor); AI-first local **`count_matching_lines`** (contains/partial). **More tools** gallery soft-blue gradient items; search/ESC polish. Internal tracks **3.0.5.91–101** in `CHANGELOG_IMPLEMENTACOES.md`. Internal **3.0.5.136–137:** Assistente **Validar fonte** (Python/JS/JSX/TS/TSX; chat *carregar o fonte pra validar*) — see [`DOC_ASSISTENTE_IA_VALIDAR_FONTE.md`](DOC_ASSISTENTE_IA_VALIDAR_FONTE.md).
- **★ 3.0.5.0 (previous within 3.0.5) — AI Assistant compose (docs/code), Clear/Copy, safety lock, `fastfile_assistant`:** generate Word/RTF/DOCX/ODT/PDF summaries and multi-language source via Ctrl+Alt+A; outputs in **`fastfile_assistant\`**; Clear/Copy; safety lock blocks malware/OS shell and `.exe`/`.bat`/`.vbs`. Internal tracks **3.0.5.1–5** · F1 `FF_HELP.AssistantBlock` · `uFastFileComposeExport`.
- **★ 3.0.4.0 (release) — Advanced AI Chat (file) on GB+ files, chat scroll, preview encoding, Read/About polish:** **Advanced AI Chat (file)** (Ctrl+Alt+R) opens any-size files fast — `ConsumerRAG.py` defaults to **FastTextRAG** streaming lexical search (no upfront embeddings), so a **3.6 GB TXT** opens quickly; full semantic index is **opt-in** (`--semantic-index`). **Cancel loading** / **Close** no longer freeze the UI (non-blocking `StopConsumerRAGProcess`: `TerminateProcess` + timed 750 ms reader wait; panel hides at once; buttons always clickable). **Compare / Merge** preview and session history fix mojibake via encoding auto-detect (UTF-8 / ANSI / UTF-16, `uTextEncoding`) and UTF-8 session logs (`uFileSessionHistory`). **Mouse wheel** (and Ctrl+wheel) over any AI chat sidebar (SQL, Advanced, Assistant, Script) scrolls that transcript, not the main list. **Read** (Ctrl+1 / toolbar) with a file already open now opens the file browser and loads the chosen file. Toolbar **About** button shortened (`titlebar.about`, 11 languages). Internal tracks **3.0.4.1–5** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.AIChatFileBlock`. Rebuild FastFile (Delphi) + `data-lake-duckdb-main\build_exe_consumer_rag.bat`. See [AI Chat plugins](#ai-chat-plugins-consumerai--consumerrag).
- **★ 3.0.3.0 (release) — Win64 host + fast SWAR index + timer log:** Delphi **10.4.2 Sydney Win64** build (`Build\Win64\FastFile.exe`) alongside Delphi 7 Win32 (`Build\Win32\`); per-platform `Skins\` deploy; **operation timer log** (upper-right) fixed on Win64 (`TListBox` + `AppendOperationTimerLog`); **`uLineIndexScan.pas`** SWAR LF scan (8-byte; 32-byte wide when AVX2); smooth F5 progress ~22 Hz; parallel part-file scan **disabled** after sparse-index regression. Internal tracks **3.0.3.1–5** in `CHANGELOG_IMPLEMENTACOES.md` · F1 `FF_HELP.Win64IndexBlock`.
- **★ 3.0.2.0 (release) — Idle workspace brand + vertical block selection fix:** empty workspace shows blue gradient, high-res logo/watermark (1200 px PNG), centered title text, stable layout when AI assistant toggles; **Ctrl/Alt+drag** column block keeps selected width on mouse up (ListView + checklist); **F11** extends block to full content width only when pressed; Lanczos paint cache, no startup rectangle flash. Internal tracks **3.0.2.1–3** in `CHANGELOG_IMPLEMENTACOES.md` · `DOC_IDLE_LOGO_WORKSPACE.md`.
- **★ 3.0.1.0 (release) — Assistant recent files, companion EXE download, AI Chat panels:** natural-language **open Nth recent file** (`open_recent_file`); reliable auto-download of `ConsumerAI.exe` / `ConsumerRAG.exe` / `ScriptEngine.exe` (PyInstaller cookie, URLMon fallback, PE validation); UI **AI Chat** / **Advanced AI Chat** introduced (later renamed to **AI Chat (SQL)** / **Advanced AI Chat (file)**); `ResolveConsumerSourceFilePath` for `[READ ONLY]` tabs; assistant `MemoReply` panel restored. Internal tracks **3.0.1.1–5** in `CHANGELOG_IMPLEMENTACOES.md`.
- **★ 3.0.0.0 (release) — FastFile VERSION 3.0:** major milestone consolidating the 2.1.7.x track: operational **AI Assistant** with local command parsing (filter+export, replace all, split, delete line with filter active), Read-panel shortcuts when the assistant panel has focus, post-edit ListView refresh fix, `uFastFilePaths` temp-file constants, expanded i18n and F1 help (`FF_HELP.AssistantBlock`); merges menu reorg (2.1.7.29), EmEditor GB+ tools (2.1.7.29–31), and assistant whitelist (2.1.7.30–31). See `CHANGELOG_IMPLEMENTACOES.md` internal tracks **3.0.0.1–7**.
- **2.1.7.31 (release, pre-3.0) — Assistant action whitelist expanded:** filter (dialog/apply/clear), export, export filtered, delete duplicate lines, extract frequent strings, checkboxes, goto line, character code value, merge tabs, word wrap; `filter_text` / `line_no` JSON params.
- **2.1.7.30 (release) — FastFile operational AI assistant:** menu **AI → FastFile Assistant**; natural-language help and whitelisted actions (open/read, tabs, F1, find/replace, tail, compare, split, extract parts); JSON chains (e.g. read file then split in N parts after load completes); optional startup (`AssistantShowOnStartup`); optional `Assistant.log` (`AssistantLog=1`); F1 section; 11 languages. See `DOC_ASSISTENTE_IA_CHATBOT_PROPOSTA.md` and `DOC_ASSISTENTE_IA_CHECKLIST_TESTES.md`.
- **2.1.7.29 (release) — Menu reorg & EmEditor analytics (GB+):** top-level **Tools** / **Session** / slim **Options** (`RebuildMainMenu`, `uI18n` menu keys, 11 languages); **`uEmEditorFeatures.pas`** — **Character Code Value** (View), **Extract Frequent Strings**, **Delete Duplicate Lines** (Tools › Filter and analysis); MMF scan + bucket spill + on-disk dedup hash; worker threads with progress **GB | MB/s | ETA**; disk-space check before dedup rewrite; F1 help block `FF_HELP.EmEditorBlock`; menu-bar hints **Alt+T / Alt+S**.
- **2.1.7.25 (release) — Zero Scan shortcuts, extract file parts & last line:** **Zero Scan** without dense index now supports **Ctrl+G** (physical line), **Replace All** streaming, batch delete via MMF, and F1 help section (`DOC_ZS_ATALHOS.md`); **Shift+End** discovers the last physical line (regressive proportional scan; files **> 256 MB** use background LF count with progress); **Ctrl+Shift+Q** **Extract file parts** (renamed from fraction) with translated output names `parte_1_de_8`, scrollable success dialog, Zero Scan line count, and ListView restore after export; on exit **`temp.txt`** + **`temp_ckpt.txt`** are deleted from the app folder.
- **2.1.7.21 (release) — Tail macro Python, split fix & script engine GB+:** **Tail macro (Python)** panel (`uTailMacro.pas`) runs `transform(line, ctx)` on each new tail line via ScriptEngine; examples + Talk with AI; reprocess new lines (**Ctrl+Shift+R**); include macro results in tail export (**Ctrl+Shift+L**); `uTailExportDialog` fully i18n (11 languages); **split equal parts** now uses balanced **line count** with LF boundaries (`FastFileCountLinesLf` — no mid-record cuts); **script engine large-file mode** — sparse index (`temp_ckpt.txt`), direct **OUTFILE** to disk, lightweight memo; i18n for tail macro / export / `Create blank lines`.
- **2.1.7.17 (release) — Line autofill & edit polish:** EmEditor-style **drag on Line # column** inserts blank rows (preview while dragging); does not interfere with **Ctrl/Alt** vertical block select in the content column; **Ctrl+Z / Ctrl+Y** for whole autofill blocks (`BatchKind=1`, session-log **BAUT**); CSV mode inserts delimiter-only blank rows; **`RestoreCsvModeAfterPostEdit`** keeps CSV/hide-header after post-edit reload; batch **Delete** refreshes ListView without F5 (drops stale `temp.txt`, uses rebuilt `temp_ckpt.txt`); missing paths auto-removed from **Recent files**; i18n autofill/BAUT strings (11 languages).
- **2.1.7.13 (release) — Script engine & macro panel:** `ScriptEngine.py` byte-level `PROGRESS:` on RUNFILE (GB+ files); smooth-loading overlay updates progress/detail (`BeginScriptEngineProgress`, readable `lblDetail`); Python/Tail example titles via `TrText` (`PY_MACRO_EX_*`, `SCRIPT_ENGINE_EXAMPLES_*`) — fixes mojibake in suggestion panels; auto-download `ScriptEngine.exe` / `ConsumerAI.exe` / `ConsumerRAG.exe` from `hvogel.com.br/fastfile_executables/` when missing locally; **Ctrl+Alt+E** without a loaded file switches to Read tab + safe `SetFocus` (no `EInvalidOperation`); `uI18n` split into smaller procedures for Delphi 7 compiler limits.
- **2.1.7.11 (release) — Undo/Redo stability:** async line edit and undo/redo via `TEditFileThread` (no UI-thread `RunEditWait` freeze on large files); `BeginReadSilent` + `FFreshFileRead` keeps the undo stack after edits; **Yes/No confirmation** before Ctrl+Z / Ctrl+Y with line-specific message and content preview; `UndoRedoBusy` while a worker is running; undo recorded only after successful disk write.
- **2.1.7.9 (release) — Search, read-only session, Undo/Redo (initial):** `CurrentEffectiveFilePath` when tab shows `[READ ONLY]` (fixes Ctrl+F / Ctrl+H / tail); case-insensitive find (BMH + F3 on same line); find-match highlight in Content column; read-only blocks Replace/Replace All; undo stack for edit/insert/delete/paste/single replace — **Ctrl+Z**, **Ctrl+Y**, **Ctrl+Shift+Z** (up to 100 levels); i18n for undo/redo status (11 languages).
- **2.1.7.7 (release) — Embedded Split tab polish:** hosted **Split by Pattern/Regex** gains **`cmbMode`** (equal parts vs pattern/regex) + spin/label; fixes **Preview/Confirm** AV; **Confirm** uses **`roSplit`** for regex split; **Suggest examples with AI** / **Talk with AI** as standard **`TButton`** on a **fixed bottom bar** (outside **`TScrollBox`**) for reliable painting with AlphaSkins; memo layout metrics adjusted; **`uI18n`**: shorter AI memo section titles + **`Split / process mode:`** / **`Number of parts:`** (11 languages).
- **2.1.7.6 (release) — Split / Regex AI:** consolidates internal tracks **.3–.5**: **Preview** on embedded Split-by-Pattern tab (`MainUnit`); shared **`uVBScriptRegex.pas`** (VBScript normalize + compile check); **`uFastFileAIClient`** HTTPS gateway + **`uFastFileAIScreenHelp`** modal (“Talk with AI”): response footer with **paste-ready** regex lines plus optional reject list; **`AI_PROMPT_RULES_P3`** asks the model for `Regex:` lines; i18n **`AI_SPLIT_VALIDATION_*`** etc. (11 languages).
- **2.1.7.2 — Smooth loading:** `TBitBtn` cancel control (reliable with layered/AlphaBlend windows); cooperative cancel (`CancelRequested`) in read / edit / merge-delta / replace-all worker loops; `TrText('Cancelling...')` for all 11 languages (`uI18n`).
- **2.1.7.1 — Smooth loading:** larger progress overlay clamped to primary monitor work area (`SPI_GETWORKAREA`); rounded corners (region + paint clip + outline); smoother alpha fade-in; refined spacing for cancel vs. progress bar (`uSmoothLoading` / `.dfm`).

### Previous highlight (2.1.6.74)

- Script macro panel shortcuts hardened in all three memos via `Application.OnMessage` (Ctrl+C/Ctrl+Insert, Ctrl+V/Shift+Insert, Ctrl+A/Ctrl+T).
- ScriptEngine large-file throughput improved (larger protocol/read batches, reduced protocol noise, bulk output append in Delphi).
- Python Macro panel UX updated: dedicated top title bar and automatic scope radio sync with Select/checked-lines mode.
- Python macro AI now receives a bounded, evenly distributed sample of selected rows, or of the whole source file when nothing is selected. Sample size is configurable in Options (default 20, range 1–100); the sample preserves source line numbers and is included in the context preview.
- ConsumerAI shutdown stability improved (reader thread lifetime fix to prevent invalid-thread-handle crashes on close/destroy).

---

## Key design principles

| Principle | Implementation |
|-----------|---------------|
| **No full load** | Line index (`temp.txt`, 20 bytes/line) + `TMMFReader` sliding windows |
| **Atomic writes** | Temp file `ff_<tag>_<tick>_<tid>.tmp` → `RenameFile` |
| **Non-blocking UI** | All I/O on worker threads; progress via `Synchronize` / `PostMessage` |
| **Single instance** | `CreateFileMapping("MyACMap")` mutex in `FastFile.dpr` |
| **Segmented ops** | Optional chunked Replace All / batch delete (~250 k lines/segment) |
| **Undo / Redo** | `TUndoRecord` stack (up to 100); async apply via `TEditFileThread`; **Yes/No** confirm before undo/redo; **Ctrl+Z** / **Ctrl+Y** / **Ctrl+Shift+Z**; line edit, insert, delete, paste, single replace, **line autofill blocks** (not Replace All) |
| **22-language i18n** | Runtime lookup tables in `uI18n`; language persisted in `ASkin.ini`; lazy-load at startup; offline-generated Unicode catalogs |
| **Append-only session log** | Per-file edit history in `FastFileSessionHistory\*.log` |
| **Smart open / search** | Automatic index vs. Zero Scan by file size; manual overrides in **View** / **Edit** menus; prefs in `ASkin.ini` |

**See also:** [Open mode and Zero Scan](#open-mode-and-zero-scan) · technical deep-dive: [`fastfile_arquitetura_bigdata.md`](fastfile_arquitetura_bigdata.md) · **Zero Scan operations portability (Find/Filter/Replace roadmap):** [`DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md`](DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md) · **impact summary (Zero Scan + segmented ops):** [`DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md`](DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md) · **Zero Scan shortcuts (F1 map):** [`DOC_ZS_ATALHOS.md`](DOC_ZS_ATALHOS.md) · Unicode ListView proposal: [`DOC_UNICODE_LISTVIEW_PROPOSTA.md`](DOC_UNICODE_LISTVIEW_PROPOSTA.md)

---

## Building the project

### Win32 (Delphi 7)

- **IDE:** Delphi 7 (Win32, 32-bit)
- **Main project file:** `FastFile.dpr`
- **Output directory:** `Build\Win32\` (or `Build\` on legacy D7 project)
- **Required packages:** AlphaControls (`.bpl` / `.dcp` in `Bpl\` / `Dcp\`); MidasLib (linked statically, eliminates `midas.dll` dependency)
- **Third-party source:** `FastMM4-master\`, `FastCode.Libraries-0.6.4\` — must be present before compilation
- **Resources:** compiled via `files.rc` / `folders.rc` into `FastFile.res`

#### Build steps (Win32)

1. Open `FastFile.dpr` in Delphi 7.
2. Ensure `Bpl\` and `Dcp\` paths are in the library search path.
3. Compile. The output `FastFile.exe` goes to `Build\Win32\` (or `Build\` on older configs).
4. On first run, the application self-extracts `ASkin.ini`, `Skins\`, `folders.xml`, `files.xml`, `texture.bmp`, and `logo.bmp` from embedded resources into the same folder as the exe.

### Win64 (Delphi 10.4.2 Sydney)

- **IDE:** Embarcadero Delphi 10.4.2 (Win64)
- **Project:** `FastFile.dproj`
- **Output:** `Build\Win64\FastFile.exe`
- **Scripts:** `compile_verify_win64.bat`, `compile_verify_d104.bat`
- Pre/post-build copies `Skins\` to `Build\<Platform>\Skins\`

#### Build steps (Win64)

1. Open `FastFile.dproj` in Delphi 10.4 or run `compile_verify_win64.bat`.
2. Select platform **Win64**, config **Base**.
3. Build. Output: `Build\Win64\FastFile.exe`.

> **Note:** Win64 uses native `Int64` pointers, separate single-instance mutex, and VCL fixes for AlphaControls on 64-bit (e.g. operation timer `TListBox`). Line indexing uses **`uLineIndexScan.pas`** (SWAR; parallel scan disabled by default).

---

## Project structure

```
Src\
├── FastFile.dpr          — Application entry point, single-instance mutex
├── UnConsts.pas          — All global constants (file names, version, limits)
├── MainUnit.pas          — Main form (frmMain): UI, menus, ListView, filter, undo/redo
├── UnDM.pas              — TDataModule1: TsSkinManager + TClientDataSet; resource extraction
├── UnUtils.pas           — General utilities: I/O, dialogs, extractResource, GetTmpDir
├── uSmoothLoading.pas    — Loading overlay form + ALL heavy-operation worker threads
├── uMMF.pas              — TMMFReader: Memory-Mapped File with sliding windows
├── uLineIndexScan.pas    — SWAR / AVX2-gated wide LF scan; parallel index scaffold (disabled)
├── uLineEditor.pas       — Modal dialog: single-line edit (insert/edit/delete/duplicate)
├── uDeltaEditor.pas      — Modal dialog: delta list editor for merge
├── uFastMergeUI.pas      — FastMerge tab (two-file compare and merge)
├── uCompareMergeUI.pas   — Session history form + THistoryReloadThread
├── uFastFileAIClient.pas — HTTPS POST to FastFile AI gateway (WinInet, JSON)
├── uFastFileAIScreenHelp.pas — “Talk with AI” modal for Split-by-Regex tab + prompt assembly
├── uVBScriptRegex.pas    — VBScript.RegExp normalize / compile-check (shared with MainUnit)
├── uLineDiffCore.pas     — LCS DP diff engine for two TStringList instances
├── uFileSessionHistory.pas — Append-only session log per data file
├── uI18n.pas             — Internationalization (30 languages, lazy-load + runtime lookup)
├── uTextEncoding.pas     — UTF-8 / UTF-16 / ANSI helpers for Delphi 7 ANSI VCL
├── MruHelper.pas         — MRU popup component (persists to .ini)
├── ThreadFileLog.pas     — Async file logger via 1-thread pool
├── ThreadUtilities.pas   — Generic TThreadPool base
├── UnConsumerAI.pas      — ConsumerAI.exe launcher (non-freezing CreateProcess loop)
├── UnConsumerDialog.pas  — ConsumerAI UI panel
├── uExportDialog.pas     — Export dialog
├── uFindReplace.pas      — Find & Replace dialog
├── UnFormAboutFF.pas     — About / version history screen
├── UnSearch.pas          — Find-in-files form
├── unSplitView.pas       — Split view form
├── FolderMon.pas         — Directory watcher (ReadDirectoryChangesW)
├── StopWatch.pas         — High-resolution timer (QueryPerformanceCounter)
├── DSiWin32.pas          — Win32 utility library (third-party)
├── data-lake-duckdb-main\ — Python sources + PyInstaller scripts for ConsumerAI / ConsumerRAG / ScriptEngine
│   ├── ConsumerAI_LanceDB.py — SQL / DuckDB AI chat (built as ConsumerAI.exe)
│   ├── ConsumerRAG.py        — Text RAG Q&A (built as ConsumerRAG.exe)
│   ├── rag_engine.py         — Chunking, local embeddings, LanceDB, answer pipeline
│   ├── build_exe_lancedb.bat / build_exe_consumer_rag.bat
│   └── bridge_*.py           — FFBRIDGE pipe protocol helpers for Delphi
├── FastMM4-master\       — FastMM4 memory manager
├── FastCode.Libraries-*\ — FastCode RTL replacements
├── Build\                — Compiled output (exe, ini, xml, bitmaps, Skins\)
├── RegressionTests\      — Regression test suite
├── apresentacao_fastfile.md — Product presentation (PT-BR)
└── ARQUITETURA_TECNICA_FASTFILE.md — Full technical architecture document
```

---

## Core units reference

### `MainUnit.pas`

Main form `frmMain`. Responsibilities:

- **`TListView` (OwnerData / virtual mode):** items fetched on demand via `OnData` → index lookup in `temp.txt` → `TMMFReader` → `uTextEncoding` decode.
- **Read File painting:** native `LVS_EX_DOUBLEBUFFER` is restored after handle recreation and before painting; scrollbar updates invalidate the viewport instead of forcing repeated synchronous repaints. On Delphi 10.4, search highlights use the custom-draw canvas so they remain inside the paint buffer.
- **Read File startup layout:** docking/scale repair batches alignment without toggling `alNone` or forcing intermediate native sizes. Deferred layout retries compare the host with its actual viewport, not the entire tab; unchanged column widths and virtual item counts are not reapplied. Repeated `OnShow` notifications from skin handle recreation do not reload startup preferences or recreate the ListView again.
- **`TPageControl`:** includes Read File, Split File, Exported Lines, Find Files, Recent Files, embedded Compare/Merge + History (`tabMerge`), and embedded **Split by Pattern/Regex** (`tabSplitByPatternTab`) with Preview + optional **Talk with AI** (gateway JSON).
- **Filter (`TFilterMatchMode`):** `fmmContains`, `fmmPrefix`, `fmmRegex`. A bitset over all indexed lines marks which lines pass; `TFilterThread` builds it (Int64 arithmetic to stay within 32-bit limits).
- **Tail/Follow:** timer detects file growth → `TailAppendNewLines` reads delta in 64 MiB chunks to append index records without full re-read, with pause/resume and pending-lines status.
- **Recent Files startup hub:** integrated startup tab with recent files/folders, i18n labels (11 languages), and "don't show on startup" persistence in `ASkin.ini` (`WelcomeScreenShow`).
- **Recent Files UX:** softer selection rendering (no persistent blue fill), translated tagline/close/menu launcher, and optional "keep as first tab" ordering when startup hub is enabled.
- **Bookmark rendering:** bookmarked rows use blue background + white text in both virtual ListView and Select-mode checklist.
- **Word-wrap navigation precision:** Ctrl+G/F2/Shift+F2 keep exact target selection in checklist mode with filtered/clamped offsets.
- **Additive line-range selection:** **View → Select lines by range...** accepts one-based ranges such as `5-20; 200-400`. It adds to the existing selection, converts current ListView selections into checklist selections without losing them, and supports repeated additions; the total is bounded by the selected-lines-per-action preference.
- **Undo/Redo:** `TUndoRecord` stack; `ApplyEditWithUndo` / `StartAsyncUndoRedo` (async workers); `CommitPendingEditUndoIfNeeded` / `CommitPendingUndoRedoIfNeeded` in `TEditFileThread.FinishThread`; confirmation dialogs; `RefreshFile` → `BeginReadSilent` preserves stack (F5 clears via `FFreshFileRead`).
- **Segmented heavy ops:** `EffectiveUseSegmentedHeavyOps` + policy in **Options**; full spec: **[DOC_SEGMENTED_HEAVY_OPS.md](DOC_SEGMENTED_HEAVY_OPS.md)**; summary: `ROADMAP_COMERCIAL_FASTFILE.md` appendix, `ARQUITETURA_TECNICA_FASTFILE.md` § 4.1.1. Read toolbar: zoom/find/marks quick buttons beside word wrap.

### `uEmEditorFeatures.pas`

EmEditor-style analytics on very large files (worker thread `TEmEditorStatsThread`, no UI freeze on GB+ sources):

- **Character Code Value** — inspect Unicode code point, decimal, UTF-8 bytes, and byte offsets for one character on the current line (View menu).
- **Extract Frequent Strings** — MMF line scan (`ScanFileLinesMMF`); count lines, words, or CSV cells; in-memory map for files ≤ 8 MB, **bucket spill** for larger files; CSV output `string,count`.
- **Delete Duplicate Lines** — keeps first occurrence; whole-line or CSV-column key; **`TDiskKeySet`** chained hash on disk; temp file + atomic rename; **`ConfirmDiskSpaceForPaths`** before write.
- Progress overlay: scanned GB, MB/s, ETA (~120 ms refresh).

### `uSmoothLoading.pas`

Central hub for all async operations. Contains:

- `TfrmSmoothLoadingForm` — animated semi-transparent overlay (`TPaintBox` progress bar, fade-in, `WM_APP+77`).
- `TfrmSmoothLoading` — orchestrator thread that creates the correct worker.
- All worker thread classes (see [Threading model](#threading-model)).

### `uMMF.pas` — `TMMFReader`

```
CreateFile(GENERIC_READ, FILE_SHARE_READ|WRITE)
→ CreateFileMapping(PAGE_READONLY)
→ MapViewOfFile(FILE_MAP_READ, aligned offset)
```

`EnsureView(AbsOffset, MinBytes)` remaps the window when the requested offset falls outside the current view, always aligning the mapping offset to `SYSTEM_INFO.dwAllocationGranularity` (typically 64 KB).  
`PtrAt` returns a direct pointer + `Contiguous` byte count.  
`ReadBytes` copies safely across window boundaries.

### `uFileSessionHistory.pas`

Append-only session log, one file per data file opened. Thread-safe via `GFFHistLock: TCriticalSection`.

- **Path:** `<exe>\FastFileSessionHistory\ffhist_<FNV1a-32>_<basename>.log`
- **FNV-1a 32-bit hash** over the lowercased absolute path (collision-resistant naming).
- **Record format:** `<timestamp>|<op>|<line>|<old_excerpt>|<new_excerpt>` (pipes inside fields replaced with space).

### `uLineDiffCore.pas`

`FFBuildLineDiffRows(Left, Right, AMaxDim, ADiff)`:

- Trims matching **prefix** and **suffix** lines in O(n) before entering DP.
- Bounded LCS DP matrix (`AMaxDim × AMaxDim`).
- Output: list of `PFFDiffRow` records with `TFFDiffKind` (`ffdkEqual`, `ffdkDelete`, `ffdkInsert`, `ffdkChange`).

---

## Threading model

All worker threads follow the same lifecycle: show overlay → do work → atomic rename → reload index → hide overlay.

| Thread | Operation | Temp file tag |
|--------|-----------|--------------|
| `TReadFileThread` | Index file, populate ListView | writes `temp.txt` directly |
| `TEditFileThread` | Insert / Edit / Delete / Duplicate line | `edit` |
| `TMergeDeltaThread` | Apply `.delta` patch to source file | `mrgd` + `temp_merge.txt` |
| `TReplaceAllThread` | Global replace (normal or segmented) | `rall` / `rseg` |
| `TExportFileThread` | Export selected lines to file or clipboard | `exp` |
| `TSplitFileThread` | Split file by line ranges | direct output files |
| `TSplitEqualPartsThread` | Split file into N equal-size parts (LF-aligned) | direct output files |
| `TMergeFilesThread` | Merge two files at byte offset or line range | `mrg` |
| `THistoryReloadThread` | Reload session log for Compare/Merge UI | — |

### Temp file naming

```pascal
'ff_' + Tag + '_' + IntToStr(GetTickCount) + '_' + IntToStr(GetCurrentThreadId) + '.tmp'
```

Created in `ExtractFilePath(ParamStr(0))` (exe folder).

### Thread → UI communication

- **`Synchronize`:** progress updates for short operations.
- **`PostMessage(WM_APP+77)`** and **`PostMessage(WM_FF_HIST_PROGRESS_FLUSH)`:** coalesced progress for long operations (avoids flooding `Application.ProcessMessages`).
- **`MsgWaitForMultipleObjects(QS_ALLINPUT, 5 ms)`** + `Sleep(2 ms)`: yield inside worker loops to keep UI responsive without busy-wait.
- `SyncApply` in `THistoryReloadThread`: batches UI updates in slices of 12 items to prevent stall.

---

## File indexing and MMF

### Index record layout (`temp.txt`, `INDEX_RECORD_SIZE = 20` bytes)

| Offset | Size | Type | Content |
|--------|------|------|---------|
| 0 | 8 | Int64 | Byte offset of line start in source file |
| 8 | 8 | Int64 | Byte length of line |
| 16 | 4 | DWORD | Flags / reserved |

`TReadFileThread` scans the source file via `TMMFReader`, emitting one record per `#10` delimiter.

On `OnData` (ListView virtual mode): `LineIndex × 20` → seek in `temp.txt` → read record → `TMMFReader.ReadBytes(offset, length)` → `DisplayTextFromFileBytes(raw, encoding)` → display.

Sparse fallback: `temp_ckpt.txt` (one offset every `CKPT_INTERVAL` lines) when the dense index is not built (very large files).

---

## Open mode and Zero Scan

FastFile can open a file in two fundamentally different ways:

| Mode | What happens on **F5 / Read** | Line index (`temp.txt`) | Typical use |
|------|------------------------------|-------------------------|-------------|
| **Indexed open** | `TReadFileThread` scans the file (SWAR / MMF) | Built on disk | Normal editing, **Ctrl+F**, filter/grep, exact line numbers |
| **Zero Scan (instant)** | No scan thread; **~estimated** line count from a 4 MB sample (not 2 B fake rows) | **Not** built | Huge files (**≥ 15 GB** auto, or Force Zero Scan) where full indexing would take too long |

### What “Force Zero Scan” is for

Menu: **View → Force Zero Scan Mode (Ultra Large Files)**.

When checked, **every** open uses instant Zero Scan, even a 10 MB file. Use it when you **know** you do not need a line index and only want to scroll through raw bytes quickly.

It overrides the automatic size rule until you uncheck it and read the file again (**F5**).

### Automatic decision (default)

Menu: **View → Open: automatic (recommended)** (default).

On **F5**, `ShouldOpenWithInstantZeroScan` in `MainUnit.pas` chooses:

```
IF Force Zero Scan is checked          → instant open (Zero Scan)
ELSE IF menu "Open: always instant"   → instant open
ELSE IF menu "Open: always index"      → always run TReadFileThread
ELSE (automatic)
     IF file size >= 15 GB            → instant open
     ELSE                             → index normally
```

**Constant today:** `ZeroScanAutoOpenMinFileSize` = **15 × 1024³** (15 GB). Line count is **not** used for this open-time gate—only file size in bytes.

#### Examples

| File | Auto open (default) | Ctrl+F / filter |
|------|---------------------|-----------------|
| 10 MB, 50 k lines | Index (seconds) | Works (uses `temp.txt` / ckpt) |
| 500 MB, 600 k lines | Index (longer) | Works after index finishes |
| 5 GB | Index | Works after index |
| 10 GB | Index (normal scroll, real line count) | Works after index |
| 50 GB | **Instant** Zero Scan | No index unless you disable instant mode and F5 |
| 2 TB | **Instant** (or Force Zero Scan) | Browse-only; search needs index |

### After index: “large file” flag (`FZeroScanMode`)

Even when the file **was** indexed, FastFile may set internal `FZeroScanMode` only when there is **no** line index and line count **> 500 000**, or when the **2 billion** airbag fired during scan, or when **Force Zero Scan** / instant open (≥ 15 GB) was used.

If `temp.txt` or `temp_ckpt.txt` exists, scroll and **Shift+End** use the **real** line count (`UsesProportionalZeroScanScroll` is false). **Find** and **Filter** use the index (`HasLineSearchIndex`). True instant Zero Scan (no index) is only when the open path skipped `TReadFileThread`.

### Manual overrides (menus + INI)

Preferences are saved in **`ASkin.ini`** under `[FastFile]`:

| INI key | Values | Menu (approx.) |
|---------|--------|----------------|
| `OpenFilePolicy` | `0` auto, `1` always index, `2` always instant | **View** → Open: automatic / always index / always instant |
| `ForceZeroScan` | `0` / `1` | **View** → Force Zero Scan |
| `FindCasePolicy` | `0` auto, `1` match case, `2` ignore case | **Edit** → Search: … |
| `FilterMatchPolicy` | `0` auto … `3` regex | **Edit** → Filter: … |
| `FilterCasePolicy` | `0` auto, `1` match case, `2` ignore case | **Edit** → Filter: … |

**Search / filter defaults (automatic, no extra dialogs):**

- Find case: sensitive only if the search text contains **uppercase** letters.  
- Filter mode: **contains**; `^…` / `( ) [ ] | ? \` → regex; trailing `*` → line **starts with**.  
- If you search without an index but the file is indexable (&lt; 10 GB and not forced instant), FastFile starts **F5** and continues the search when indexing completes.

### Scroll in instant Zero Scan (fix)

Without an index, the scrollbar is **proportional**, not exact line-by-line. Older builds used **2 B** virtual steps (`fileSize ÷ 2B` bytes per step), so scrolling to “line 20 000 000” on a 10 GB file already pointed past EOF (empty rows). Current builds call `EstimateZeroScanLineCount` (sample first 4 MB, count `#10`, refine with last 4 MB) so `totalLines` and the vertical bar approximate the real end of the file. **Shift+End** (v2.1.7.28+) runs a regressive scan on the proportional list and, for files **> 256 MB**, a full LF count in a background thread with progress — then updates `totalLines` and jumps to the last physical line. The mouse wheel drives only the external scrollbar (`Offset` ±1 per notch), not `WM_VSCROLL` on the ListView (which jumped millions of virtual rows).

**Files &lt; 15 GB** (e.g. your 10 GB file) open with a **real index** by default: normal line-by-line scroll, **Shift+End**, and Ctrl+F — unless **Force Zero Scan** is checked.

### 2 billion line airbag

While indexing, if the line counter reaches **2 000 000 000** (`TReadFileThread`), the scan stops to avoid Win32 `Integer` overflow in the ListView. The UI then behaves like Zero Scan with a virtual 2 B line cap. See [`fastfile_arquitetura_bigdata.md`](fastfile_arquitetura_bigdata.md) for SWAR, MMF, and scrollbar math.

For a **full technical specification** of why Find/Filter/Replace require a line index today, what can be ported to instant Zero Scan, sparse vs. dense index, 32-bit limits, and phased implementation (A–D), see [`DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md`](DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md). For a **consolidated impact summary** (feature matrix, Zero Scan + `EffectiveUseSegmentedHeavyOps`), see [`DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md`](DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md).

---

## Atomic write pattern

Used by every thread that modifies a file:

```
1. Open  ff_<tag>_<tick>_<tid>.tmp  for write  (OUT_BUFFER_SIZE = 64 KB buffer)
2. Read source via TMMFReader (does not lock the original)
3. Write transformed content to temp file
4. SUCCESS → RenameFile(tmp, original)   ← atomic on NTFS
5. FAILURE → DeleteFile(tmp)             ← original intact
6. Launch TReadFileThread to rebuild index
```

`UnBufferedTextWriter` provides the 64 KB buffered writer used in steps 1–3.

---

## Segmented heavy operations

Full specification: **[DOC_SEGMENTED_HEAVY_OPS.md](DOC_SEGMENTED_HEAVY_OPS.md)** (same folder as this README).

Controlled by **`SegmentHeavyOps`** (force) and **`SegmentHeavyOpsPolicy`** (auto / always / never) in **`ASkin.ini`**, configured under **Options** menu. Automatic mode uses **`EffectiveUseSegmentedHeavyOps`** in `MainUnit.pas` (file >100 MB, >500k lines, or ≥200 lines in the operation).

### Replace All — segmented mode (`TReplaceAllThread.TrySegmentedReplace`)

1. Reads `temp.txt` to get total line count.
2. Divides into segments of `FLinesPerSegment` lines (default **250,000**).
3. For each segment: creates an inner `TEditFileThread` (`FreeOnTerminate=False`) → writes `ff_rseg_<n>_*.tmp`.
4. Concatenates all segment temps into `ff_rall_*.tmp`.
5. Atomic rename → original file updated.
6. Cleans up segment temps.

Limit: `REPLACE_ALL_MATCH_LIMIT = 5,000,000` substitutions across the whole file (safety guard).

### Batch delete — segmented mode (`TrySegmentedBatchDelete`)

Same segmentation strategy: for each segment, writes only the **lines to keep** (inverse of selected), concatenates, atomic rename. Falls back to classic `DeleteFromStream` if index is missing or the file has only one segment.

---

## Session log

```
FastFileSessionHistory\
    ffhist_<FNV1a-32-hex>_<basename>.log
```

Each line in the log:

```
2026-04-25 14:30:00|EDT|42|old text excerpt|new text excerpt
```

Operations logged: `INS`, `EDT`, `DEL`, `RPLALL`.

Read back by `THistoryReloadThread` in `uCompareMergeUI`: scans the tail of the session log (256 KiB progress granularity), filters to the currently open file, colorizes entries by operation type, displays in `lvHistFile`.

---

## Main toolbar layout

Users can drag the main toolbar buttons, hide them, lock the positions and restore the default. `uToolbarOrder.pas` holds the order and hidden buttons by stable id (no UI); `uMainToolbar.pas` handles the drag, the menus and `[MainToolbar]` in `ASkin.ini`. `FitMainRibbons` lays the buttons out in that order. To add a button: put its id in `MAIN_TB_IDS`, then bind it in `TfrmMain.BindMainToolbar`. Test: `tests/agent/MainToolbarTest.dpr`.

## Compare / Merge and diff engine

Two separate tabs of the main window:

- **FastMerge** (`tabFastMerge`, Ctrl+Alt+H, `uFastMergeUI.pas`): compares and merges two files of any size. Screen in `uDiffMergePanel` / `uDiffMergeView`, engine in `uHugeDiff`. Tools menu: comparison by key (`uKeyDiff`), column rules (`uDiffRules`), merge by rule, three-way merge, patch apply (`uPatchApply`), export of only the differences (`uDiffExport`) and AI summary. Saves can be undone (`uSaveUndo`); operations go to an optional log (`uFastMergeLog`). The name is the same in all 30 languages.
- **Session history** (`tabMerge`, Ctrl+Shift+H, `uCompareMergeUI.pas`): changed lines, session events and file preview, colored by operation. The old range-based diff is still in this unit, hidden.

When FastMerge saves the open file, `CompareMergeFileHook` releases and reopens it in the main window, and `NotifyHistoryTouched` refreshes the history.

---

## Internationalization

`uI18n.pas` supports **30 languages** resolved at runtime:

```
en | pt-BR | es | fr | de | it | pl | pt-PT | ro | hu | cs | ja | zh-CN | zh-TW | ar | he | hi | ru | ko | nl | tr | uk | th | el | nb | sv | da | is | fi | vi
```

Two lookup tables per language (key-based and English-text-based), stored as sorted `TStringList` for O(log n) binary search (`FastIndexOfName`). At startup only **English + the active language** are populated (`PutNV` allow-list); other languages load on first switch.

```pascal
Tr('key', 'Default text')   // explicit key lookup
TrText('Default text')      // English text as key (most common)
ApplyTranslationsToForm(AForm)  // iterates all components recursively
```

Language code stored in `ASkin.ini → Language` (e.g. `pt-BR`, `zh-CN`, `zh-TW`). Changed via language combo → persisted immediately.

Hindi (`hi`, devanagari), Russian (`ru`), Korean (`ko`), Dutch (`nl`), Turkish (`tr`), Ukrainian (`uk`), Thai (`th`), Greek (`el`), Norwegian Bokmål (`nb`), Swedish (`sv`), Danish (`da`), Icelandic (`is`), Finnish (`fi`) and Vietnamese (`vi`) use **left-to-right** layouts. Only Arabic and Hebrew select RTL automatically; the existing manual BiDi override remains available.

The fourteen added catalogs live in `tools/i18n/*.json`, with a shared source snapshot in `tools/i18n/catalog.json`. `tools/gen_extra_i18n.py` validates every entry and emits `uI18nExtra.pas` offline using UTF-16 character constants (including surrogate pairs). It preserves Delphi format parameters, pipe separators and line breaks and refuses missing translations.

```text
tests\i18ndump\build.cmd
python tools\gen_extra_i18n.py --catalog
python tools\gen_extra_i18n.py --check
python tools\gen_extra_i18n.py
tests\i18ndump\build_tests.cmd
tests\i18ndump\build.cmd
python tools\gen_extra_i18n.py --check --runtime
```

After refreshing the source snapshot, update all fourteen translations and their catalog fingerprint before emission. Case-insensitive aliases must have the same translation; intentional unchanged technical tokens require explicit reasons. Never run external translation services on application source or UI text. Generated catalogs are compiled into the executable; no translation service or JSON file is required at runtime.

---

## Files on disk

All paths relative to `ExtractFilePath(Application.ExeName)` unless noted.

### Always present after first run

| File / Folder | Constant | Description |
|--------------|----------|-------------|
| `ASkin.ini` | `ASKIN_INI` | Main configuration (skin, language, window position, flags) |
| `Skins\` | `FOLDERSKIN` | AlphaControls skin theme files |
| `texture.bmp` | `TEXTURE` | Skin texture bitmap |
| `logo.bmp` | `LOGO` | Logo shown on loading overlay |
| `folders.xml` | `XMLFOLDERS` | TClientDataSet — folder data |
| `files.xml` | `XMLFILES` | TClientDataSet — file metadata |

### Created at runtime

| File | Constant | Description |
|------|----------|-------------|
| `temp.txt` | `TEMPFILE` | Line-offset index (20 bytes/line). Rebuilt on every file open. |
| `mru_files.ini` | — | Recent files list |
| `mru_location.ini` | — | MRU for the location field (25 items) |
| `mru_content.ini` | — | MRU for the search/content field (25 items) |
| `ff_*.tmp` | — | Atomic operation temporaries; cleaned up after each operation |
| `FastFileSessionHistory\ffhist_*.log` | — | Session logs (one per data file) |
| `Log_FastFile<ddmmyyyyhhnn>.txt` | — | Async error log (written by `LogAsync`) |
| `fastfile_deltas\<name>.delta` | — | Delta patch file saved by the Delta Editor |
| `extensionFiles.txt` | — | Extension list for open-file dialogs |
| `ConsumerAI.exe` | `CONSUMERAI` | External **AI Chat (SQL)** plugin (Python / PyInstaller, optional) |
| `ConsumerRAG.exe` | `CONSUMERRAG` | External **Advanced AI Chat (file)** RAG plugin (optional) |
| `ScriptEngine.exe` | `SCRIPTENGINE` | External Python script / tail-macro engine (optional) |
| `data\rag_workspace\` | — | LanceDB vector index for ConsumerRAG (kept when `--keep-workspace`; **purged on Cancel loading**) |
| `data\rag_answers\` | — | Optional Markdown exports of long RAG answers |
| `ConsumerRAG_startup.log` | — | Frozen-exe startup diagnostics (written by ConsumerRAG) |

---

## INI configuration keys (ASkin.ini)

Section: `[FastFile]`

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `SkinDirectory` | String | `<exe>\Skins` | Path to AlphaControls skin folder |
| `SkinName` | String | `Notes Plastic` | Active theme name |
| `SkinActive` | 0 / 1 | `1` | Enable / disable skinning |
| `Top` | Integer | — | Main window Y position |
| `Left` | Integer | — | Main window X position |
| `Language` | String | `pt-BR` | Active language code |
| `LanguageMRU` | String | — | Recent language codes, separated by `;` (v3.0.5.249) |
| `SegmentHeavyOps` | 0 / 1 | `0` | Enable segmented Replace All and batch delete |
| `OpenFilePolicy` | 0 / 1 / 2 | `0` | `0` = auto (≥10 GB → instant), `1` = always index, `2` = always instant |
| `ForceZeroScan` | 0 / 1 | `0` | Force instant Zero Scan on every open (strongest override) |
| `FindCasePolicy` | 0 / 1 / 2 | `0` | Find: auto / match case / ignore case |
| `FilterMatchPolicy` | 0 … 3 | `0` | Filter: auto / contains / prefix / regex |
| `FilterCasePolicy` | 0 / 1 / 2 | `0` | Filter: auto / match case / ignore case |

Read/written via `sStoreUtils.ReadIniInteger` / `WriteIniStr` (AlphaControls). Open/search/filter prefs use `TIniFile` in `LoadSmartSearchPrefs` / `SaveSmartSearchPrefs` (`MainUnit.pas`).

Line limits live in `[UserPrefs]` of the same INI (`uUserPrefs`): `AnonymizeMaxLines` 1000, `MergeMaxLines` 1000, `TranslateMaxLines` 40, `ExportClipboardMaxLines` 500, `ExportFileMaxLines` 100000, `InsertMaxLines` 2000, `SplitFilesMax` 100, `SplitPartsMax` 1000. An empty or out-of-range value returns to that default. Recent glob/grep commands are in `mru_search_cmd.ini`, section `[Commands]`.

---

## Async log

`ThreadFileLog.pas` — `LogAsync(FileName, Text)`:

```
GlobalLogThread (TThreadFileLog, lazy init)
  └── TThreadPool (1 worker thread)
        └── HandleLogRequest → LogToFile (AssignFile / Append / Writeln / CloseFile)
```

Log file name pattern: `Log_FastFile<ddmmyyyyhhnn>.txt` (e.g. `Log_FastFile25042026_1430.txt`).  
Written to the current working directory (usually the exe folder).  
Called from `uMMF` on mapping errors and from thread exception handlers.

---

## AI Chat plugins (ConsumerAI / ConsumerRAG)

Side panels and companions talk to FastFile over the **FFBRIDGE** pipe protocol (`FFBRIDGE|STATUS|…`, `PROMPT`, `OPTIONS`, `OUTPUT`). Binaries may be auto-downloaded from `hvogel.com.br/fastfile_executables/` when missing (see **v3.0.1.0**). Rebuild Python with `data-lake-duckdb-main\build_exe_lancedb.bat` / `build_exe_consumer_rag.bat`.

| UI (EN key → typical PT) | Shortcut | Plugin | Role |
|--------------------------|----------|--------|------|
| **AI Chat (SQL)** → *Chat IA (SQL)* | `Ctrl+Shift+A` | `ConsumerAI.exe` ← `ConsumerAI_LanceDB.py` | Ingest tabular / text into **DuckDB**; natural language → **SQL**; analytics / counts / filters |
| **Advanced AI Chat (file)** → *Chat IA avançado (arquivo)* | `Ctrl+Alt+R` | `ConsumerRAG.exe` ← `ConsumerRAG.py` + `rag_engine.py` | **RAG** over plain text/logs: stream **chunks**, local **embeddings** (`sentence-transformers`, vectors in **LanceDB**), generative answers via **Groq** (not SQL) |

Separate from both: menu **AI → FastFile Assistant** (`Ctrl+Alt+A`) — operational help / whitelisted editor actions (not the SQL or RAG chats).

### Advanced AI Chat (file) — bridge launch (current)

`StartConsumerRAGProcess` in `MainUnit.pas` runs approximately:

```
ConsumerRAG.exe -file "<path>" --bridge
  --answer-depth forensic --overview-depth thorough
  --top-k 32 --chunk-context-chars 8000 --max-context-chars 160000
  --max-answer-tokens 12000 --profile-scan-lines 2000000
  --overview-budget-seconds 45 --precision-mode aggressive
```

Optional slow path: add `--semantic-index --keep-workspace` for full local embeddings.
- **`--bridge` (default from FastFile):** **fast streaming** (`FastTextRAG`) — opens **any size** (MB…GB) in seconds; lexical retrieval + on-demand sampling. No full local embeddings at startup.
- **`--semantic-index` (opt-in):** full vector embeddings for the file (high quality, **slow** on large files / CPU). Use with `--keep-workspace` to reuse LanceDB under `data\rag_workspace`.
- **Status bar:** `Preparing...` / `Indexing... NN% · ETA …` then `Ready`.
- **Cancel loading:** stops the process, then `PurgeConsumerRAGTempData` deletes `data\rag_workspace` and `data\` beside the plugin so a new session starts clean.
- **Tokens vs embeddings:** embeddings (when enabled) are **local** (CPU/GPU time). Groq / LLM tokens are only for the answer context (top‑k excerpts), not the whole multi‑GB file.

### ConsumerAI (SQL chat)

Embedded panel path uses bridge similarly; older helper `TConsumerAI` (`UnConsumerAI.pas`) can also launch:

```
ConsumerAI.exe -file "<path>" -rp -prompt
```

Own logs: `ConsumerAI_startup.log`, `ConsumerAI_LanceDB_startup.log`, `ConsumerRAG_startup.log`.

Requires `GROQ_API_KEY` (and optional `GROQ_MODEL`, `EMBEDDING_MODEL`) via `.env` embedded in the PyInstaller build or the process environment.

---

## Third-party libraries

| Library | Location | Purpose |
|---------|----------|---------|
| **FastMM4** | `FastMM4-master\FastMM4.pas` | High-performance memory manager. Replaces the default Delphi allocator. `ReportMemoryLeaksOnShutdown=True` in DEBUG builds. |
| **FastCode** | `FastCode.Libraries-0.6.4\FastCode.pas` | Optimized RTL replacements (`Move`, `FillChar`, `Pos`, etc.). |
| **AlphaControls** | `Bpl\`, `Dcp\` | Visual component suite with runtime skinning (`TsSkinManager`, `sPanel`, `sListView`, `acTitleBar`, …). |
| **DSiWin32** | `DSiWin32.pas` | Win32 wrappers (processes, registry, services, events). |
| **MidasLib** | linked statically | Eliminates `midas.dll` dependency for `TClientDataSet`. |

---

## Global constants (UnConsts)

```pascal
APPLICATION_NAME              = 'FastFile'                 // also the [FastFile] INI section
APPLICATION_EDITION           = 'Professional'
APPLICATION_DISPLAY_NAME      = 'FastFile Professional'    // window title, About, idle logo
APPLICATION_VERSION           = '3.0.5.333'
ASKIN_INI                     = 'ASkin.ini'
XMLFOLDERS                    = 'folders.xml'
XMLFILES                      = 'files.xml'
CONSUMERAI                    = 'ConsumerAI.exe'
CONSUMERRAG                   = 'ConsumerRAG.exe'
SCRIPTENGINE                  = 'ScriptEngine.exe'
TEXTURE                       = 'texture.bmp'
LOGO                          = 'logo.bmp'
FOLDERSKIN                    = 'Skins'
TEMPFILE                      = 'temp.txt'
CHUNKFILE                     = 'chunk.txt'
OUT_BUFFER_SIZE               = 65536        // 64 KB I/O buffer
INDEX_RECORD_SIZE             = 20           // bytes per record in temp.txt
SIZEPARTFILE                  = 25000000     // 25 MB default split part size
MAX_FILESIZE_MEMORY_LIMIT_BYTES = 15958207655 // ~14.86 GB safety ceiling
```

---

## See also

- [apresentacao_fastfile.md](apresentacao_fastfile.md) — product presentation (PT-BR)
- [ARQUITETURA_TECNICA_FASTFILE.md](ARQUITETURA_TECNICA_FASTFILE.md) — full technical architecture document (PT-BR)
- [CHANGELOG_IMPLEMENTACOES.md](CHANGELOG_IMPLEMENTACOES.md) — implementation changelog (v2.1.6.x series)
- [ARQUIVOS_EXTERNOS_FASTFILE.md](ARQUIVOS_EXTERNOS_FASTFILE.md) — external files and resources reference
- [DOC_INDEXACAO_F5_MMF_WRITER.md](DOC_INDEXACAO_F5_MMF_WRITER.md) — F5 indexed open: `TMMFReader` + `TBufferedTextWriter` → `temp.txt` / `temp_ckpt.txt`
- [DOC_INDICE_CKPT_EXEMPLO.md](DOC_INDICE_CKPT_EXEMPLO.md) — sparse checkpoint walkthrough on `PI121106.txt` (line lookup, meta fields, partial last block)
- [DOC_COMPARAR_MESCLAR_HISTORICO_PASSO_A_PASSO.md](DOC_COMPARAR_MESCLAR_HISTORICO_PASSO_A_PASSO.md) — Compare/Merge step-by-step guide
