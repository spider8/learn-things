## A language with no error messages

Write `<p>one<div>two</div></p>` in a page and open it. There is no error, no warning in a corner, no blank screen: the browser shows "one" and "two" on two lines and moves on. Behind that silence there is a rule written down to the last case. The tree it builds has an empty paragraph at the end, and the specification says so, which is why browsers agree on it:

```figure forgiving-tree
The tree of that line. The `html`, the `head` and the `body` were never written; the `div` is a sibling of the first `p`, not its child; and the `</p>` at the end left an empty `p` after the `div`.
```

The tests of the tree builder write the same tree as text: one node per line, two spaces for each level, `<p>` for an element and `"one"` for a text.

The `div` closed the paragraph, because a paragraph cannot hold a block. The `</p>` at the end found no open paragraph, and the rule for a `</p>` with nothing to close is to make an empty one and close it at once. Nobody would write that on purpose. It is in the specification because pages did it, and browsers had to agree on what to show.

## The road not taken

For a few years it looked as if the web would go the other way. XML, published in 1998, has a simple rule for mistakes: the first one stops the reader. XHTML 1.0, in 2000, was HTML rewritten as XML, and a page served as XHTML that leaves out one `</li>` stops at the mistake. WebKit still does it today: it shows a box with the error and only the part of the page that came before it.

Authors did not want that, and neither did readers. Internet Explorer, up to version 8, did not even show a page served as XHTML, so pages that called themselves XHTML were written to work as HTML too and served as plain HTML, and browsers read them with the forgiving parser anyway. In 2004 Apple, Mozilla and Opera started the WHATWG to write down what browsers really did with HTML, mistakes included. Its parsing algorithm became part of HTML5, and the W3C stopped work on XHTML 2 in 2009.

The idea that won is that **every sequence of characters is a page.** The specification does not say "this is invalid, do what you like". For every state and every character it says what happens next, and for most mistakes it also names a parse error, which a validator reports and a browser ignores.

## Two machines

The parser is two machines, one feeding the other. The tokenizer, the first piece you will write, is the first. The second is the **tree builder**, and it keeps two things:

- **The stack of open elements.** A start tag creates an element, adds it as a child of the element on top of the stack and pushes it. An end tag pops elements until it pops the one with its name. Text goes into whatever is on top.
- **The insertion mode**, which says where the parser is in the page: before `html`, in the `head`, after the `head`, in the `body`, after the `body`. The same token means different things in different modes. A `<title>` before the body goes into the head; a letter before the body opens it.

The implied elements come from the modes. A page that starts with `Hello` is in the first mode, where text needs an `html`, so the parser makes one. In "before head" the same text needs a `head`; in "after head" it needs a `body`. Each mode adds the element the next one expects, and the text lands in a body that the page never wrote.

## The rules that close things

Most of the forgiving happens when an element starts or ends:

- **Some elements close a paragraph.** A `div`, a list, a heading, `hr` and the other blocks close an open `p` before they start, which is why `<p>a<div>` gives two siblings.
- **A new item closes the old one.** `<li>a<li>b` is two items. An item of an outer list stays open, because the search for the old item stops at a `ul` or an `ol`.
- **Void elements never open.** `br`, `img`, `hr`, `meta`, `link` and a few others are pushed and popped at once. `<br/>` and `<br>` are the same, and `</br>` is read as `<br>`.
- **An end tag needs an open element.** `</span>` with no `span` open is ignored. The end tag of a block, like the `</div>` of `<div><p><span>a</div>`, closes everything open inside it on its way. That of an element like `span` cannot reach past a "special" element, and the blocks are special: in `<span>a<div>b</span>` the `</span>` stops at the `div` and does nothing.

## What the course leaves out

The full tree builder has more than twenty insertion modes, and the course writes seven: the five above, plus the one before the `head` and the one after the `html`. The rest are for content the course does not draw:

- **Tables.** Text inside a `table` but outside a cell is moved out and placed before the table, a rule called foster parenting.
- **Formatting elements.** `<p><b>x<p>y` leaves `y` bold: `b`, `i`, `a` and the other formatting elements are remembered in a second list and reopened after a block closes them, so the second paragraph gets a `b` of its own. The algorithm that sorts out a misnested end tag is the "adoption agency", one of the most intricate parts of the parser: for `<b><p>x</b>y` it leaves an empty `b` before the paragraph and another around `x` inside it, with `y` outside both.
- **Forms, `template`, frames, and SVG and MathML**, which bring their own rules and namespaces.
- **Scripts.** A `<script>` can call `document.write` and add characters to the input while it is being parsed.

The html5lib tests that check your tree are filtered to the elements the course knows. Inside that set, your tree has to match the one the suite expects, line for line. The examples of this chapter were also opened in WebKit, which built these same trees.
