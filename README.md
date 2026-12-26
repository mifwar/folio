# folio

A fast, native macOS Metal GPU Obsidian Vault app written in [Blood](https://blood-lang.org/).

Indexes 700+ Markdown notes, `[[wikilinks]]`, backlinks, and YAML tags in ~50 ms using parallel tasks (`std.tasks.par_map`) and compiles to a ~2 MB native binary with zero Electron overhead.

## Features

- **Native Metal GPU UI** (`pkg/ui` + `pkg/ui/app`) with smooth transitions and Catppuccin / Tokyo Night / Gruvbox / Nord / Rosé Pine / Latte colorschemes
- **Collapsible folder tree** with continuous 1 px tree connectors, PARA quick filters, and live search (`/` or `⌘K`) with inline yellow highlight badges
- **Rich Markdown Preview** with YAML frontmatter stripping, clickable `[[wikilinks]]`, inline `**bold**`, `` `code` ``, `[links](url)`, GFM tables (including wikilinks inside table cells), and click-to-edit lines
- **Multi-tab & 2-pane split** (`⌘D` split pane, `⌘T`/`⌘W` tabs, `Ctrl+h`/`Ctrl+l`/`Tab` tmux-style pane focus, `z` Zen zoom)
- **Modal Vim editing** with GPU-animated blinking caret, Normal/Insert modes, `jk` escape sequence, count prefixes (`5j`, `3dd`, `2yy`, `4x`, `12G`), operator-motions (`dj`, `dk`, `yj`, `cj`, `dw`, `cw`, `d$`, `c$`, `dG`), undo (`u`), and Ex command bar (`:w`, `:q`, `:wq`, `:cs <theme>`, `:<line>`)
- **Custom config & keybindings** at `~/.config/folio/keybindings.conf` (hot-reload with `r` / `⌘R`)

## Build & Run

```sh
blood check
blood test
blood build --release -o folio
./folio [optional-vault-path]   # defaults to ~/obsidian-vault
./folio --bench                 # print vault index timing and exit
```

## Colorschemes

Cycle with `t` / `⇧⌘D` or switch directly via `:cs <name>` / `:colorscheme <name>`:
- `mocha` (Catppuccin Mocha)
- `tokyonight` (Tokyo Night)
- `gruvbox` (Gruvbox Dark)
- `nord` (Nord)
- `rosepine` (Rosé Pine)
- `latte` (Catppuccin Latte)
