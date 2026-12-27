# folio

A fast, native macOS Metal GPU Obsidian Vault app written in [Blood](https://blood-lang.org/).

Indexes 700+ Markdown notes, `[[wikilinks]]`, backlinks, and YAML tags in ~50 ms using parallel tasks (`std.tasks.par_map`) and compiles to a ~2 MB native binary with zero Electron overhead.

## Features

- **Native Metal GPU UI** (`pkg/ui` + `pkg/ui/app`) with native Retina SF Symbols, spring-gliding `Preview | Split | Edit` segmented control, smooth accordion folder transitions, and 6 colorschemes
- **Collapsible folder tree** with continuous 1 px tree connectors, PARA quick filters, and live search (`/`, `⇧⌘F` or `⌘K`) with inline yellow highlight badges
- **Live Preview editing**: click anywhere in the rendered note and type; only the caret's line shows its markdown syntax. Collapsed YAML frontmatter, clickable `[[wikilinks]]`, inline `**bold**`, `` `code` ``, `[links](url)`, zebra-striped GFM tables (including wikilinks inside cells), task checkboxes (click, or `Space` in NORMAL mode; done ones are struck through), and list continuation on Enter
- **Rex-style unlimited N-pane splits & multi-tab** (`⌘D` split right, `Ctrl+d` split down, draggable 5 px resize handles, `⇧⌘W` close pane, `⌘T`/`⌘W` tabs, `Ctrl+h`/`Ctrl+l`/`Tab` pane focus ring, `z` Zen zoom)
- **Quick switcher** (`⌘O`): recent notes first, matches names and folders, `⌘↵` opens a new tab, `⇧↵` creates the note (type `Folder/Name` to choose where). `⇧⌘O` opens the note in its default app
- **Link autocomplete**: type `[[` and part of a name, `↵` or `Tab` inserts the link
- **Rename** (`F2` / `⇧⌘R`) also updates every `[[link]]` to the note, whether written as a title or a path
- **Move** (`⇧⌘M`, `:move`) lists folders to move the note to, or creates one (`⇧↵`), and updates links that name the old folder
- **Delete** (`⇧⌘⌫` twice, or `:delete`) moves the note to the macOS Trash
- **Autosave** within 2 seconds of an edit and again on quit. A note that changed outside folio is never overwritten: `:w!` keeps your version, `:e!` loads the one on disk
- **Outside changes appear by themselves** within about 6 seconds: edits, new notes and removals from Obsidian, sync or another Mac. Notes with unsaved edits are left alone
- **Mouse selection** works across links and tables; in NORMAL mode `d`, `y`, `c`, `x` and `p` act on it
- **Modal Vim editing** with GPU-animated blinking caret, Normal/Insert modes, `jk` escape sequence, count prefixes (`5j`, `3dd`, `2yy`, `4x`, `12G`), operator-motions (`dj`, `dk`, `yj`, `cj`, `dw`, `cw`, `d$`, `c$`, `dG`), undo (`u`), and Ex command bar (`:w`, `:w!`, `:e!`, `:q`, `:q!`, `:wq`, `:vsp`, `:hsp`, `:cs <theme>`, `:<line>`)
- **Custom config & keybindings** at `~/.config/folio/keybindings.conf` (hot-reload with `r` / `⌘R`)

## Build & Install

```sh
blood check
blood test
blood build --release -o folio
./folio [optional-vault-path]   # defaults to ~/obsidian-vault
./folio --bench                 # print vault index timing and exit
```

To install as a standalone macOS app in `~/Applications/Folio.app`:

```sh
cp folio ~/.local/bin/folio
cp folio ~/Applications/Folio.app/Contents/MacOS/folio
codesign --force --deep --sign - ~/Applications/Folio.app
open -a Folio
```

## Colorschemes

Cycle with `t` / `⇧⌘D` or switch directly via `:cs <name>` / `:colorscheme <name>`:
- `mocha` (Catppuccin Mocha)
- `tokyonight` (Tokyo Night)
- `gruvbox` (Gruvbox Dark)
- `nord` (Nord)
- `rosepine` (Rosé Pine)
- `latte` (Catppuccin Latte)

## Releases and updates

Folio is built on one Mac and published as a GitHub Release. Every Mac, including that one, installs it from there with `folio-update`. Neither script needs anything beyond macOS and a logged-in [`gh`](https://cli.github.com/); only the release Mac needs Blood.

### Publish a release

1. Raise `version` in `package.blood` as part of a normal change, merge it and pull `main`. Nothing is edited or committed during a release, so the tag always points at the exact `main` commit that was built.
2. Run `scripts/release.sh`.

It refuses to run unless `main` is clean and matches `origin/main` and the version is new. It then runs `blood check` and `blood test`, builds and signs the whole app from this repo (`packaging/` and `assets/`), writes the version into its `Info.plist`, and publishes `v<version>` with the zip, its SHA-256 and `folio-update`. `scripts/release.sh --dry-run` builds and checks `dist/Folio-<version>.zip` from any branch without publishing.

### Set up a Mac

No checkout or compiler is needed. Install `gh` (`brew install gh`), run `gh auth login` with an account that can read this repo, close Folio, then:

```sh
mkdir -p ~/.local/bin
gh release download -R mifwar/folio -p folio-update -D ~/.local/bin --clobber
chmod +x ~/.local/bin/folio-update
~/.local/bin/folio-update                  # install or update now
~/.local/bin/folio-update --install-agent  # then at login and every 4 hours
```

`folio-update` does not update itself; repeat the first three commands to get a newer one.

- `folio-update --rollback` goes back to the previous version (close Folio first). The version you left is not reinstalled automatically, only a newer one. Run it again to return.
- `folio-update --uninstall-agent` stops automatic updates. The log is `~/Library/Logs/folio-update.log`.

An update waits while Folio is open and never quits it, so if Folio is always open, close it and run `folio-update`. An interrupted swap is repaired on the next run. `~/.local/bin/folio` becomes a link to the app's binary; the file it replaces is kept in `~/Library/Application Support/folio-update`, next to the previous version. Your vault and `~/.config/folio` are not touched.

**What the checks prove.** The SHA-256, the signature, the bundle id and the version are all checked before the installed app is touched. The app is ad-hoc signed, so this shows the download is complete and unaltered since it was built, not who built it. Anyone who can publish releases in this repo can ship an app that passes; trust rests on GitHub access.
