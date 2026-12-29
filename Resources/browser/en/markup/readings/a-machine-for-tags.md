## Splitting at `<` and `>` is not enough

The tokenizer takes the characters of a page and gives back a list of **tokens**, the chunks that mean something: a start tag with its attributes, an end tag, a stretch of text, a comment or the doctype. Almost everyone's first idea is a regular expression. A tag would be a `<`, anything that is not a `>`, and a `>`:

```ts
const tag = /<[^>]+>/g;
```

It goes wrong on ordinary pages. In `<a title="a > b">` it stops at the `>` inside the quotes and returns `<a title="a >`. In `<script>if (a<b) f()</script>` it finds a tag nobody wrote, `<b) f()</script>`, and swallows the end of the script. You can patch the expression for quotes, then for comments, then for scripts, and every patch is one more way of remembering the same thing: **where you are**. The character `>` has no single meaning. It closes a tag or belongs to a value, depending on what came before it.

## A state, a character, the next state

The HTML specification keeps that memory in the open. It describes the tokenizer as a **state machine**: a set of possible situations, the **states**, and one rule for each pair of state and character. The machine is always in exactly one state. It reads a character, the rule for that pair says what to do with it and which state comes next, and this repeats until the page is over.

The specification has 84 states. The figure merges the ones that do similar work, and twelve are enough to read any page in this course. The first example has an attribute with no quotes and a `<` that opens nothing:

```figure tokenizer-states
The machine reads a character, looks at the state it is in and decides: keep it, let a token out or change state. At the `<3` of the first example it changes its mind without the reading going back.
```

Three moments of that example hold for all the others.

**Nothing is decided early.** After the first `<`, the machine still does not know whether this is a tag. All it does is change state, and the next character answers: a `p` says yes, and opens a name.

**A token comes out whole.** The value `big` has no quotes, so it ends at a space or at a `>`. That `>` is where `<p class="big">` goes out, with the name and the attribute that were being built. Until then, the tree builder has seen nothing.

**The same character can be read twice.** A tag starts only with a letter, and `<3` has a digit. The specification names the mistake, `invalid-first-character-of-tag-name`, and says what to do: the `<` was text, and the `3` has to be read again, now in the "data" state. This is called **reconsuming** the character. The position in the page stays put, only the state changes, and the page ends up as two tokens, `<p class="big">` and `"a<3"`. This is why `1 < 2` looks right on a page that forgot the `&lt;`.

## Inside a `style`, nothing is a tag

CSS and JavaScript use `<`, `>` and `&` for purposes of their own. So the start tag of a `style` or a `script` takes the machine to a state apart, **raw text**, where only one sequence ends the text: `</`, the name of the same element in upper or lower case, and a space, a `/` or a `>`. In `<style>p{}</b></style>`, the `</b>` is text and `</style>` is the end tag. A `</stylex>` would be text too.

People who write for the web run into this rule from the other side. A script cannot contain `</script>`, not even in a string, because the tokenizer reads the page before there is any JavaScript and ends the script right there. The usual fix is to write `<\/script>`, which is the same string to JavaScript and no end tag to HTML.

`title` and `textarea` work the same way, with one difference: character references count inside them. A title can show `<b>` as written and still use `&amp;` to get an `&`.

## An `&` that is sometimes just an `&`

If `<p>` opens a paragraph, how do you show those three characters in a text? With a **character reference**: an `&`, a name or a number, and a `;`. `&lt;` stands for `<`, and `&amp;` for the `&` itself. The number is the **code point**, the position Unicode gives to each character. The one of `A` is 65, so `&#65;` is an `A`. With an `x`, the number is in **hexadecimal**, base 16, whose digits run from `0` to `9` and from `a` to `f`: `&#x41;` is 4 × 16 + 1 = 65, the same `A`.

Not every number is a character. The largest code point is `0x10FFFF`, and the range `0xD800` to `0xDFFF` belongs to the **surrogates**, the two halves a JavaScript string uses to store a character above `0xFFFF`. A 0, a number that is too large or a surrogate becomes the replacement character, `0xFFFD`, the diamond with a question mark in it. The range from `0x80` to `0x9F` is a case of its own: old pages used those numbers with the meaning they had on Windows, and a browser reads `&#x80;` as `€`. The course leaves that table out: in the figure and in the piece, the number stands for the control character Unicode has there.

Old pages forgot the `;`, and browsers let them. The specification kept the habit for 106 names, the **legacy** ones, and always picks the longest that fits: `&copyx` is `©x`. The full list has more than 2,000 names, and the figure and the piece know ten of them; a name outside those, like `&eacute;`, stays as text. But `&copy=` also shows up in addresses. In `<a href="?a=1&copy=2">`, turning `&copy` into `©` would break the link. Here the rule looks at the state: in an attribute value, a legacy name without its `;`, followed by a letter, a digit or `=`, is left alone. In text, the same characters `?a=1&copy=2` become `?a=1©=2`. The second example of the figure shows the machine holding on to the letters of the name, seeing the `=` and giving everything back to the value.

## A page can end in any state

The end of the page is an input too, and every state has an answer for it. Text goes out as it is. An open comment goes out with what it had. Half a tag is dropped: `<p>a<b` gives `<p>` and `"a"`, and the `<b` is gone. A page cut off in the middle of a download still shows, minus the piece of tag that never arrived.

The cost is one step per character, plus one for each character read again. The home page of the pocket site has 2,990 characters, and the machine in the figure reads it in 2,990 steps. Nothing in the rules depends on how far away the end is: at most they look a few characters ahead, to recognize a `<!--`, a `<!doctype` or the name in an end tag. That is why the tokenizer works while the page is still coming in from the network. When the bytes run out it keeps the state and the position, and goes on from there when more arrive.

What comes out of here is a flat list. It says there is a `<b>`, a text and a `</b>`, and it does not say that the text is inside the `b`. Who is inside whom is the question of the next chapter.
