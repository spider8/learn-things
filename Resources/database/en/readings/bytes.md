## A byte, and how to write one

A file is a row of **bytes**, and a byte is a number from 0 to 255. There is nothing else in there: text, large numbers and the pages of the database are combinations of bytes, and the pieces of this course handle them one by one.

A byte has 8 **bits**, each one on (1) or off (0). Each bit is worth twice its neighbor on the right:

```figure byte-bits
The eight bits of a byte, from 7 to 0, with what each one is worth: 128, 64, 32, 16, 8, 4, 2 and 1. In `1010 1100`, the ones that are on add up to 172.
```

The byte `1010 1100` has bits 7, 5, 3 and 2 on: 128 + 32 + 8 + 4 = 172. Bit 7, the leftmost one, is the **high bit**. With all eight on the sum is 255, which is why a byte goes no further.

Writing eight zeros and ones gets tiring, so people who read files use **hexadecimal**, base 16: the digits go from 0 to 9 and then from `a` (10) to `f` (15). One hexadecimal digit is worth exactly 4 bits, so a byte is always two digits: `1010` is `a`, `1100` is `c`, and 172 is `ac`. The first digit is worth 16 times the second: `ac` is 10 × 16 + 12 = 172, and `2c` is 2 × 16 + 12 = 44.

In JavaScript, a number with `0x` in front is in hexadecimal and one with `0b` is in binary: `0xac`, `0b10101100` and `172` are the same number. In this course the bytes of a file show up as pairs of hexadecimal digits without the `0x`, like `82 2c`, the way a hex editor shows them. To see a number in those bases, `(172).toString(16)` gives `'ac'` and `(172).toString(2)` gives `'10101100'`.

## Working with bits

Three operators cover nearly everything the course asks for.

`a & b` keeps only the bits that are on in both numbers. It is how you **isolate** a part: `127` is `0111 1111`, so `x & 127` clears the high bit and keeps the low 7, and `x & 128` is non-zero only when the high bit is on. A number used this way is called a **mask**.

`a | b` turns on the bits that are on in either one. It is how you **set** a bit: `x | 128` is `x` with the high bit on.

`a << n` shifts the bits `n` places to the left, and `a >>> n` to the right. Each place to the left doubles the number, and each place to the right halves it and drops the remainder: `5 << 7` is 5 × 128 = 640, and `300 >>> 7` is 2, the same as `Math.floor(300 / 128)`.

```figure bit-masks
One mask at a time over the byte you set: what it clears, what it keeps, and what it turns on.
```

There is a trap, and it holds for all of them: **in JavaScript these operators work on 32 bits**. The number is cut down to 32 bits before the operation, and the result of `&`, `|` and `<<` is read as signed, from -2,147,483,648 to 2,147,483,647.

```ts
2 ** 31 | 0        // -2147483648: bit 31 is the sign
1 << 32            // 1: the shift wrapped around
(2 ** 40 + 5) | 0  // 5: the bits above 31 are gone
2 ** 40 >>> 8      // 0: it should be 2 ** 32
```

The database has numbers up to 2^53 - 1, the largest integer a `number` holds exactly (`Number.MAX_SAFE_INTEGER`). For those, swap the operators for arithmetic, which works at any size:

```figure bit-arithmetic
Each piece of arithmetic and the operator it replaces: `x % 128` instead of `x & 127`, `Math.floor(x / 128)` instead of `x >>> 7` and `x * 128 + group` instead of `(x << 7) | group`. With x = 300 the two agree; with 2 ** 40 + 5, only the first operator is right.
```

In the first one the operator is right with a large number too, because `127` only looks at the low 7 bits, and the cut leaves those alone. In the other two it goes wrong.

With 256 instead of 128, the same arithmetic takes out and puts in a whole byte.

## A number in several bytes

One byte goes up to 255. A larger number takes several, and each byte is worth 256 times the next one, just as each decimal digit is worth 10 times the next. 4,096 is 16 × 256 + 0, the bytes `10 00`. 70,000 in 4 bytes is `00 01 11 70`, because 1 × 65,536 + 17 × 256 + 112 = 70,000.

What is left to decide is the order the bytes go into the file. With the byte worth the most first, the way a number is written on paper, the order is called **big-endian**. With the one worth the least first, **little-endian**. In the database file, SQLite writes everything big-endian. Only the log and its index, in part 4 and at the end of the course, have numbers in the other order. The memory of a Mac is little-endian, which is why a number cannot be copied from memory into the file as it stands.

```figure byte-order
4,096 and 70,000 in both orders, with the weight of each byte under it: in big-endian, `10 00` and `00 01 11 70`; in little-endian, `00 10` and `70 11 01 00`. The strongest color is the byte worth the most.
```

Reading two bytes in big-endian is `data[at] * 256 + data[at + 1]`. Writing is the way back: `Math.floor(value / 256)` in the first byte and `value % 256` in the second. The course brings this arithmetic ready for 2 and 4 bytes (`getU16`, `putU16`, `getU32`, `putU32`); the varint and the integers of a record are yours to write.

## Negative numbers

Bytes have no minus sign. The format stores negative integers in **two's complement**: in a field of `n` bytes, a negative number `x` is stored as `x + 256 ** n`. In 1 byte, -1 becomes 255 and -128 becomes 128. In 2 bytes, -300 becomes 65,536 - 300 = 65,236.

```figure twos-complement
In 1 byte, `00` to `7f` are the numbers from 0 to 127, and `80` to `ff` the ones from -128 to -1. Below, 127 becomes `7f`, -1 becomes `ff`, -128 becomes `80` and -300, in 2 bytes, becomes `fe d4`.
```

When reading, the first byte gives the sign: if it is 128 or more (the high bit on), the number is negative, and the value is what the bytes say minus `256 ** n`. `fe d4` is 65,236, the first byte is past 128, and 65,236 - 65,536 = -300. That is why 1 signed byte goes from -128 to 127 rather than from 0 to 255: half of the 256 values go to the negatives.

## Text in bytes

Text becomes bytes too, and the file's rule for it is **UTF-8**. Each character has a number in Unicode, its **code point**: `a` is 97, `é` is 233, `日` is 26,085 and `😀` is 128,512. UTF-8 writes that number in 1 byte when it goes up to 127, in 2 up to 2,047, in 3 up to 65,535, and in 4 from there on.

The first byte says how many there are. It starts with `0` when it stands alone, with `110` when there are two, with `1110` when there are three, and with `11110` when there are four. The ones after it always start with `10`. The bits left over after those openings are the ones of the code point.

```figure text-bytes
From code point to bytes: each character's bits, shared out over 1 to 4 bytes.
```

Two consequences show up in the pieces. The size of a text in a record is its number of bytes, not its `length` in JavaScript: `'é'.length` is 1 and the `é` takes 2 bytes, `'😀'.length` is 2 and it takes 4. And sorting texts by their bytes gives the same order as sorting by their code points, because a larger number never starts with a smaller byte. Inside, JavaScript keeps text in UTF-16, where that does not hold for characters like `😀`, which is why its `<` is no good for comparing the keys of an index.

## Bytes in JavaScript

A `Uint8Array` is an array of bytes: each position holds an integer from 0 to 255, and writing a larger value keeps only the low 8 bits (300 becomes 44). Every page and record in the course is a `Uint8Array`.

```ts
const data = new Uint8Array(8);  // 8 bytes, all 0
data[0] = 0x82;
data.set([1, 2, 3], 4);          // copies into positions 4, 5 and 6
data.fill(0, 4);                 // zeroes from position 4 to the end
data.copyWithin(2, 0, 2);        // copies bytes 0 and 1 to 2 and 3
```

Two methods take a part out, and the difference between them matters in nearly every piece. `data.subarray(2, 6)` returns a **view**: another `Uint8Array` that sees the same bytes, with no copy, so writing to the view changes `data`. `data.slice(2, 6)` returns a **copy**, which no longer changes along with `data`. A page hands out its cells as views; before rewriting the page, keep copies.

For the one number in the course that is not an integer, a `DataView` reads and writes a `float64` (JavaScript's `number`, in 8 bytes) straight in the bytes, in big-endian unless you ask otherwise. It is built over the `buffer` underneath the `Uint8Array`, and there lies a trap: a view may start in the middle of the buffer, so you have to say where.

```ts
const page = new Uint8Array(4096);
const part = page.subarray(100, 108);
part.byteOffset;                 // 100: where the view starts in the buffer

const view = new DataView(part.buffer, part.byteOffset, part.byteLength);
view.setFloat64(0, 2.5);         // part: 40 04 00 00 00 00 00 00
view.getFloat64(0);              // 2.5
```

With `new DataView(part.buffer)`, without the other two arguments, the count would start at byte 0 of the whole page, and the number would land 100 bytes before its place.
