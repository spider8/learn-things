## The parts of an address

The click has reached an `<a>`, and its `href` says where to go. What is written there is often only a piece, like `mosaic.html`, and the browser needs a complete address to fetch anything. A complete address has up to six parts:

| Part | In `http://pocket.test:8080/history/css.html?v=2#end` | What it says |
|---|---|---|
| scheme | `http` | how to talk to the server |
| host | `pocket.test` | which machine to talk to |
| port | `8080` | on which of its ports |
| path | `/history/css.html` | what to ask for |
| query | `v=2` | parameters of the request |
| fragment | `end` | where on the page to stop |

The standard also takes a user name and a password before the host, as in `http://ana:secret@pocket.test/`. Hardly any link uses them, and the course does not read addresses that have them.

Each scheme has a **default port**, 80 for `http` and 443 for `https`, and it is not written. `http://a.test:80/` and `http://a.test/` are the same address, and the browser always keeps the second. Otherwise a link you have already visited would look new just because of the port.

The **fragment** is the only part that never leaves the computer. The request to the server carries the path and the query, and it is the browser that scrolls the page to `end`, after it has arrived (RFC 9110, section 7.1). That is why clicking `#end` on the current page fetches nothing.

The scheme, the host and the port together are the **origin**. It is what the browser uses to decide what one page may see of another: `http://a.test` and `https://a.test` are different origins, and a script from one cannot read the contents of the other.

## Relative to what

An address that does not say everything is **relative**, and what is missing comes from the address of the page it is on. That way a whole site can move to another host without its inner links changing. The rule is to read the link from left to right: from the first part it brings, everything is the link's; what comes before is the page's.

```figure url-resolve
The page's address lends the link whatever it lacks. The color shows where each part came from, and what is struck through was left behind.
```

The path is the only part that mixes. The page's path loses what comes after its last `/`, and the link's goes in its place. Starting from `http://pocket.test/history/css.html?v=2#end`:

| Link | Result |
|---|---|
| `mosaic.html` | `http://pocket.test/history/mosaic.html` |
| `../index.html` | `http://pocket.test/index.html` |
| `../../../index.html` | `http://pocket.test/index.html` |
| `/index.html` | `http://pocket.test/index.html` |
| `?v=3` | `http://pocket.test/history/css.html?v=3` |
| `#top` | `http://pocket.test/history/css.html?v=2#top` |
| empty | `http://pocket.test/history/css.html?v=2` |
| `//other.test/x` | `http://other.test/x` |

A `..` segment takes away the one before it, and a `.` does nothing. At the root there is nothing to take, and the remaining `..` segments vanish silently: no path climbs above `/`. The page's query stays only when the link brings neither a path nor a query, and its fragment never stays.

The final slash changes everything. In `/history/` the last segment is empty, and `mosaic.html` goes inside `history`. In `/history` the last segment is `history`, and the same link leads to `/mosaic.html`. That is why so many servers redirect the second address to the first.

## Letters that do not fit in an address

An address carries only ASCII characters, and some of those already have a job: a `?` in a file name would start the query. What may not appear is written as `%` and two hexadecimal digits, one group for each byte of the character in UTF-8. `é` has two bytes, `C3` and `A9`, and `café.html` becomes `caf%C3%A9.html`.

Each part has its own list of what to encode. A `?` has to become `%3F` in the path and can stay as it is in the query, which has already started. Quotes, `<` and `>` are encoded everywhere, because an address is often copied into HTML.

The standard treats `%2e` as a dot, and `%2e%2e/` goes up a directory just like `../`. This has been the way in for many attacks. A server that looks for `..` in the text of the request, does not find it, and only then decodes the path hands over a file from outside the site's folder: that is **path traversal**. The defense is to resolve first and check afterwards.

## History is a list and a place

The browser keeps the addresses you visit in a list, and also keeps where in it you are. Going back and forward only changes the place. A new visit cuts everything after it and puts the new page at the end.

```figure history-stack
History is a list and a place in it. Go back twice and visit another page: what was ahead is lost.
```

The cut is a choice. Keeping both paths would make a tree, and a forward button would not know which branch to follow. The list loses part of the story so that the two buttons always have a single answer.
