# The editor loop
summary: Key, state, screen: the loop every editor runs, how Kilo does it in a terminal, and how this course does it on a page.

## Three steps, forever

Strip any editor down and the same loop is left:

```figure editor-loop
The loop, one step at a time. The keys are `l`, which moves the cursor, and `x`, which deletes a character.
```

Kilo, the editor in about a thousand lines of C that inspired this course, has exactly this as its `main`: a `while (1)` that calls `editorRefreshScreen()` and then `editorProcessKeypress()`. Vim's main loop is much longer, but it does the same thing in the same order.

The loop puts everything that matters in one place: the **state**. Once the state is right, painting is a pure function of it, and a key is a function from one state to the next. That split is what lets this course test an editor without a screen.

## What the state holds

For the editor you are building, the state is:

```figure editor-state
The nine things the editor remembers between two keys, with an example of each.
```

Every piece of this course reads some of it and changes some of it. `cursorMotion` reads the text and the cursor and returns a new cursor. `insertKey` changes the text. Part 3 adds the pending keys, the last search and the register, and part 4 the history and the last change.

## In a terminal

A terminal normally hands a program whole lines: you type, you press Return, and the program reads the line. An editor needs every key the moment it is pressed, so Kilo starts by putting the terminal in **raw mode**, turning off the line buffering and the echo with `tcsetattr`. Then each `read()` returns one byte. The arrow keys arrive as several bytes, `\x1b[A` for up, which Kilo has to put back together.

To paint, Kilo writes escape sequences to the terminal: `\x1b[H` moves the cursor to the top left, then comes each row of text followed by `\x1b[0K`, which erases the rest of the old row, and last a sequence that puts the terminal's cursor where the editor's cursor is. It does not clear the whole screen first, because that would make it flicker on every key.

## On a page

This app is a Mac program, but the Pocket Editor inside it is a web page, shown by WebKit, the engine of Safari. So what follows holds for it and for an editor open in a browser.

The browser has already done the work raw mode does. A `keydown` event arrives for every key, with its name in `event.key`, and the arrows are named `ArrowUp` and not a sequence of bytes. The page calls `preventDefault()` so the browser does not scroll or go back, and hands the key to the editor.

Painting is replacing the text of a `<pre>` with the rows the screen piece computed, and moving a block over the cursor's column. The page does nothing else: no measuring, no scrolling of its own.

The two loops side by side:

```figure kilo-loop
The same four steps, in C and in the page.
```

## Why the page cannot be a textarea

A `<textarea>` or an element with `contenteditable` already edits text by itself: it inserts, deletes, moves a caret and handles undo. Using one would hide exactly the parts of the editor this course asks you to write, and it would fight Normal mode, where `x` must not type an x. Editors that run in the browser, like CodeMirror and Monaco, do not hand editing over to the browser either: they keep the text in a model of their own, decide what each key does and draw from the model, using a hidden or editable field only to receive the typing. The Pocket Editor does the same, on a smaller scale, and takes its keys straight from `keydown`. Its hidden field is read-only: it holds a copy of the text and of the cursor, which is what VoiceOver reads.

## Try it

In the Pocket Editor, the panel on the right shows the state after each key. Type `d` and watch the pending keys; type `2` and then `w`, and watch them clear as the command runs. The last keys are listed at the bottom, newest first.
