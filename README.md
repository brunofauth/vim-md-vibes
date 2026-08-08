# vim-md-plugin

## Description

A Vim 9 script filetype plugin for markdown. Currently, it provides:

- `<Plug>` mapping target that fills the current window's **location list**
  with every heading (both ATX and setext style )in the buffer.
- `:MdHeadings`, the same thing as a command, for when a mapping isn't what you
  want. Buffer-local to markdown buffers, like the mapping.


### Caveats on Heading Detection and Presentation

ATX headings may be indented up to 3 spaces, CommonMark's bound — a fourth
space makes the line an indented code block, so `    #### Foo` and tab-indented
headings are deliberately not reported. The column points at where the heading
text begins (the first `#`, or the first character of a setext title), and
leading whitespace is trimmed from the entry text so the list keeps a straight
left edge.

```
notes.md|1 col 1| # Project notes
notes.md|5 col 1| ## Setup
notes.md|9 col 1| ## Background
notes.md|14 col 4| #### Indented heading
```


## Requirements

Vim 9.1.0009 or later (`matchbufline()`), with `filetype plugin on`.

## Install

As a package:

```sh
mkdir -p ~/.vim/pack/md/start
cp -r vim-md-plugin ~/.vim/pack/md/start/
```

Or put the directory anywhere on your `'runtimepath'`. Help tags are already
generated, so `:help md-headings` works once the plugin is on the runtimepath.

## Use

No key is mapped by default. The `<Plug>` target is buffer-local — it exists
only in markdown buffers — so the tidiest place to bind it is an after-ftplugin:

```vim
" ~/.vim/after/ftplugin/markdown.vim
nmap <buffer> <LocalLeader>h <Plug>(md-headings-loclist)
```

A global mapping in your vimrc also resolves correctly inside markdown buffers,
though it will do nothing in non-markdown ones:

```vim
nmap <Leader>h <Plug>(md-headings-loclist)
```

Use `:nmap`, not `:nnoremap` — a `<Plug>` target only works when the right-hand
side is looked up recursively.

If you'd rather not map a key, `:MdHeadings` does the same thing. It's defined
only in markdown buffers, takes no arguments, and is `-bar` so another command
can follow it:

```vim
:MdHeadings | wincmd p
```

## Behaviour

- The location list is **replaced** and titled `Markdown headings`.
- On success `:lopen` runs and the cursor moves into the location list window.
- With no matches the list is emptied, a warning is echoed, and no window opens.
- Entries carry `bufnr`/`lnum`/`col`, so `<CR>`, `:ll` and friends jump normally.

The buffer is read with `getbufline()` + `matchbufline()` rather than
`:lvimgrep`, which means unwritten changes are matched, unnamed buffers work,
the cursor and jumplist are untouched, and `'wrapscan'`/`'ignorecase'` have no
effect on the result.

## Setext headings detection and presentation caveats

A setext heading (`Title` underlined by `===` or `---`) is reported against the
**text** line, not the underline, so jumping lands on the title. Its entry text
is rewritten to the equivalent ATX form — `# Title`, `## Title` — so a mixed
document still reads as an outline.

`Foo` followed by `---` is ambiguous (heading vs. thematic break). CommonMark
resolves it in favour of the heading, and so does this plugin: the underline
only counts when the line above is an ordinary paragraph line, which excludes
blank lines, ATX headings, blockquotes, list items, and thematic breaks
(`***`, `___`, and the spaced `- - -`). An underline is consumed with its text,
so in `Foo/===/===` the second `===` cannot underline the first. Both title and
underline may be indented up to 3 spaces, the underline may carry trailing
whitespace, and a single `-` counts.

To report ATX headings only:

```vim
let g:md_headings_setext = 0
```

## Front matter

A YAML front matter block at the top of the buffer is skipped, so the closing
`---` of a Jekyll/Hugo/Obsidian note doesn't turn the last YAML key into an H2.
A block only counts when line 1 is exactly `---` and a later line is exactly
`---` or `...`; an unclosed block is not front matter, so a document starting
with a thematic break is unaffected. This is independent of the code-block
setting below.

## Code blocks

Lines inside fenced code blocks are skipped, so `#` comments in a ```` ```sh ````
block are not mistaken for headings and a `===` inside a block does not
underline the line above it.

Fences are tracked by reading the text rather than by asking the syntax engine,
which keeps this working with `:syntax off` and under any markdown syntax
plugin. It also sidesteps a trap: Vim's own markdown syntax only tags a fence
`markdownCodeBlock` when it has no highlighted language — once
`g:markdown_fenced_languages` applies, the region is `markdownHighlight_<lang>`
and column 1 inside it reports the nested group (`shComment` etc.), so a
`synID()` test misses exactly the blocks that tend to contain `#` lines.

CommonMark's rules are followed as far as they matter: a fence is 3+ backticks
or tildes indented at most 3 spaces; a closing fence must match the opening
character, be at least as long, and carry no info string (so ```` ``` ```` does
not close a `~~~` block); a backtick fence may not have a backtick in its info
string; an unclosed fence runs to end of buffer. Indented four-space code blocks
need no handling — the heading pattern is anchored at column one.

To turn the filtering off:

```vim
let g:md_headings_skip_code_blocks = 0
```

## Layout

```
autoload/mdheadings.vim   the implementation, loaded on first use
ftplugin/markdown.vim     defines <Plug>(md-headings-loclist) and :MdHeadings,
                          both buffer-local
doc/md-headings.txt       :help md-headings
```

`ftplugin/markdown.vim` deliberately neither checks nor sets `b:did_ftplugin`:
it supplements the markdown ftplugin shipped with Vim rather than replacing it,
and claiming that variable would make `$VIMRUNTIME/ftplugin/markdown.vim` finish
early. It appends its own undo commands to `b:undo_ftplugin`.
