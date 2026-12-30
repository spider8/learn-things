# When the list gets long
summary: A tree of pieces that finds a position or a line in twenty steps, how it stays low, and the rope, which keeps every version of the text for almost nothing.

## A thousand edits, two thousand pieces

The piece table of the last chapter keeps its pieces in an array. An edit in a new place splits one piece and puts another in the middle, so it adds two to the list: after 1,000 scattered edits there are 2,001 pieces, and finding the one for a position reads half of them on average. After a replace that touches a million places, each search reads a million pieces.

The line index suffers from the other side. It finds fast, but a letter at the start of the file adds 1 to every start that comes after. In both cases the list charges for everything on one side of the edit: to find, everything before it; to fix, everything after it.

## A tree that adds up

Put the pieces in a **binary tree**. Each node holds one piece and has up to two children: below it, to the left, sit the pieces that come before it in the text, and to the right the ones that come after. The node above all the others is the **root**. Then give each node one more number: **how many letters there are in everything to the left and below it**.

Finding a position is going down from the root, with three cases at each node. If the position is less than the number on the left, go down to the left. If it falls inside the node's own piece, you found it. Otherwise take off what was left behind, the letters on the left and the node's own, and go down to the right with what remains.

```figure piece-tree
Seven pieces in a tree. Each node knows how much text is to its left, and that is enough to find a position or a line.
```

For position 52, the root D has 37 letters to its left and 3 of its own: 52 is not less than 40, so the search goes down to the right looking for 12. F has 9 to its left and 8 of its own, and 12 sits between 9 and 17: it is cell 3 of F. That was 2 nodes, where the list would read 6 pieces.

The difference grows with the text. Each step goes down one level, and in a full tree each level has twice the nodes of the one above. A million pieces fit in 20 levels, because 2 multiplied by itself 20 times is over a million. The search reads at most 20 nodes, not 500,000 pieces.

Editing is cheap too, and the reason is what the number leaves out. It only adds up the left side, so one more letter in a piece changes only the nodes above it that have it on their left. In the edit mode of the figure, two letters in C take the number of D from 37 to 39, and no other one changes. That is the rule the tree has to keep: the number of a node is always the sum of what is to its left.

## Lines for free

Keep a second number in each node: how many newlines there are to its left. "Where does line 5 start?" becomes "where is newline number 5?", and the answer is the same way down, counting newlines instead of letters. The whole line index becomes one number per node, and no edit has to add 1 to 99,999 starts any more: it fixes the nodes on the path and stops.

This is what the tree in VS Code looks like, which the team calls a *piece tree*. Each node has a `left_subtree_length`, in characters, and a `left_subtree_lfcnt`, in newlines. The file read from disk stays in blocks of 64 KB, each with the list of its own newlines. A node can cover a whole block, with a thousand lines, and only inside it does the binary search of the last chapter come in.

## Keeping the tree low

The 20 steps hold for a full tree. Someone typing at the end of the file always adds to the right of the last node, and the tree turns into a slanted queue: seven pieces, seven levels. Searching it is walking the list again.

The way out is to **rotate**. When one side gets too deep, the child goes up to its parent's place, and the parent goes down to the child's other side. The order of the text does not change, because what came before is still on the left, and only the nodes that turned have to redo their sum.

```figure tree-balance
Seven pieces of 10 letters each, always typed at the end, in two trees. The one on the right turns when one side is two levels deeper than the other.
```

The rule for when to rotate gives the tree its name. An **AVL** tree turns like the one in the figure, at two levels of difference. A **red-black** tree, which VS Code uses, puts up with more slant in exchange for turning less. At worst the first is one and a half times as tall as a full tree, and the second twice as tall: for a million pieces that is 40 steps at most, never a million. The course stops there: piece 3 keeps a list, which is enough for the files of the Pocket Editor.

## Rope: the text in the leaves

A **rope** is another tree for the same problem. Instead of pointing at two large strings, it cuts the text into small stretches and keeps them in the **leaves**, the nodes with no children. The nodes above only have the count of what is to their left. And there is one more rule: **no node changes after it is created**.

Since nothing can change, an edit creates nodes. It writes a new leaf, then a node that points to that leaf in place of the old one, and so on up to a new root. Whatever is off that path serves both versions just as it is:

```figure rope-versions
One change in a rope, `e meio` (and a half) typed into `um dois tres quatro` (one to four): three new nodes, and the rest shared with the version before.
```

In a tree of 20 levels, one more version of the text costs 20 nodes, however large the file is. Undoing is going back to the old root. And another part of the program, like the one that colors the code or the one that writes to disk, can go on reading the version it was given while the person types: that version is never going to change.

The price is the nodes. Every key creates a few, and the ones nobody uses any more have to be collected from memory; reading one letter means going down the tree, where an array answers at once. Real ropes lower both costs with many children per node and a longer stretch in each leaf, up to 128 characters in Zed. The `+=` of JavaScript from the last chapter is the smallest rope there is: one node with two parts, which the engine joins when someone reads it.

## Who picked what

| Editor | Structure | What it solves |
| --- | --- | --- |
| Kilo | array of lines | the whole editor fits in a thousand lines of C |
| Emacs | gap buffer | typing in the same place moves nothing |
| Vim | lines in blocks, with a tree on top | the text lives in a file on disk, and memory only has the blocks in use |
| VS Code | piece table in a tree | opening large files without copying them |
| Zed | rope | several parts of the program read versions at the same time |
| Helix | rope | keeping a version of the text costs almost nothing |
| CodeMirror 6 | tree of lines that never changes | each state of the editor can be kept and compared |

None of these reasons is "it is the fastest". Each team had one action that hurt, like opening a huge file or coloring while someone types, and picked the structure in which that action is cheap.

## Try it

In the Pocket Editor, pick Piece table and put a letter in ten different places of the text, with `w`, `i` and `<Esc>`. The panel shows the list grow from one piece to about twenty. Count how many the next edit at the end of the text has to walk, and compare: a tree of 5 levels holds up to 31 pieces, and would read 5.
