## Measuring a word

Before a browser can break a paragraph into lines, it has to know how wide each piece of text is, and that is a question for the font. A font gives every character an **advance**, how far the pen moves after drawing it, in units of the font's em square. Some pairs move closer together or further apart: in many fonts `AV` is narrower than `A` plus `V`, and that adjustment is called **kerning**. Some pairs are drawn as one shape, a **ligature**, like `fi`. The width of a word in pixels is the sum of its advances and kernings, scaled to the font size.

The course carries the measurements of its five fonts in `fonts.ts`, taken from the fonts on the Mac, and `measureText` adds them up the way WebKit does. Getting this right to the last fraction of a pixel matters, because a line break depends on it.

There is one detail the course found by comparing with WebKit: a word is measured **together with the space that follows it**. The kerning between the last letter and the space is part of the word's width, and the kerning between the space and the next word is not. Measuring words alone and adding the width of a space gives a slightly different sum, and now and then a different break.

## Breaking greedily

Where may a line break? Unicode has a long answer, the line breaking algorithm of UAX #14, with rules for every script and punctuation mark. The course keeps two of its opportunities: after a space, and after a hyphen when a letter or another hyphen comes next, as in `well-known`. WebKit knows more of them, such as after the hyphen before a digit in `2026-12-20`, and the tests stay away from those. A word made of several elements, like `un<b>break</b>able`, is still one word: elements do not create break opportunities.

Browsers break lines **greedily**: take the next word; if it fits on the current line, add it; if not, start a new line with it. A word wider than the line goes on a line of its own and overflows; normal text is never cut in the middle of a word. Greedy breaking is fast and predictable, and it never looks back.

TeX, Donald Knuth's typesetting system, does something better. Its algorithm, written with Michael Plass in 1981, looks at the whole paragraph and picks the breaks that make all the lines most even together. That is more work per paragraph than the greedy way, and a browser lays a paragraph out again every time the window changes size. CSS now has `text-wrap: balance` and `text-wrap: pretty`, which let a browser look further ahead.

## Does it fit?

The question "does the next word fit" has two details that decide breaks in practice.

The space at the end of a line **hangs**: it does not count toward the width, and it is not drawn. So `aaa bbb ` fits in exactly the width of `aaa bbb`. The space is still part of the word, and if the line goes on, it pushes the next word along.

What hangs is the width of the space alone. The kerning between the last letter and the space, when the font has one, stays on the line. In 16px Times, `TA` alone is 20.05 pixels wide, but at the end of a line, with its space hanging, WebKit counts 19.18: the `A` and the space come closer by 0.87, and that stays.

The width of the line so far is cut to a multiple of 1/64 of a pixel before it is compared with the room there is, as every length in layout is. A line that would be 120.01 pixels wide fits in 120 pixels, because it is measured as 120.

A `<br>` forces a break whatever fits, and two of them in a row make an empty line.

## How tall is a line

Once the words are on lines, each line needs a height and a **baseline**, the invisible line the letters sit on. Every font has an **ascent**, how far it reaches above the baseline, and a **descent**, how far below. `line-height` is the height the CSS asks for, and the difference between it and the font's ascent plus descent is the **leading**, split in half above and half below. A line is as tall as it must be to hold, on the same baseline, the block's own font (the **strut**) and every piece of text on it: a large word in the middle of a line makes the whole line taller.

`line-height: normal` asks the font. WebKit takes the font's ascent, descent and line gap, each rounded to whole pixels. For Times and Helvetica it first adds 15% of their height to the ascent, a rule its source explains as matching the vertical metrics of their Microsoft counterparts. That is why the same `normal` gives different heights in different fonts.

`text-align` comes last: the room left on a line goes to the right of the text, to the left, or half to each side.

## What the course leaves out

Bidirectional text, where Arabic or Hebrew runs right to left inside a left-to-right line. Scripts with no spaces between words: Thai, where finding a break needs a dictionary, and Japanese, where a line can break between almost any two characters. Soft hyphens, automatic hyphenation, `white-space: pre`, `vertical-align`, letter and word spacing, and justification. Each one adds rules, but the loop stays the one you will write: measure, try, break.
