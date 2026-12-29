## Measuring a word

Before a browser can break a paragraph into lines, it has to know how wide each piece of text is, and that is a question for the font. A font is drawn on a square divided into units, 2048 on a side in Times, and gives every character an **advance**: how many units the pen moves after drawing it. `font-size` says how many pixels the square takes, so pixels = units × size ÷ 2048.

Adding up the advances is not enough. Some pairs move closer together or further apart, and that adjustment is called **kerning**. In Times, `A` and `V` advance 1479 units each, and the pair `AV` steps back 264. At 16 pixels, (1479 + 1479 − 264) × 16 ÷ 2048 is 21.05 pixels, against 23.11 without the kerning. Other pairs are drawn as one shape, a **ligature**: `fi` is 1139 units wide, against 682 + 569 for the two letters side by side.

```figure advances-and-kerning
The pen moves by each letter's advance and steps back by the pair's kerning. `AV` at 16 pixels measures 21.05; without kerning, 23.11.
```

The course carries the measurements of its five fonts in `fonts.ts`, taken from the fonts on the Mac, and `measureText` adds them up the way WebKit does. Getting this right to the last fraction of a pixel matters, because a line break depends on it.

There is one detail the course found by comparing with WebKit: a word is measured **together with the space that follows it**. The kerning between the last letter and the space is part of the word's width, and the kerning between the space and the next word is not. Measuring words alone and adding the width of a space gives a slightly different sum, and now and then a different break.

## Where a line may break

Unicode answers with the algorithm of UAX #14. It gives every character a **class**, like space, hyphen, opening parenthesis or ideograph, and has rules for which classes a line may break between. That is why a `(` is never left alone at the end of a line, and why Japanese breaks between almost any two characters.

The course keeps two of those opportunities: after a space, and after a hyphen when a letter or another hyphen comes next, as in `well-known`. WebKit knows more of them, such as after the hyphen before a digit in `2026-12-20`, and the tests stay away from those. A word made of several elements, like `un<b>break</b>able`, is still one word: elements do not create break opportunities.

## Breaking greedily

Browsers break lines **greedily**: take the next word; if it fits on the current line, add it; if not, start a new line with it. A word wider than the line goes on a line of its own and overflows; normal text is never cut in the middle of a word. Greedy breaking looks at each word once and never goes back.

The question "does the next word fit" has two details that decide breaks in practice. The first is that the space at the end of a line **hangs**: it does not count toward the width, and it is not drawn. What comes off is the width of the space alone, and the kerning between it and the last letter stays on the line. In 16 pixel Times, `TA` alone measures 20.05, and at the end of a line WebKit counts 19.18, because the `A` and the space come closer by 0.87. That is how two `TA` fit in a column of 43 pixels: 23.18 + 23.18 − 4 = 42.36.

The second is the cut. The width of the line so far is cut to a multiple of 1/64 of a pixel before it is compared with the room there is, as every length in layout is. A line that would be 120.01 pixels wide fits in 120 pixels, because it is measured as 120.

```figure greedy-lines
Drag the edge of the column. Each word joins the line if it fits and drops if it does not, never looking back; the space at the end hangs outside and does not count.
```

A `<br>` forces a break whatever fits, and two of them in a row make an empty line.

## The best set of lines

Greed settles the current line and leaves the problem to the next one. In the text of the figure, in a column of 223 pixels, the first two lines end 0.4 and 0.8 pixels from the edge, and the third is stuck with `below it, leaving a hole that` and a hole of 45.3. If the first line let go of its last `the`, the three leftovers would be 23.9, 5.3 and 17.3, and none of them would catch the eye.

To say that the second division is better, you need a price. Donald Knuth and Michael Plass, in the algorithm they wrote for TeX and published in 1981, charge each line an amount that grows much faster than its leftover, and look for the cheapest set of lines for the whole paragraph. With the square of the leftover as the price, and the last line free, the greedy division costs 2050 and the best one, 898.

Trying every division is out of the question, because each break opportunity doubles the number of them. The way out is **dynamic programming**, which rests on one fact: the best way to break the text from a given word onward does not depend on how you got to that word. That best way is worked out from the end backwards, once per word, trying only the line ends that fit in the column. The cost is the number of words times the number of words per line.

```figure greedy-vs-optimal
The same paragraph broken greedily and as the best whole. A line costs the square of its leftover: one big hole costs more than two small ones.
```

A browser lays out every paragraph again when the window changes width, and greed is still the default. CSS lets you ask for more. `text-wrap: balance` evens out the length of the lines and is meant for headings: Chrome applies it only up to six lines, and Firefox up to ten. `text-wrap: pretty` looks for better breaks in running text: Safari evaluates the whole paragraph, and Chrome the last four lines.

## How tall is a line

The words of each line sit in a **line box**, and the stack of those boxes gives the block its height. Inside it, all text rests on the **baseline**, the invisible line under the letters. Every font has an **ascent**, how far it reaches above the baseline, and a **descent**, how far below: 16 pixel Times goes up 14 and down 4.

`line-height` is the height the CSS asks for, and the difference between it and the ascent plus the descent is the **leading**, split in half above and half below. With `line-height: 24px` there are 6 pixels left over, and 16 pixel Times now takes 17 above and 7 below. The leading can also be negative: with `line-height: 10px` it is −8, the text takes 10 above and nothing below, and the letters of one line run into the next.

The line box goes from the highest point to the lowest of everything on it. The sum starts with the **strut**, the block's own font and `line-height`, which count even if no text uses them, and goes on through every piece of text. A 32 pixel word in the middle of 16 pixel text makes the line 37 pixels tall, 29 above and 8 below. With `line-height: 20px` for all of them you would expect a line of 20, and it is 26.75: each piece takes 20, but at a different height relative to the baseline.

```figure line-anatomy
Every piece sits on the same baseline, and the line runs from the highest point above it to the lowest below. Each one's `line-height` grows or shrinks by half on each side.
```

In a browser more things take part. CSS 2.1 (§10.8.1) includes every inline element that runs through the line, even one with no text directly in it. In `<p><span style="font-size: 40px"><b style="font-size: 10px">x</b></span> y</p>` there are only letters of 10 and 16 pixels, but the `span` brings its 40 to the sum, and in WebKit the line is 46 pixels tall. The course looks only at the strut and the pieces of text, and gets 18.

`line-height: normal` asks the font. WebKit takes the font's ascent, descent and line gap, each rounded to whole pixels. For Times and Helvetica it first adds 15% of their height to the ascent, a rule its source explains as matching the vertical metrics of their Microsoft counterparts. That is why the same `normal` gives different heights in different fonts.

`text-align` comes last: the room left on a line goes to the right of the text, to the left, or half to each side.

## What the course leaves out

Bidirectional text, where Arabic or Hebrew runs right to left inside a left-to-right line. Scripts with no spaces between words, like Thai, where finding a break needs a dictionary. Soft hyphens, automatic hyphenation, `white-space: pre`, `vertical-align`, letter and word spacing, justification, and the height of inline elements with no text of their own. Each one adds rules, but the loop stays the one you will write: measure, try, break.
