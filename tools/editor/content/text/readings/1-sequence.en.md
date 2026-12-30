# A file is a sequence
summary: Bytes, characters and lines; how UTF-8 stores an accent; the final newline; what JavaScript calls a character; and the one rule every buffer keeps.

## Bytes first

A text file is a sequence of bytes and nothing else. There is no line in it, no cursor and no page: a file with two lines of text is the bytes of the first line, the byte 10, the bytes of the second line, and usually the byte 10 again.

```figure bytes
The bytes of `um↵ação↵`, which is *one* and *action* in Portuguese. Click one: `ç` and `ã` take two each.
```

The bottom row shows each byte in hexadecimal, two digits from `0` to `f`, the first worth 16 times more: `0a` is 10, the newline, and `75` is 7 × 16 + 5 = 117, the code of `u`.

An editor that saves a file it did not change must write back the same bytes, so the first piece of this course is the round trip from file to text and back. The sample texts of the course are in Portuguese, in both languages. The ones you will see most are `um`, `dois` and `tres`: one, two and three.

## From bytes to characters

A byte goes from 0 to 255, and there are far more characters than that. Unicode gives each one a number, its **code point**, written in hexadecimal after `U+`: `u` is U+0075, `ç` is U+00E7, and the last number possible is above 1 million. The **encoding** is the rule that turns those numbers into bytes, and almost every file you edit today uses the same one, UTF-8.

UTF-8 cuts the number into bits and spreads them over 1 to 4 bytes. The start of the first byte says how many: `0` is a single byte, `110` is two, `1110` is three and `11110` is four. Every byte after it starts with `10`, and what is left of each one carries the number. `ç` is 231, which in 11 bits is `00011 100111`: the first five go behind `110`, the last six behind `10`, and out come `11000011` and `10100111`, or `c3 a7`.

```figure utf8-bits
The character's number cut into bits, and the bits placed into bytes. The first prefix says how many bytes there are.
```

Two properties of this are worth a lot to an editor. The first: a byte that continues a character never looks like one that starts it. From any point in the file, walking back 3 bytes at most is enough to find a start. The second: every byte of a long character is 128 or more, so looking for the byte 10 finds only real newlines. A file can be cut into lines without decoding anything.

Not every file is UTF-8. In Latin-1, an older encoding, `ação` is 4 bytes, `61 e7 e3 6f`, and an `e7` followed by an `e3` breaks the rule of the prefixes. A program that reads this as UTF-8 puts the character `�` in place of each bad byte. That character takes 3 bytes, so on saving it writes 8: `61 ef bf bd ef bf bd 6f`. The file was damaged without anyone typing a thing. That is why the Pocket Editor refuses a file that is not UTF-8, instead of opening it that way.

## Lines are a convention

A line is what sits between two newlines. The editor draws lines, the cursor moves by lines, and `dd` deletes a line, but in the file a line is only a run of bytes that happens to end in a 10.

That convention has two edge cases that every editor must decide. An empty file has one empty line: Vim shows it, and the cursor sits on it. And a file whose last byte is a newline does not have an empty line after it. POSIX, the standard for Unix systems, defines a line as characters followed by a newline, so the newline at the end belongs to the last line, and Vim hides it: its option `endofline` keeps whether the file had one, and it never shows a line for it.

When it is missing, POSIX calls what is left an **incomplete line**, and other tools trip over it. `wc -l` counts newlines, so it answers 1 for `um↵dois`. `cat` glues one file to the next: if the first ends in `um` with no newline and the second starts with `dois`, out comes `umdois`. That is why Vim warns with `[noeol]` when it opens a file like that.

This course keeps the same flag. `openText` takes the final newline off and remembers it, and the text the buffer keeps is what sits between the newlines:

```figure open-text
What `openText` does with three files: the last newline leaves the text and turns into a flag.
```

On saving, the two differ. This course writes back what it read, so the middle file stays without its newline. Vim, with its option `fixendofline` on by default, adds the missing one.

Windows adds one more twist: a line there ends in two bytes, `0d 0a`. If the editor cut only at the 10, every line would keep an invisible character at its end, and `$` would land on it. Vim notices this on opening, keeps in its option `fileformat` that the file was of the `dos` kind, and saves it the same way. The Pocket Editor is simpler: it works on a copy of the file, and turns `0d 0a` into `0a` there before handing the text to `openText`.

## What JavaScript calls a character

A JavaScript string is not a sequence of bytes, and not quite a sequence of characters either: it is a sequence of 16-bit units, **UTF-16**. The choice dates from the early 1990s, when 65,536 numbers were thought to be enough for every script. They were not, and the code points above U+FFFF came to take two units, a **surrogate pair**.

The arithmetic for `😀`, which is U+1F600: taking away 10000, in hexadecimal too, leaves F600, which is written in 20 bits. The top 10 added to D800 give `d83d`, and the bottom 10 added to DC00 give `de00`. That is why `'😀'.length` is 2, and `'ç'.length` is 1.

There is a third measure, the reader's. A **grapheme** is what a person calls one character, and it can be made of several code points: a `c` followed by a combining cedilla, a thumb followed by a skin tone, a family of three people glued together by invisible characters.

```figure one-character-counts
The same character counted four ways. The course counts UTF-16 units.
```

The course takes the simple road: one character is one unit of the string. The accents of Portuguese typed on a Brazilian keyboard come as one unit each, so `ação` works. In `a😀b`, though, `l` stops on columns 0, 1, 2 and 3, and an `x` on column 1 deletes half of the pair and leaves text that is no longer valid Unicode. The last chapter says what a real editor does about that.

## One contract for every buffer

The three structures of this part look nothing alike inside, but they answer the same questions, and the editor only asks those:

```figure buffer-contract
The whole contract, asked of the text `um dois` (one two). The `e` that goes in is *and*.
```

The contract is the smallest one that will do: with reading a stretch, inserting, deleting and knowing the length, everything that comes later can be built. Positions count the text the way `slice` counts a string, with each newline as one character, and not as line and column. That way none of the three structures has to know what a line is, and the conversion lives in one place, the line index of the fourth piece.

This has a price, and it falls on the first of the three. Whoever keeps the text in an array of lines gets a position like 48,213 and has to find out which line it is on, walking from the first one. The next chapter counts that cost.

That is why the Pocket Editor can switch the structure in the middle of an edit, and why the tests of each piece can run the whole editor on your structure and compare it with Vim.

## Try it

Open the Pocket Editor, switch the buffer to Lines, press `i` and type a few words. The panel on the right counts the strings in the array. Press `<Esc>`, then `o` to open a line, then `<Esc>` and `u`: the line goes away, and the array is back to what it was.
