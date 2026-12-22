## Three opinions about one page

When Håkon Wium Lie proposed style sheets for the web in 1994, the new part was not the properties. Other systems had colors and margins. The new part was that **more than one party** gets a say about the same page: the browser has defaults, the author has a design, and the reader may have needs of their own, like larger text. A page's style is what comes out when those sheets are poured over each other, and the order of the pour gave the language its name: Cascading Style Sheets.

This course has the browser's sheet, which is `AGENT_CSS` in the kernel, the author's `<style>` elements, and the `style` attribute of each element. It leaves out the reader's sheet, but the rules below are the ones that make room for it.

## The path of one property

Take one paragraph and follow its `color` and its `margin-top`:

```figure cascade-winner
The stylesheets in three layers, browser, author and style attribute, and the queue they form for one paragraph. For `color`, `gray` loses to `navy` on specificity and `navy` loses to the attribute's `green`; inside a `div`, the `!important` of `red` wins. For `margin-top`, the author's `4px` beats the browser's `1em`.
```

The cascade first collects every declaration whose selector matches, after shorthands become longhands. `margin: 1em 0` turns into four declarations, so `margin-top: 1em` is a candidate next to the author's `4px`. For `color` there are four declarations and three candidates: the one from `div p` does not count, since this paragraph is not inside a `div`.

Then it sorts them. The first key is **origin and importance**: the browser's sheet is weakest, then the author's, then the `style` attribute. So `margin-top` is `4px`: the author's rule beats the browser's, whatever their selectors. For `color`, the attribute's `green` beats both author rules. Had the paragraph been inside a `div`, `red !important` would win over everything, the attribute included.

When two declarations have the same origin and importance, the second key is **specificity**, and the last is **order**: the declaration that comes later wins. Order is why `p { color: red } p { color: blue }` gives blue, and why a `<style>` at the end of the body still applies to the paragraphs above it. The cascade looks at every sheet the page has so far, and when another one arrives the browser runs it again.

## Specificity is three numbers

A selector's specificity counts its ids, its classes and its tags, and the counts are compared as columns, not added. `#main` is `(1,0,0)` and `.a.b.c.d.e.f.g.h.i.j.k` is `(0,11,0)`, and the id wins, because the first column decides before the second is read. The universal selector `*` and the combinators count for nothing: `div > p` is `(0,0,2)`, just like `div p`.

In a list, each selector has its own specificity. `h1, #title { color: red }` is two rules that happen to share a block, and when an element matches both, the more specific one counts.

The idea behind the numbers is that a rule about one particular element should beat a rule about a kind of element, without anyone having to arrange the sheet in the right order.

## Important turns the order around

`!important` lifts a declaration above every normal one, and among important declarations the order of the origins is reversed, so the browser's important declarations beat everyone's. Inside the author's origin nothing changes: an important `style` attribute still beats an important rule in a sheet. CSS1, in 1996, let the author's important rules win over the reader's. CSS2 turned that around in 1998, so that a reader who needs large text or high contrast can insist on it, and a page cannot take it back.

The same reversal protects the browser: what its sheet marks as important, a page cannot override. In WebKit an important declaration of the browser's sheet beats even an important `style` attribute.

## Inheritance comes after

The cascade answers "which declaration wins". It says nothing when no declaration names a property, and most properties of most elements are never named. Then one of two things happens. An **inherited** property takes the value the parent computed: the color, the font, `line-height` and `text-align` flow down the tree, so a `color` on the `body` colors all the text. Every other property takes its **initial** value: `margin` is not inherited, or every nested block would add its parent's margin again.

Any property can ask for either on purpose. `inherit` takes the parent's value even for a property that does not inherit, and `initial` throws an inherited value away.

## What the course leaves out

Real browsers add more keys to the sort: cascade layers (`@layer`), the encapsulation of shadow trees, and the values of running animations and transitions. Selectors such as `:where()` have specificity zero, and `:is()` takes that of its strongest argument. None of these change the shape of the algorithm, which is the one you are about to write: collect, sort, take the last valid one.
