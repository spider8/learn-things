
## One number, several boxes

A byte goes up to 255, and a port goes up to 65,535. The number has to be cut into bytes, and cutting is the same as in decimal: 50,000 is 195 × 256 + 80, so its two bytes are 195 and 80, `c3 50`.

What is missing is the order. Putting 195 first is called **big-endian**, because the end of the number that is worth most comes first, as we write in decimal. Putting 80 first is **little-endian**.

```figure number-bytes
A number cut into bytes, in the two orders. Drag it and see which byte changes first; then read the bytes in the wrong order.
```

Read in the wrong order, port 80 becomes 20,480. There is no error and no warning: both are valid ports, and the connection just goes to a program that does not exist. This mistake is so common that the ports 20480 and 47873 still show up in logs. They are 80 and 443 read backwards.

## The network chose one

All the headers in this course send the byte worth most first, and because of that big-endian is also called **network order**. RFC 791 fixed it in 1981. The advantage is small, and what counts is that everyone does the same.

Most processors chose the other one. In the memory of a Mac or of a PC, 50,000 is `50 c3`. A C program converts at every border, with functions called `htons` and `ntohl`, and forgetting one is a classic mistake. In TypeScript we handle bytes one by one, and the order stays written in the code: `bytes[at] * 256 + bytes[at + 1]`.

## The card chose the other

In the driver you will find both. The frame that is in the buffer belongs to the network, and is big-endian. The settings the card shows, such as the MTU, belong to the computer, and in virtio they are **little-endian**. The same driver reads 1,500 as `05 dc` in one place and as `dc 05` in another.

There is no way to find out by looking at the bytes. `05 dc` is 1,500 or 56,325, and both are numbers. Only the specification says, and that is why the first thing to look for in one is the order of the bytes.

