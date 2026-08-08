vim9script

# Vim filetype plugin
# Language:    Markdown
# Purpose:     Define <Plug>(md-headings-loclist), a mapping target that fills
#              the location list with the buffer's ATX headings.
# Last Change: 2026 Aug 08

# This plugin supplements the markdown filetype plugin shipped with Vim rather
# than replacing it, so it deliberately neither checks nor sets
# |b:did_ftplugin|: claiming that variable would make
# $VIMRUNTIME/ftplugin/markdown.vim finish early and cost the buffer its
# 'commentstring', 'formatoptions', [[ and ]] mappings, and so on.
if exists('b:did_md_headings_ftplugin')
    finish
endif
b:did_md_headings_ftplugin = 1

import autoload 'mdheadings.vim'

# <ScriptCmd> runs the {rhs} in the context of the script the mapping was
# defined in, which is what makes the autoloaded import above reachable from
# the mapping - and keeps mdheadings.vim unsourced until the mapping is
# actually used.  See |<ScriptCmd>|.
nnoremap <buffer> <Plug>(md-headings-loclist) <ScriptCmd>mdheadings.Loclist()<CR>

# No default key is mapped: choosing one is the user's job, see the docs.

# The same feature as a command, buffer-local for the same reason the mapping
# is.  No <ScriptCmd> equivalent is needed here: a user command defined in a
# Vim9 script remembers the script it came from, so the autoloaded import above
# resolves when the command runs.  '-bar' lets another command follow it.
command! -buffer -bar MdHeadings mdheadings.Loclist()

# The bar is kept outside the :execute argument because :unmap would otherwise
# swallow it - and the trailing white space with it.  See |:bar|.
var undo = "sil! exe 'nunmap <buffer> <Plug>(md-headings-loclist)'"
    .. ' | sil! delcommand -buffer MdHeadings'
    .. ' | unlet! b:did_md_headings_ftplugin'

if exists('b:undo_ftplugin')
    b:undo_ftplugin ..= ' | ' .. undo
else
    b:undo_ftplugin = undo
endif

# vim: et sts=4 sw=4 ts=4 fen fdm=marker fdl=0
