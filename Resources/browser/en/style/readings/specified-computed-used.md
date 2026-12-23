## Four names for one value

Ask what the width of a paragraph is and CSS has four answers, each one a step further from the sheet and closer to the screen. CSS 2.1 names them:

- The **specified value** is what the cascade picked, or what inheritance or the initial value gave when nothing was picked. For `width: 50%` it is `50%`.
- The **computed value** is as far as the value can be resolved without laying anything out. `2em` becomes pixels, because the font size is known; `50%` of a width stays `50%`, because the width of the parent is not known yet.
- The **used value** is the one layout ends up with: `50%` of a 784px parent is `392px`.
- The **actual value** is what the screen can do with it, after rounding to whole device pixels.

Your `cascade` returns only what the sheets picked, as tokens; newer specifications have a name for that too, the **cascaded value**. Your `computeStyle` fills in inheritance and the initial values, which gives the specified values, and returns the computed ones. Layout, in the next part, turns them into used values.

```figure value-stages
One paragraph's `width`, `margin-left` and `font-size` at each stage, lit where the value changes: `font-size` is filled by inheritance in the specified value, `2em` becomes `32px` in the computed one, and `50%` becomes `392px` only in the used one.
```

The distinction matters most for inheritance, because **a child inherits the computed value**, not the specified one. That one rule explains most of the surprises below.

## em and percentages

`em` is the element's own font size. On `font-size` itself that would be circular, so there `em` is the parent's font size, and so is `%`. That is why `font-size` has to be computed before anything else:

```css
div { font-size: 20px }
p   { font-size: 1.5em; margin-left: 1em }
```

The paragraph's font size is 1.5 × 20 = 30px, and its margin is 1 × 30 = 30px, not 20. Its children inherit `font-size: 30px`, a number of pixels: a `1.5em` inside it does not multiply again unless it is declared again.

`line-height` is where the rule about inheriting computed values shows best. These two look alike:

```css
div { font-size: 10px; line-height: 150% }
div { font-size: 10px; line-height: 1.5 }
```

With `150%`, the computed value is 15px, and every descendant inherits 15px, even a heading with 32px text, whose lines then overlap. With the plain number `1.5`, the computed value is the number itself, and each descendant multiplies it by its own font size. That is why a `line-height` without a unit is the safer one to write.

```figure inherited-line-height
A 32px heading inside a `div` with 10px text. With `150%` its lines are 15px tall and overlap; with `1.5` they are 48px tall and fit.
```

## Colors

A color computes to four numbers, red, green, blue and alpha. The course reads the forms that cover most pages: names, from the kernel's `NAMED_COLORS` (a few dozen of the nearly 150 that CSS defines), plus `transparent`, which is black with alpha 0; `#rrggbb`; and `#rgb`, where each digit is doubled, so `#36c` is `#3366cc`. CSS also has `rgb()` and hashes of 4 or 8 digits, with the alpha at the end, and the course does not read them. A hash of 5 digits is a color in no browser, so `color: #12345` is skipped and the value before it stands.

`currentcolor` is the element's own `color`. It is the initial value of the border colors, which is why a border with no color takes the color of the text, and why you rarely see `border-color` in a sheet.

## The 1/64 pixel

WebKit keeps positions and sizes in a type called `LayoutUnit`, a whole number of 1/64 of a pixel. Its code writes the 64 as `1 << 6`, a 1 pushed six binary places to the left, the same as multiplying it by 2 six times. Layout adds widths and heights all the time, and whole numbers add up exactly, in any order. Floating-point numbers do not: add 0.1 ten times in JavaScript and you get 0.9999999999999999.

Every length your `computeStyle` produces goes through `layoutUnit`, which cuts it down to the 1/64 below. `0.3em` of a 9.75px font is 2.925px, and `layoutUnit` makes it 187/64, 2.921875px. The difference is invisible on screen, but it decides whether a word fits at the end of a line, and the next part of the course depends on getting it the same as WebKit.

Font sizes and `line-height` are the exceptions: WebKit keeps them as 32-bit floats, numbers with a fraction and about 7 digits of precision. In the course, the computed `font-size` keeps the exact result of the multiplication, and the rounding only happens when the font is measured. A `line-height` in pixels goes through the course's `f32`, which rounds to the same float.

## What getComputedStyle really returns

The judge of this part is `getComputedStyle`, and its name is not quite right. For most properties it returns the computed value, but for a few, `width` and `height` among them, it returns the used value in pixels when the element is on screen. The CSS Object Model calls this the **resolved value**, and that is why the course compares your widths in the next part, against the boxes WebKit laid out, and not here.
