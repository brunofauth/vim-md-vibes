vim9script

# Autoload script for the md-headings filetype plugin.
# Language:    Markdown
# Last Change: 2026 Aug 08

# An ATX heading: one or more '#' followed by a space, indented by at most
# three spaces.  A fourth space would make the line an indented code block, so
# the bound is CommonMark's rather than arbitrary.
#
# '\zs' starts the match at the first '#', which is what puts the reported
# column on the marker instead of on the indent.
#
# '\m' is explicit so that a user's 'magic' setting cannot change how the
# pattern is read - |matchbufline()| honours those options, see
# |match-pattern|.
const HEADING_PATTERN = '\m^ \{0,3}\zs#\+ '

const LIST_TITLE = 'Markdown headings'

# A code fence: three or more backticks or tildes, indented by at most three
# spaces.  '\~' is escaped because '~' is special when 'magic' is on.
const FENCE_MARKER = '\m^ \{0,3}\zs\%(`\{3,}\|\~\{3,}\)'

# The same fence with nothing but white space after it, i.e. shaped like a
# closing fence.  An info string is only allowed on an opening fence.
const FENCE_CLOSING = '\m^ \{0,3}\%(`\{3,}\|\~\{3,}\)\s*$'

# The info string of an opening fence, everything after the marker.
const FENCE_INFO = '\m^ \{0,3}\%(`\{3,}\|\~\{3,}\)\zs.*'

# Setext underlines, and the heading level each one denotes.
const SETEXT_UNDERLINES = [
    {pattern: '\m^ \{0,3}=\+\s*$', level: 1},
    {pattern: '\m^ \{0,3}-\+\s*$', level: 2},
]

# Line shapes that cannot be the text of a setext heading, because CommonMark
# requires that text to be an ordinary paragraph line.  Anything matching one
# of these leaves a following '---' to be read as a thematic break instead.
const NOT_PARAGRAPH = [
    '\m^\s*$',                                 # blank
    '\m^ \{0,3}#',                             # ATX heading
    '\m^ \{0,3}>',                             # blockquote
    '\m^ \{0,3}\%([-*+]\|\d\+[.)]\)\%(\s\|$\)',  # list item
    '\m^ \{0,3}\%(\*\s*\)\{3,}$',              # thematic break
    '\m^ \{0,3}\%(-\s*\)\{3,}$',
    '\m^ \{0,3}\%(_\s*\)\{3,}$',
]

# The 0-based index of the line closing a YAML front matter block, or -1 when
# the buffer does not open with one.  A block that is never closed does not
# count, so an ordinary document starting with a thematic break is unaffected.
def FrontMatterEnd(lines: list<string>): number
    # {{{
    if empty(lines) || lines[0] !~ '\m^---\s*$'
        return -1
    endif

    for i in range(1, len(lines) - 1)
        if lines[i] =~ '\m^\%(---\|\.\.\.\)\s*$'
            return i
        endif
    endfor

    return -1
enddef # }}}

# The set of 1-based line numbers of {lines} that belong to a leading YAML
# front matter block, delimiters included.  Without this, the closing '---' of
# a Jekyll or Hugo note reads as a setext underline and turns the last YAML key
# into a heading.
def FrontMatterLines(lines: list<string>): dict<bool>
    # {{{
    var skipped: dict<bool> = {}

    for i in range(FrontMatterEnd(lines) + 1)
        skipped[i + 1] = true
    endfor

    return skipped
enddef # }}}

# The set of 1-based line numbers of {lines} inside a fenced code block, fence
# lines included.  Scanning starts past any front matter.
#
# Fences are tracked textually rather than through |synID()|: the syntax engine
# is unavailable with ':syntax off', and Vim's own markdown syntax tags a fence
# with a highlighted language as markdownHighlight_<lang> rather than
# markdownCodeBlock, so a group-name test misses exactly the blocks that most
# often contain '#' lines.
#
# Follows CommonMark closely enough for this purpose: a closing fence must use
# the same character as its opening fence and be at least as long, so a '```'
# inside a '~~~' block does not end it, and an unclosed fence runs to the end
# of the buffer.
def FencedLines(lines: list<string>): dict<bool>
    # {{{
    var skipped: dict<bool> = {}

    var fence_char = ''  # '`' or '~' while a block is open, empty otherwise
    var fence_len = 0

    for i in range(FrontMatterEnd(lines) + 1, len(lines) - 1)
        var line = lines[i]
        var marker = matchstr(line, FENCE_MARKER)

        if fence_char == ''
            # A backtick opening fence may not carry a backtick in its info string;
            # a tilde fence may.
            if !empty(marker)
                    && !(marker[0] == '`' && matchstr(line, FENCE_INFO) =~ '`')
                fence_char = marker[0]
                fence_len = len(marker)
                skipped[i + 1] = true
            endif
            continue
        endif

        skipped[i + 1] = true

        if !empty(marker) && marker[0] == fence_char && len(marker) >= fence_len
                && line =~ FENCE_CLOSING
            fence_char = ''
            fence_len = 0
        endif
    endfor

    return skipped
enddef # }}}

# The heading level {line} underlines, or 0 when it is not a setext underline.
def UnderlineLevel(line: string): number
    # {{{
    for underline in SETEXT_UNDERLINES
        if line =~ underline.pattern
            return underline.level
        endif
    endfor

    return 0
enddef # }}}

def IsParagraph(line: string): bool
    # {{{
    return indexof(NOT_PARAGRAPH, (_, pattern) => line =~ pattern) < 0
enddef # }}}

# Setext headings in {lines}: a paragraph line underlined by '=' (level 1) or
# '-' (level 2).  Reported against the text line rather than the underline, so
# that jumping to an entry lands on the title.
#
# The text is rewritten to the equivalent ATX form, '# Title', so that every
# entry in the list shows its depth the same way.
def SetextHeadings(buf: number, lines: list<string>,
        # {{{
                   skipped: dict<bool>): list<dict<any>>
    var items: list<dict<any>> = []

    var i = 0
    while i < len(lines) - 1
        var level = UnderlineLevel(lines[i + 1])

        # An underline is consumed together with its text, so that the '===' of
        # "Foo/===/===" cannot go on to underline the line above it.
        if level > 0 && IsParagraph(lines[i])
                && !skipped->has_key(i + 1) && !skipped->has_key(i + 2)
            items->add({
                bufnr: buf,
                lnum: i + 1,
                # As for ATX, the column is where the heading text begins, not where
                # its indent does.
                col: match(lines[i], '\S') + 1,
                text: repeat('#', level) .. ' ' .. trim(lines[i]),
                valid: true,
            })
            i += 2
            continue
        endif

        i += 1
    endwhile

    return items
enddef # }}}

# ATX headings in {lines}, as |setqflist()| items.  matchbufline() reports only
# the matched text ('## '), so the full line is taken from the buffer contents
# fetched alongside it, with its indent trimmed so that the list keeps a
# straight left edge however deeply a heading is indented.
def AtxHeadings(buf: number, lines: list<string>,
        # {{{
                skipped: dict<bool>): list<dict<any>>
    var items: list<dict<any>> = []

    for m in matchbufline(buf, HEADING_PATTERN, 1, '$')
        var lnum: number = m.lnum
        if skipped->has_key(lnum)
            continue
        endif
        items->add({
            bufnr: buf,
            lnum: lnum,
            col: m.byteidx + 1,
            text: trim(lines[lnum - 1], '', 1),
            valid: true,
        })
    endfor

    return items
enddef # }}}

# Every heading in buffer {buf}, in buffer order.
def Collect(buf: number): list<dict<any>>
    # {{{
    var lines = getbufline(buf, 1, '$')

    # Front matter is always skipped; code blocks are skipped on request.
    var skipped = FrontMatterLines(lines)
    if get(g:, 'md_headings_skip_code_blocks', true)
        skipped->extend(FencedLines(lines))
    endif

    var items = AtxHeadings(buf, lines, skipped)

    if get(g:, 'md_headings_setext', true)
        items += SetextHeadings(buf, lines, skipped)
        items->sort((a, b) => a.lnum - b.lnum)
    endif

    return items
enddef # }}}

# Replace the location list of the current window with the current buffer's
# markdown headings, then open the location list window and move the cursor
# into it.  When nothing matches, the list is emptied and no window is opened.
export def Loclist()
    # {{{
    var buf = bufnr('%')
    var items = Collect(buf)

    setloclist(0, [], 'r', {items: items, title: LIST_TITLE})

    if empty(items)
        echohl WarningMsg
        echomsg 'md-headings: no headings found'
        echohl None
        return
    endif

    lopen
enddef # }}}

# vim: et sts=4 sw=4 ts=4 fen fdm=marker fdl=0
