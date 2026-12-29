## A language with no error messages

Write `<p>one<div>two</div></p>` in a page and open it. There is no error, no warning in a corner, no blank screen: the browser shows "one" and "two" on two lines and moves on. Behind that silence there is a rule written down to the last case. The tree it builds has an empty paragraph at the end, and the specification says so, which is why browsers agree on it:

```figure forgiving-tree
The tree of that line. The `html`, the `head` and the `body` were never written; the `div` is a sibling of the first `p`, not its child; and the `</p>` at the end left an empty `p` after the `div`.
```

The tests of the tree builder write the same tree as text: one node per line, two spaces for each level, `<p>` for an element and `"one"` for a text.

The `div` closed the paragraph, because a paragraph cannot hold a block. The `</p>` at the end found no open paragraph, and the rule for a `</p>` with nothing to close is to make an empty one and close it at once. Nobody would write that on purpose. It is in the specification because pages did it, and browsers had to agree on what to show.

## The road not taken

For a few years it looked as if the web would go the other way. XML, published in 1998, has a simple rule for mistakes: the first one stops the reader. XHTML 1.0, in 2000, was HTML rewritten as XML, and a page served as XHTML that leaves out one `</li>` stops at the mistake. WebKit still does it today: it shows a box with the error and the page only up to it, without the text of the item where it stopped.

```figure strict-or-forgiving
The same list read under both rules. XML stops at the first mistake; HTML has an answer for each one.
```

Authors did not want that, and neither did readers. Internet Explorer, up to version 8, did not even show a page served as XHTML, so pages that called themselves XHTML were written to work as HTML too and served as plain HTML, and browsers read them with the forgiving parser anyway. In 2004 Apple, Mozilla and Opera started the WHATWG to write down what browsers really did with HTML, mistakes included. Its parsing algorithm became part of HTML5, and the W3C stopped work on XHTML 2 in 2009.

The idea that won is that **every sequence of characters is a page.** The specification does not say "this is invalid, do what you like". For every state and every character it says what happens next, and for most mistakes it also names a parse error, which a validator reports and a browser ignores. In `<p =a>` the error is called `unexpected-equals-sign-before-attribute-name`, and the result is a `p` with an attribute named `=a`.

Having a single answer for each case is a matter of security too. A site that accepts HTML in its comments runs each one through a filter, which builds the tree, takes out what is dangerous and writes it back as text. If the filter builds one tree and the browser builds another, a stretch that was plain text to the filter can turn into a `<script>` on the page. This family of holes is called **mXSS**, and the way to avoid it is for the filter to read the page with the browser's own algorithm, character by character.

## Two machines

The parser is two machines, one feeding the other. The first is the tokenizer, from the previous chapter. The second is the **tree builder**, and it keeps two things:

- **The stack of open elements.** A start tag creates an element, adds it as a child of the element on top of the stack and pushes it. An end tag pops elements until it pops the one with its name. Text goes into whatever is on top.
- **The insertion mode**, which says where the parser is in the page: before `html`, in the `head`, after the `head`, in the `body`, after the `body`. The same token means different things in different modes. A `<title>` before the body goes into the head; a letter before the body opens it.

The course writes seven modes, under the names they have in the code. The first one merges two from the specification, the one that waits for the doctype and the one that waits for the `html`:

| Mode | Where you are | What it makes, if missing | The next mode |
|---|---|---|---|
| `initial` | before the `html` | `html` | `before-head` |
| `before-head` | before the `head` | `head` | `in-head` |
| `in-head` | inside the `head` | nothing: the `head` closes | `after-head` |
| `after-head` | between `head` and `body` | `body` | `in-body` |
| `in-body` | inside the `body` | nothing | `after-body`, at `</body>` |
| `after-body` | after `</body>` | nothing | `after-after-body`, at `</html>` |
| `after-after-body` | after `</html>` | nothing | none |

The last two are not a dead end: if content still comes after `</body>`, the parser goes back to `in-body` and puts it there.

The implied elements come from the first four. A page that starts with `Hello` is in `initial`, where text needs an `html`, so the parser makes one. That does not use the text up: the **same token is tried again** in the next mode, where the `head` is missing, and then in the one after, until it lands in a `body` the page never wrote.

```figure stack-and-mode
Each token changes the stack, and the stack decides where the next one goes. Pick a page and step through it: one token may be tried again in several modes before it gets in.
```

The page from the opening is the second example of the figure. The `<p>` goes through four modes before it gets in, and leaves `html`, `head` and `body` behind it. `"one"` goes to the top of the stack, which is the `p`. `<div>` is on the list of those that close a paragraph: the `p` leaves the stack, and the `div` goes in as a child of the `body`. `</div>` takes the `div` off. `</p>` looks for a `p` on the stack, finds none, and the rule says to make an empty one and close it at once.

Two things hold after every token, on any page. The stack goes down the tree: each element on it is inside the one below it. And the tree is already a document, with whatever has come in so far. The second one is what lets a browser show half a page while the rest is on its way. The cost can be read off the figure too: each element goes onto the stack once and comes off once, and a stray end tag costs, at worst, one look at each open element. The machine never returns to a token it has used.

The feeding also runs the other way. In the specification it is the tree builder that, on getting a `<style>` or a `<title>`, tells the tokenizer to go into raw text. The course's tokenizer decides on its own, by the name of the tag. The two only disagree where the name is not enough: inside an `<svg>`, `title` and `style` are ordinary elements, with tags inside, and only the tree knows that it is in an `<svg>`.

## The rules that close things

Most of the forgiving happens when an element starts or ends:

- **Some elements close a paragraph.** A `div`, a list, a heading, `hr` and the other blocks close an open `p` before they start, which is why `<p>a<div>` gives two siblings.
- **A new item closes the old one.** `<li>a<li>b` is two items. An `li` also closes an open `p`, like the blocks above. An item of an outer list stays open, because the search for the old item stops at a `ul` or an `ol`.
- **Void elements never open.** `br`, `img`, `hr`, `meta`, `link` and a few others are pushed and popped at once. `<br/>` and `<br>` are the same, and `</br>` is read as `<br>`.
- **An end tag needs an open element.** `</span>` with no `span` open is ignored. The exceptions are `</p>`, which makes an empty paragraph, and `</br>`.

## How far an end tag can see

An end tag looks for its element on the stack, from the top down, and everything above it leaves along with it. What is missing is where the search **gives up**. If it always went to the bottom, a stray `</span>` inside a card would close a `span` opened long before, on the outside, and take the whole card with it.

That is why there are **barriers**: elements the search does not cross. For an `</li>`, the barrier is the nearest `ul` or `ol`, so an inner item never closes the outer one. For an end tag like `</span>`, any block is a barrier. For the end tag of a block, only the `html` is: it goes through whatever is there. The specification says that an element with no barrier in the way is **in scope**, and it has more barriers than the course, such as the cells of a table and `button`.

Compare the fourth and fifth examples of the figure:

- In `<div><p><span>a</div>b`, the `</div>` belongs to a block. It passes the `span` and the `p`, finds the `div` and takes all three off. The `b` ends up outside everything.
- In `<span>a<div>b</span>c`, the `</span>` looks at the `div`, which is a barrier, and gives up. Nothing closes, and the `c` stays inside the `div`, in the same text node: `"bc"`.

## What the course leaves out

The full tree builder has more than twenty insertion modes. The ones missing from the table are for content the course does not draw:

- **Tables.** Text inside a `table` but outside a cell is moved out and placed before the table, a rule called foster parenting.
- **Formatting elements.** `<p><b>x<p>y` leaves `y` bold: `b`, `i`, `a` and the other formatting elements are remembered in a second list and reopened after a block closes them, so the second paragraph gets a `b` of its own. The algorithm that sorts out a misnested end tag is the "adoption agency", one of the most intricate parts of the parser: for `<b><p>x</b>y` it leaves an empty `b` before the paragraph and another around `x` inside it, with `y` outside both.
- **Forms, `template`, frames, and SVG and MathML**, which bring their own rules and namespaces.
- **Scripts.** A `<script>` can call `document.write` and add characters to the input while it is being parsed.

The html5lib tests that check your tree are filtered to the elements the course knows. Inside that set, your tree has to match the one the suite expects, line for line. The examples of this chapter were also opened in WebKit, which built these same trees.
