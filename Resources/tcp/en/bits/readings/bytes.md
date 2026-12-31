
## Eight answers in a row

A cable carries bits, and the smallest thing a program reads from it is a **byte**: eight bits, 256 combinations. The byte does not say what it means. The same `01000101` is the number 69, the letter `E`, and the first byte of almost every IPv4 packet, where its two halves are two separate numbers. Whoever reads decides, and a protocol is an agreement about that.

The bit on the left is worth 128 and each one after it is worth half. Turn some of them on and watch the three ways of writing the result:

```figure byte-bits
One byte, bit by bit. Click a bit to flip it and see the number, the two hexadecimal digits and what an IPv4 header would read there.
```

Hexadecimal exists because of the halves. Four bits have 16 combinations, and one digit from `0` to `f` names each of them. So a byte is always two digits, and each digit can be read without the other. In decimal, 69 hides the 4 and the 5. In hexadecimal, `45` shows them.

That is why network tools print packets in hexadecimal. With some practice you read `45` as "version 4, header of 5 words", without doing any arithmetic.

## Touching one bit without touching the others

A TCP header keeps eight flags in one byte. To turn SYN on without disturbing ACK, you need an operation that changes one bit and leaves the other seven. It takes a second byte, the **mask**, with 1 in the bits that matter.

- `byte | mask` turns on the bits of the mask.
- `byte & ~mask` turns them off.
- `byte ^ mask` flips them.
- `byte & mask` looks at them: all the others become 0.

In the first three, the bits where the mask is 0 come out as they went in.

```figure bit-operation
A byte of TCP flags, a mask and an operation. Change either of them and see which bits of the result moved.
```

Adding seems to do the same as `|`, and it does while the bit is off. With the bit already on, the addition carries and spoils the neighbor: SYN is 2, and 2 + 2 is 4, which is RST. The `|` can be repeated as many times as you like.

To look at a mask with more than one bit, decide what the question is. `(byte & mask) !== 0` asks whether **any** of them is on. `(byte & mask) === mask` asks whether **all** are. The two are the same with one bit, and that is how the mistake gets in.

## Fields that are not bytes

Headers were designed when every bit on the line cost money, and nothing forces a field to have 8. The IPv4 version has 4 bits, the header length has the other 4, and "do not split" is a single bit in the middle of two bytes.

For the halves, a shift and a mask are enough: `byte >>> 4` brings the high half down, and `byte & 0x0f` erases it. For fields of any size, number the bits of the whole list from left to right, as the drawings in the RFCs do. Bit `i` is in byte `i >>> 3`, and inside it there are `7 - i % 8` bits to its right.

Care is needed with JavaScript: its bit operations work on **signed** 32-bit numbers. `1 << 31` is negative. To build a number of 32 bits, multiply by 2 instead of shifting, or finish with `>>> 0`.

