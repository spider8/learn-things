# A file is a sequence
summary: Bytes, characters and lines; the final newline; what JavaScript calls a character; and the one rule every buffer keeps.

## Bytes first

A text file is a sequence of bytes and nothing else. There is no line in it, no cursor and no page: a file with two lines of text is the bytes of the first line, the byte 10, the bytes of the second line, and usually the byte 10 again.

```
u  m  \n d  o  i  s  \n
75 6d 0a 64 6f 69 73 0a
```

The bottom row shows each byte in hexadecimal, two digits from `0` to `f`, the first worth 16 times more: `0a` is 10, the newline, and `75` is 7 × 16 + 5 = 117, the code of `u`.

Which bytes make which characters is the encoding's business. Almost every file you edit today is UTF-8: the letters of English take one byte each, and a letter like `ç` takes two (`c3 a7`). An editor that saves a file it did not change must write back the same bytes, so the first piece of this course is the round trip from file to text and back.

## Lines are a convention

A line is what sits between two newlines. The editor draws lines, the cursor moves by lines, and `dd` deletes a line, but in the file a line is only a run of bytes that happens to end in a 10.

That convention has two edge cases that every editor must decide. An empty file has one empty line: Vim shows it, and the cursor sits on it. And a file whose last byte is a newline does not have an empty line after it. POSIX defines a line as characters followed by a newline, so the newline at the end belongs to the last line, and Vim hides it: it keeps a flag saying whether the file had one, and never shows a line for it.

This course keeps the same flag. `openText` takes the final newline off and remembers it, and the text the buffer keeps is what sits between the newlines:

```
file      'um\ndois\n'     text 'um\ndois'   finalNewline true
file      'um\ndois'       text 'um\ndois'   finalNewline false
file      ''               text ''           finalNewline false
```

On saving, the two differ. This course writes back what it read, so the middle file stays without its newline. Vim, with its option `fixendofline` on by default, adds the missing one.

## What JavaScript calls a character

A JavaScript string is not a sequence of bytes, and not quite a sequence of characters either: it is a sequence of 16-bit units, UTF-16. `'ç'.length` is 1, but `'😀'.length` is 2 (some emoji are longer still), and an `e` followed by a combining accent is also 2, even though the screen shows one character.

The course takes the simple road and says so: one character is one unit of the string. The accents of Portuguese typed on a Brazilian keyboard come as one unit each, so `ação` works. An emoji would make the cursor stop in the middle of it, and the last chapter says what a real editor does about that.

## One contract for every buffer

The three structures of this part look nothing alike inside, but they answer the same questions, and the editor only asks those:

```
length              how many characters the text has
slice(from, to)     the text between two positions
insert(at, text)    put text at a position
delete(from, to)    remove the text between two positions
```

Positions count the text the way `slice` counts a string, with each newline as one character. Lines are not part of the contract: they come from the line index of the fourth piece, which works the same over any of the three.

That is why the Pocket Editor can switch the structure in the middle of an edit, and why the tests of each piece can run the whole editor on your structure and compare it with Vim.

## Try it

Open the Pocket Editor, switch the buffer to Lines, press `i` and type a few words. The panel on the right counts the strings in the array. Press `<Esc>`, then `o` to open a line, then `<Esc>` and `u`: the line goes away, and the array is back to what it was.
