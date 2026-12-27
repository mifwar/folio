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
- **Autosave** within 2 seconds of an edit and again on quit. A note that changed outside folio is never overwritten: `:w!` keeps your version, `:e!` loads the one on disk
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
