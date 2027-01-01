# Folio

A fast, native macOS app for a folder of Markdown notes, including an existing Obsidian vault. Written in [Blood](https://blood-lang.org/) and drawn with Metal: a 2 MB program that reads 700 notes in well under a tenth of a second.

![Folio showing a note with tasks, links and a table](docs/main.png)

Your notes stay plain `.md` files in a normal folder. There is no account, database or import, and you can keep using Obsidian on the same folder.

> Folio is a young personal project. Notes live in ordinary files, so keep a backup as you would for anything you care about. It is not affiliated with Obsidian.

## Install

You need an Apple silicon Mac with macOS 15 or later.

1. Download `Folio-<version>.zip` from [Releases](https://github.com/mifwar/folio/releases/latest) and unzip it.
2. Move `Folio.app` to `~/Applications` (the Applications folder in your home folder; create it if needed) or `/Applications`.
3. Open it. The app is not notarized by Apple, so macOS blocks it the first time: go to **System Settings → Privacy & Security** and choose **Open Anyway**.

New versions arrive through **Folio ▸ Check for Updates…**; see [Updates](#updates). To build it yourself, see [Build](#build).

## Choose your notes folder

Folio opens `~/obsidian-vault`. To use another folder, add this line to `~/.config/folio/keybindings.conf` and open Folio again:

```
vault = ~/path/to/your/notes
```

## How to use it

Click anywhere in a note and type. Only the line you are on shows its Markdown; the rest stays formatted. Changes save by themselves within 2 seconds.

| Do this | Keys |
|---|---|
| Find, open or create a note | `⌘O` (`⇧↵` creates) |
| Search all notes | `⇧⌘F` or `/` |
| Link to a note | type `[[` and part of its name |
| Open a link at the right, keeping this note in view | `⌘`-click it, or turn on **Open links at the right** in the `⋯` menu |
| See what else is in a note's folder | click the folder in the path above the note, or `-` in NORMAL mode (again for the folder above it) |
| Only the note, nothing else (zen) | `⌃Z` |
| New quick note | `⌘N` |
| New note or folder, search in a folder, rename, move or delete it, copy its path, reveal it in Finder | right-click the folder |
| Today's daily note | `⌃⇧T` |
| Rename / move / delete the note | `F2` / `⇧⌘M` / `⇧⌘⌫` twice |
| Preview, Split or Edit view | `⌘E` |
| Move between panes, and between the halves of Split | `⌃H` / `⌃L` |
| Jump back / forward in note history | `⌃O` / `⌃I` or `⌘[` / `⌘]` |
| Split the pane / close it | `⌘D` / `⇧⌘W` |
| New tab / close tab, then the pane, then Folio | `⌘T` / `⌘W` |
| Add a picture | drop it on a line of the note, or copy it and press `⌘V` |
| Tick a task | click it, or `Space` in NORMAL mode |
| Graph of links (point at a dot to see its links, click to open it, drag it to pull its neighbours along, drag elsewhere to move the view, scroll to zoom) | `⇧⌘G` |
| Change the colours | `⇧⌘D` |
| Settings (a text file; `⌘R` applies it) | `⌘,` |
| All shortcuts | `?` |

**Vim keys are on by default.** Press `i` to type and `Esc` (or `jk`) to go back to NORMAL mode. `⇧⌘V` turns them off.

![Finding a note with the quick switcher](docs/pick.png)

## What it does

- **Links that keep working.** Renaming or moving a note updates every `[[link]]` to it. Backlinks, outline and tags are in the right-hand panel.
- **Side by side.** Split into as many panes as you like, each with its own tabs. In Split view you can edit either half: the Markdown or the formatted note.
- **Opens where you left off.** Quitting keeps your tabs, panes, cursor and scroll position for next time.
- **Safe with sync.** Edits made in Obsidian, on your phone or on another Mac appear within about 6 seconds. If a note changed elsewhere while you were editing it, Folio never overwrites it: `:w!` keeps yours, `:e!` loads the other.
- **Pictures.** An image you drop or paste is saved as a file in your notes (the attachment folder set in Obsidian, or `_Media`) and shown in the note. Pictures also work inside a sentence, a list or a table, as SVG, and from the web with `![](https://…)`. `![[name.png|300]]` sets the width; inside a table write `![[name.png\|300]]`, as in Obsidian. A web picture is downloaded from its site when you open the note, then kept on your Mac.
- **Deleting is reversible.** Deleted notes go to the macOS Trash.
- **Vim editing.** Counts (`3dd`), motions (`dw`, `cj`, `dG`), text objects (`ciw`, `di(`, ``ya` ``), undo, `zz` / `zt` / `zb`, and commands such as `:w`, `:q`, `:vsp`, `:move` and `:42`.
- **VISUAL mode.** `v` or `V`, then move and press `d`, `c`, `y` or `p`; `J` / `K` move the lines. `Space` `w` and a mark wraps the selection: `(` `[` `{` `"` `'` `` ` ``, `b` bold, `i` italic, `h` highlight, `c` code block.
- **Code in colour.** Fenced blocks are coloured for JavaScript/TypeScript, Python, shell, JSON, YAML, HTML, CSS, SQL, Go, Rust, Swift, C, Java and more, from the name after the backticks.
- **Closes what you open.** Brackets, quotes and backticks come in pairs, and Enter after ```` ```js ```` adds the closing fence. `auto_pairs = off` in the settings turns it off.
- **Six colour schemes.** `mocha`, `tokyonight`, `gruvbox`, `nord`, `rosepine` and `latte`; pick one with `:cs nord`.
- **Your own keys.** Edit `~/.config/folio/keybindings.conf`, then press `⌘R`.

![A note with pictures in a sentence, a task and a table](docs/pictures.png)

![Two notes side by side, one with its Markdown source](docs/split.png)

The graph (`⇧⌘G`) shows how your notes link to each other:

![Graph of 121 linked notes with their titles](docs/graph.png)

### From the command line

Two commands tidy notes without opening the window, for scripts and coding agents. Everything else (writing, searching, reading) is plain files.

```sh
folio mv "00 Quick Notes/x.md" "03 Resources/Better name.md"   # rename or move, and update every link to it
folio mv --dry-run "a/Plan.md" "04 Archive/"                   # only show what would change
folio check                                                    # broken links, notes nothing links to, shared names
```

Both use your notes folder unless you add `--vault DIR`. `mv` never replaces a note, moves one note at a time, and names any note whose links it could not update. `check` changes nothing. Folio can stay open meanwhile. If `folio` is not found, run `~/Applications/Folio.app/Contents/MacOS/folio`.

### Folders it expects

Some shortcuts assume a numbered layout: `00 Quick Notes`, `01 Project`, `02 Areas`, `03 Resources` and `04 Archive`. New quick notes go to `00 Quick Notes`, daily notes to `02 Areas/Tasks/Daily` (from `Templates/Daily Notes.md` if you have one), and a note called `Home` opens the first time. Other layouts work, but `⌘2` to `⌘6`, which filter the file list by these folders, will not match them, and these names cannot be changed in settings yet.

### Not supported

Obsidian plugins, Dataview, callouts, Mermaid, math and canvas. Web pictures need an `https` address.

## Build

Install [Blood](https://blood-lang.org/), then:

```sh
blood check && blood test
blood build --release -o folio
./folio ~/path/to/your/notes
```

`scripts/release.sh --dry-run` builds the whole app at `dist/Folio.app`. `./folio --bench` prints how long it takes to read your notes.

## Updates

Folio looks for a new version when it opens and every 4 hours, by asking GitHub for the latest release. When there is one, **Update to X** appears in the bottom bar.

- **Folio ▸ Check for Updates…** (or `:update`) looks right away. **Update and Restart** saves your notes, installs the new version and opens Folio again.
- If you choose Later, the update installs the next time you quit.

No account is needed. Your notes and `~/.config/folio` are not touched.

The work is done by a small script inside the app, [`folio-update`](scripts/folio-update). You can also run it yourself, for example to install Folio on another Mac without a browser:

```sh
mkdir -p ~/.local/bin
curl -fsSL -o ~/.local/bin/folio-update https://github.com/mifwar/folio/releases/latest/download/folio-update
chmod +x ~/.local/bin/folio-update
~/.local/bin/folio-update
```

- `folio-update --rollback` goes back to the previous version (close Folio first). Only a version newer than the one you left is installed after that.
- `folio-update --install-agent` also updates while Folio is closed: at login and every 4 hours. `--uninstall-agent` stops that. Its log is `~/Library/Logs/folio-update.log`.

The previous version is kept in `~/Library/Application Support/folio-update`, and an interrupted update is repaired on the next run. `~/.local/bin/folio` becomes a link to the app's binary.

**What the checks prove.** The SHA-256, the signature, the bundle id and the version are all checked before the installed app is touched. The app is ad-hoc signed, so this shows the download is complete and unaltered since it was built, not who built it. Trust rests on access to this GitHub repo.

### Publish a release

1. Raise `version` in `package.blood`, commit and push to `main`.
2. Run `scripts/release.sh` (needs `gh`, logged in).

It refuses to run unless `main` is clean and matches `origin/main` and the version is new. It then runs the checks and tests, builds and signs the app, and publishes `v<version>` with the zip, its SHA-256 and `folio-update`. `--dry-run` builds and checks `dist/Folio-<version>.zip` from any branch without publishing. `scripts/test-updater.sh` tests both scripts in a temporary home folder.

## License

[MIT](LICENSE)
