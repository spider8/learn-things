## A sheet written for tomorrow's browser

A style sheet is a list of **rules**. Each rule has a **selector**, which says which elements it styles, and a block of **declarations**, each with the name of a property, a `:` and a value. Reading the sheet takes two passes: the first cuts the text into tokens, and the second groups the tokens into rules.

What decides the shape of this parser is time. A sheet published today is opened by browsers from five years ago and by those of five years from now. If the parser stopped at the first word it did not know, nobody could use a new property until every reader had changed browsers. CSS1, in 1996, already had the rule that avoids this: what is not understood is thrown away, and the rest stands.

## Tokens that are not HTML's

CSS has no tags. Its tokens look like those of a programming language: names, numbers, quoted text and punctuation. Some of them join what looks like two things, and where one ends matters:

| Text | Tokens |
|---|---|
| `12px` | one: the dimension 12, with the unit `px` |
| `50%` | one: the percentage 50 |
| `-3px` | one: the dimension −3, because a sign right next to it is part of the number |
| `- x` | three: a lone `-`, a space and a name |
| `#main` | a hash that is an id |
| `#1a` | a hash that is not an id, because a name does not start with a digit |
| `rgb(` | one: the name of a function with its parenthesis |

The `-3px` explains a classic mistake. In `calc(10px -3px)` there is no subtraction at all: there are two lengths side by side, and the browser refuses the declaration. With a space on both sides of the sign, `calc(10px - 3px)` gives 7px.

Whitespace is a token too, which is rare in a language. Here it means something: `div p` and `divp` are different selectors, and in `div p` it is the space that joins the two names.

## A mistake takes down only its own piece

Throwing away what you do not understand works only with an exact answer to "where does it end?". The specification chose boundaries that depend on the punctuation alone, not on knowing the property:

| What is not understood | What is dropped |
|---|---|
| a declaration with no `:` or no value | that declaration, up to the `;` or the `}` |
| a value the property does not take | the declaration |
| a selector | the whole rule, block included |
| an unknown at-rule | up to its `;`, or to the end of its block |
| a block that never closes | nothing: the end of the sheet closes it |

The sheet below has a mistake of almost every kind:

```figure css-recovery
A mistake takes down only the piece it is in. Click a semicolon, a brace or the end of the comment to delete it, and see how far the damage spreads.
```

Notice who throws away what. The parser does not know which properties exist. To it, `colr: red` is a name, a colon and a value, a perfect declaration. The one that refuses it is the cascade, which knows the properties and what each one takes. `color navy`, on the other hand, has no `:`, and the parser drops it without knowing what `color` means.

How far the damage goes depends on the sign that is missing. Without a `;`, two declarations become one, and both are lost. Without the `}` on line 7, the rules below become part of the last declaration of the block, and go down with it. Without the end of the comment, the rest of the sheet is a comment.

People who write CSS use this rule on purpose:

```css
p { color: teal; color: oklch(60% 0.12 200) }
```

An old browser does not know `oklch`, drops the second declaration and keeps the first. A new one accepts both, and the later one counts. Neither had to know about the other.

## A selector is read backwards

With the rule read, what is left is to find out whom it applies to. The natural question would be "which elements does this selector pick?". The browser asks the opposite one. It has an element in hand, one that has just entered the tree, and asks of each rule: "does this element match?".

A selector is a chain of **compounds**, and each compound describes a single element: `p`, `.note`, `div.a`. Between two compounds there is a **combinator**. A space asks for an ancestor, at any height; `>` asks for the parent. The compound at the right end speaks of the element itself, and the others speak of what is around it. That is why the reading starts from the right:

```figure selector-match
The browser reads the selector backwards and climbs the tree. The nearest `.b` has no `.a` for a parent, so it goes back and tries the next one.
```

The right end almost always answers no, and that no is cheap: only the element is looked at. The search climbs only when the element fits.

The first example shows why the search has to know how to back up. In `.a > .b .c`, the `span` fits `.c`, and the nearest `.b` is right above it. The `>` asks for the parent of that `.b` to be the `.a`, and it is not. Giving up there would give the wrong answer, because there is another `.b` higher up, and its parent is the `.a`. When what is on the left fails, the space tries the next ancestor. The `>` has nothing else to try, because there is only one parent.

## The sum, and the shortcut that shrinks it

The home page of the pocket site has 44 elements, and its sheets, counting the browser's, have 56 selectors. Asking everyone everything makes 44 × 56 = 2,464 questions, on a small page. On a site with 2,000 elements and 5,000 selectors it would be ten million, every time the whole style was worked out.

The shortcut is not to ask what is already known. If the last compound of a rule is `.note`, only an element with the class `note` can match. WebKit files each rule under the id, the class or the tag of its last compound, and an element looks only at those filed under its own id, classes and tag. On the site's home page 110 questions are left, and 102 of them get a yes.

The course's engine asks all 2,464. Its pages are small, and the piece is left with the part that matters: answering one question correctly.

## What the course does not read, and what that costs

The course treats everything it does not read as invalid, and that sets it apart from a browser in three places:

- **Valid selectors that were left out.** In `p, p:hover { color: red }`, a browser knows `:hover`, and the paragraph turns red. The course does not read it, and the whole list is dropped. In a browser, only a list with a truly invalid selector goes, like `h1::nothing`.
- **Nested rules.** Since 2023 browsers read a rule inside another. In `p { color: red; h1 { color: blue } color: green }`, the paragraph is green. The course joins `h1 { … }` with what comes up to the next `;`, drops it all, and the paragraph is red.
- **At-rules.** The course skips an `@media` with its whole block, even when its condition would be true.

Once the sheet is read, each element is left with the declarations of every rule that matches it, and often two of them say different things about the same property. Choosing one is the subject of the next chapter.
