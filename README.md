# Folder Tree PDF

English · [简体中文](README.zh-CN.md)

Export any folder tree to a clean, monospaced PDF directly from Windows File Explorer. Choose one level, two levels, or the full visible tree, and optionally annotate folders with inline notes. Uses only built-in Windows components, with no third-party dependencies.

![Windows context menu showing Export Folder Tree to PDF with One level, Two levels, and All levels](docs/images/01-context-menu.png)

## Install

Requires Windows PowerShell 5.1, Windows Script Host with VBScript, and Microsoft Print to PDF.

Run the installer from the repository root in PowerShell. It installs for your Windows account only—no administrator privileges required—by copying the scripts to `%LOCALAPPDATA%\FolderTreePdf` and registering the context menu in your user registry.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Install.ps1
```

## Export a folder tree

1. Right-click a folder in File Explorer (on Windows 11, open **Show more options** first).
2. Open **Export Folder Tree to PDF** and choose a depth:
   - **One level** — immediate subfolders and files.
   - **Two levels** — immediate contents, plus one level inside each subfolder.
   - **All levels** — the full visible tree.
3. The PDF is generated silently in the background and saved next to the selected folder. Repeated exports append `(2)`, `(3)`, and so on without overwriting existing files.

Folders are listed before files (sorted alphabetically within each group), hidden items are skipped, and directory links or junctions are shown as leaf entries without recursing. Long lines wrap cleanly with tree indentation and paginate automatically.

### Compare the three depths

All six previews below come from the same subset of paths in [RVDLAB](https://github.com/Strtus/rvd-railbench):

| Depth | Lines | With notes | Without notes |
| --- | ---: | --- | --- |
| One level | 9 | [View](docs/images/02-depth-one.png) | [View](docs/images/05-depth-one-no-notes.png) |
| Two levels | 23 | [View](docs/images/03-depth-two.png) | [View](docs/images/06-depth-two-no-notes.png) |
| All levels | 50 | [View](docs/images/04-depth-all.png) | [View](docs/images/07-depth-all-no-notes.png) |

![Two-level RVDLAB folder tree with inline notes next to selected folders](docs/images/03-depth-two.png)

## Add folder notes

Place a UTF-8 file named `.folder-note.txt` inside any folder you want to describe (including the root folder) and write a short one-line description on the first line. The exporter appends it next to the folder name:

```text
├── configs/  # Rail and simulation settings
```

- `.folder-note.txt` itself is omitted from the exported tree.
- If a folder has no usable `.folder-note.txt`, the exporter falls back to a plain-text `InfoTip` in `desktop.ini`.
- Cloud-only placeholder files and linked folders are skipped when reading notes, so exports never trigger on-demand cloud downloads or fail on unreadable note files.
- AI coding agents can write `.folder-note.txt` when creating folders using the same convention, keeping exported trees self-documenting.

## Export from PowerShell

Run the exporter directly from the repository root to choose a custom output path or automate exports:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\src\Export-FolderTreePdf.ps1 -Folder .\src -OutputPdf .\src-tree.pdf -Depth 2
```

- `-Folder` — Path to the directory to export.
- `-OutputPdf` — New `.pdf` file path inside an existing directory (existing files are not overwritten).
- `-Depth` — Optional non-negative integer depth limit; omit to export all levels.

## Uninstall

Remove the context menu entry and clean up the scripts installed in `%LOCALAPPDATA%\FolderTreePdf`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Uninstall.ps1
```
