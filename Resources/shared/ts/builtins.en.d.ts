// The JavaScript built-ins that the editor suggests, read by the app's own declaration parser.
// Same members, order and signatures as builtins.pt.d.ts; only the docs differ.

/** Text. A string never changes: every method returns a new value. */
interface String {
    /** How many UTF-16 units the text has. An emoji usually counts as 2 or more. */
    readonly length: number;
    /** Returns the character at `index`; a negative index counts from the end, so `at(-1)` is the last one. Outside the text it returns `undefined`. */
    at(index: number): string | undefined;
    /** Returns the character at `index`, or an empty string when the index is outside the text. */
    charAt(index: number): string;
    /** Returns the code (0 to 65535) of the UTF-16 unit at `index`. Past the end it returns `NaN`. */
    charCodeAt(index: number): number;
    /** Returns the whole code point that starts at `index`, even when it takes two units, as an emoji does. Past the end it returns `undefined`. */
    codePointAt(index: number): number | undefined;
    /** Returns this text followed by the others. The `+` operator does the same. */
    concat(...strings: string[]): string;
    /** Tells whether the text ends with `search`. With `end`, it looks only at the first `end` characters. */
    endsWith(search: string, end?: number): boolean;
    /** Tells whether `search` appears in the text, looking from `start` on. It does not accept a RegExp. */
    includes(search: string, start?: number): boolean;
    /** Returns the index of the first occurrence of `search` from `start` on. When there is none it returns -1, which counts as true in an `if`. */
    indexOf(search: string, start?: number): number;
    /** Returns the index of the last occurrence of `search`, or -1 when there is none. */
    lastIndexOf(search: string, start?: number): number;
    /** Compares in alphabetical order: negative when this text comes first, positive when it comes after, 0 when they are equivalent. Useful inside `sort`. */
    localeCompare(other: string): number;
    /** Returns the first match with its groups, or `null`. With the `g` flag it returns only the matched texts, without groups or index. */
    match(regexp: string | RegExp): RegExpExecArray | null;
    /** Walks through all the matches, each one with its groups and index. The RegExp needs the `g` flag, or it throws a TypeError. */
    matchAll(regexp: RegExp): IterableIterator<RegExpExecArray>;
    /** Returns the text in one Unicode form (`NFC` by default). It makes an accented letter written in two different ways compare as equal. */
    normalize(form?: string): string;
    /** Returns the text completed at the end, with spaces or with `fill`, up to `length`. Text that is already that long comes back as it is. */
    padEnd(length: number, fill?: string): string;
    /** Returns the text completed at the start, with spaces or with `fill`, up to `length`. `"7".padStart(2, "0")` gives `"07"`. */
    padStart(length: number, fill?: string): string;
    /** Returns the text repeated `count` times. A negative count throws a RangeError. */
    repeat(count: number): string;
    /** Returns a copy with the match replaced by a text or by the result of a function. Without the `g` flag, only the first match changes. */
    replace(search: string | RegExp, replacement: string | ((match: string, ...groups: any[]) => string)): string;
    /** Returns a copy with every occurrence replaced. When `search` is a RegExp, it needs the `g` flag. */
    replaceAll(search: string | RegExp, replacement: string | ((match: string, ...groups: any[]) => string)): string;
    /** Returns the index of the first match, or -1 when there is none. */
    search(regexp: RegExp): number;
    /** Returns the part from `start` up to `end`, without including `end`. Negative numbers count from the end. */
    slice(start?: number, end?: number): string;
    /** Returns an array with the parts between the separators. Splitting by `""` separates UTF-16 units and cuts an emoji in half; `[...text]` does not. */
    split(separator: string | RegExp, limit?: number): string[];
    /** Tells whether the text has `search` right at `start` (0 by default). */
    startsWith(search: string, start?: number): boolean;
    /** Returns the part from `start` up to `end`, without including `end`. Unlike `slice`, a negative number counts as 0, and `start` greater than `end` swaps the two. */
    substring(start: number, end?: number): string;
    /** Returns the text in lowercase. */
    toLowerCase(): string;
    /** Returns the text in uppercase. The length can change: `"ß"` becomes `"SS"`. */
    toUpperCase(): string;
    /** Returns the text without the whitespace at both ends, line breaks included. */
    trim(): string;
    /** Returns the text without the whitespace at the end. */
    trimEnd(): string;
    /** Returns the text without the whitespace at the start. */
    trimStart(): string;
}

/** A number, whole or with decimals, always in 64-bit floating point. */
interface Number {
    /** Returns text with exactly `digits` decimal places (0 by default), rounded. The result is a string, not a number. */
    toFixed(digits?: number): string;
    /** Returns text with `digits` significant digits. It may use exponent notation, such as `"1.2e+5"`. */
    toPrecision(digits?: number): string;
    /** Returns text in exponent notation, with `digits` places after the point: `(1500).toExponential(1)` gives `"1.5e+3"`. */
    toExponential(digits?: number): string;
    /** Returns the number as text, in base 10 or in `radix` (2 to 36). `(255).toString(16)` gives `"ff"`. */
    toString(radix?: number): string;
    /** Returns the number written as people write it in a language, with separators: `(1234.5).toLocaleString("en-US")` gives `"1,234.5"`. */
    toLocaleString(locale?: string): string;
}

/** `true` or `false`. */
interface Boolean {
    /** Returns `"true"` or `"false"`, as text. Both count as true in an `if`. */
    toString(): string;
    /** Returns the value itself, `true` or `false`. */
    valueOf(): boolean;
}

/** A regular expression: a text pattern to search for. */
interface RegExp {
    /** The pattern as text, without the slashes and the flags. */
    readonly source: string;
    /** The flags as text, in alphabetical order, such as `"gi"`. */
    readonly flags: string;
    /** Whether it has the `g` flag, which looks for all the matches. */
    readonly global: boolean;
    /** Whether it has the `i` flag, which treats uppercase and lowercase as equal. */
    readonly ignoreCase: boolean;
    /** Whether it has the `m` flag, with which `^` and `$` also match at the start and end of each line. */
    readonly multiline: boolean;
    /** Whether it has the `s` flag, with which `.` also matches a line break. */
    readonly dotAll: boolean;
    /** Whether it has the `y` flag, which only matches exactly at `lastIndex`. */
    readonly sticky: boolean;
    /** Whether it has the `u` flag, which reads whole code points instead of UTF-16 units. */
    readonly unicode: boolean;
    /** Where the next `exec` or `test` starts, only with the `g` or `y` flag. You can change it. */
    lastIndex: number;
    /** Returns the match with its groups and index, or `null`. With the `g` or `y` flag it keeps `lastIndex`, and the next call continues from there. */
    exec(text: string): RegExpExecArray | null;
    /** Tells whether the pattern matches the text. With the `g` or `y` flag it moves `lastIndex`, so repeating the call can give another answer. */
    test(text: string): boolean;
    /** Returns the expression as it is written in code, with slashes and flags: `"/[0-9]+/g"`. */
    toString(): string;
}

/** What `exec` and `match` return: position 0 has the whole match, and the next ones have the groups. */
interface RegExpExecArray extends Array<string> {
    /** Where the match starts in the text. */
    index: number;
    /** The whole text that was searched. */
    input: string;
    /** The named groups, such as `(?<year>[0-9]+)`, by name. It is `undefined` when the pattern has none. */
    groups: Record<string, string> | undefined;
}

/** A list of values in order, with indexes from 0. */
interface Array<T> {
    /** How many items the array has. Assigning a smaller number cuts the items at the end. */
    length: number;
    /** Returns the item at `index`; a negative index counts from the end, so `at(-1)` is the last one. Outside the array it returns `undefined`. */
    at(index: number): T | undefined;
    /** Adds items at the end. It changes the array and returns the new length, not the array. */
    push(...items: T[]): number;
    /** Removes the last item and returns it. It changes the array; when empty, it returns `undefined`. */
    pop(): T | undefined;
    /** Removes the first item and returns it. It changes the array, and the other items move one position back. */
    shift(): T | undefined;
    /** Adds items at the start. It changes the array and returns the new length. */
    unshift(...items: T[]): number;
    /** Returns a copy of the part from `start` up to `end`, without including `end`. It does not change the array; `splice` does. */
    slice(start?: number, end?: number): T[];
    /** Removes `deleteCount` items from `start` on and puts the new ones there. It changes the array and returns the removed items; without `deleteCount`, it removes up to the end. */
    splice(start: number, deleteCount?: number, ...items: T[]): T[];
    /** Returns a new array with the items of this one followed by the others. It does not change either one. */
    concat(...items: (T | T[])[]): T[];
    /** Returns a text with all the items, with `separator` between them. Without it, the separator is a comma. */
    join(separator?: string): string;
    /** Returns a new array with the result of the function for each item. It does not change the original. */
    map<U>(callback: (value: T, index: number) => U): U[];
    /** Returns a new array with only the items for which the function returns true. It does not change the original. */
    filter(predicate: (value: T, index: number) => boolean): T[];
    /** Does a `map` and joins the arrays that the function returns into a single one, one level deep. */
    flatMap<U>(callback: (value: T, index: number) => U | U[]): U[];
    /** Returns a new array with the inner arrays opened, one level deep or as many as `depth`. */
    flat(depth?: number): any[];
    /** Goes through the items from left to right, accumulating a value, and returns it. Without `initial`, an empty array throws a TypeError. */
    reduce<U>(callback: (total: U, value: T, index: number) => U, initial?: U): U;
    /** Does the same as `reduce`, from the last item to the first. */
    reduceRight<U>(callback: (total: U, value: T, index: number) => U, initial?: U): U;
    /** Calls the function for each item and returns nothing. A `return` inside it only skips to the next item; to stop early, use `for...of`. */
    forEach(callback: (value: T, index: number) => void): void;
    /** Returns the first item for which the function returns true, or `undefined` when there is none. */
    find(predicate: (value: T, index: number) => boolean): T | undefined;
    /** Returns the index of the first item for which the function returns true, or -1 when there is none. */
    findIndex(predicate: (value: T, index: number) => boolean): number;
    /** Returns the last item for which the function returns true, or `undefined` when there is none. */
    findLast(predicate: (value: T, index: number) => boolean): T | undefined;
    /** Returns the index of the last item for which the function returns true, or -1 when there is none. */
    findLastIndex(predicate: (value: T, index: number) => boolean): number;
    /** Returns the index of the first item equal (`===`) to `item`, or -1 when there is none. Two objects with the same content are not equal. */
    indexOf(item: T, start?: number): number;
    /** Returns the index of the last item equal (`===`) to `item`, or -1 when there is none. */
    lastIndexOf(item: T, start?: number): number;
    /** Tells whether the array has `item`. It finds `NaN`, which `indexOf` does not. */
    includes(item: T, start?: number): boolean;
    /** Tells whether the function returns true for at least one item. In an empty array the answer is `false`. */
    some(predicate: (value: T, index: number) => boolean): boolean;
    /** Tells whether the function returns true for all the items. In an empty array the answer is `true`. */
    every(predicate: (value: T, index: number) => boolean): boolean;
    /** Sorts the array itself and returns it. Without `compare` it compares as text, so 10 comes before 9; for numbers use `(a, b) => a - b`. */
    sort(compare?: (a: T, b: T) => number): T[];
    /** Returns a sorted copy, without changing the array. Without `compare` it compares as text, like `sort`. */
    toSorted(compare?: (a: T, b: T) => number): T[];
    /** Reverses the order of the array itself and returns it. For a copy, use `toReversed`. */
    reverse(): T[];
    /** Returns a copy in reverse order, without changing the array. */
    toReversed(): T[];
    /** Does what `splice` does, but on a copy. It returns the whole copy, not the removed items. */
    toSpliced(start: number, deleteCount?: number, ...items: T[]): T[];
    /** Returns a copy with the item at `index` replaced. An index outside the array throws a RangeError. */
    with(index: number, value: T): T[];
    /** Puts `value` in every position, or from `start` up to `end`. It changes the array; an object is the same one in all the positions, not a copy. */
    fill(value: T, start?: number, end?: number): T[];
    /** Walks through the pairs of index and item: `for (const [i, x] of list.entries())`. */
    entries(): IterableIterator<[number, T]>;
    /** Walks through the indexes, from 0 to the last one. */
    keys(): IterableIterator<number>;
    /** Walks through the items in order, as `for...of` does. */
    values(): IterableIterator<T>;
}

/** Pairs of key and value, in the order in which they were inserted. The key can be of any type. */
interface Map<K, V> {
    /** How many pairs it has. It is a property, without parentheses, and there is no `length`. */
    readonly size: number;
    /** Returns the value of the key, or `undefined` when the key is not there. An object used as a key is only found with that same object. */
    get(key: K): V | undefined;
    /** Stores the value under the key, replacing the previous one. It changes the map and returns the map itself. */
    set(key: K, value: V): Map<K, V>;
    /** Tells whether the key is there, even when its value is `undefined`. */
    has(key: K): boolean;
    /** Removes the key and its value. It changes the map and tells whether the key was there. */
    delete(key: K): boolean;
    /** Removes all the pairs. */
    clear(): void;
    /** Calls the function for each pair. The value comes first, and the key second. */
    forEach(callback: (value: V, key: K) => void): void;
    /** Walks through the keys, in insertion order. It is not an array; `[...map.keys()]` makes one. */
    keys(): IterableIterator<K>;
    /** Walks through the values, in insertion order. It is not an array; `[...map.values()]` makes one. */
    values(): IterableIterator<V>;
    /** Walks through the pairs `[key, value]`, in insertion order, as `for...of` on the map does. */
    entries(): IterableIterator<[K, V]>;
}

/** Values without repetition, in the order in which they were inserted. */
interface Set<T> {
    /** How many values it has. It is a property, without parentheses, and there is no `length`. */
    readonly size: number;
    /** Adds the value, if it is not there yet. It changes the set and returns the set itself, so it does not tell whether the value was new. */
    add(value: T): Set<T>;
    /** Tells whether the value is in the set. Two objects with the same content are different values. */
    has(value: T): boolean;
    /** Removes the value. It changes the set and tells whether the value was there. */
    delete(value: T): boolean;
    /** Removes all the values. */
    clear(): void;
    /** Calls the function for each value, in insertion order. */
    forEach(callback: (value: T) => void): void;
    /** Walks through the values, in insertion order. It is not an array; `[...set]` makes one. */
    values(): IterableIterator<T>;
    /** Returns a new set with the values of both. It does not change either one. */
    union(other: Set<T>): Set<T>;
    /** Returns a new set with only the values that are in both. */
    intersection(other: Set<T>): Set<T>;
    /** Returns a new set with the values of this one that are not in the other. */
    difference(other: Set<T>): Set<T>;
    /** Tells whether all the values of this set are also in the other. */
    isSubsetOf(other: Set<T>): boolean;
}

/** A sequence that hands out one value at a time, and can be walked only once. `[...it]` turns it into an array. */
interface IterableIterator<T> {
    /** Advances one step and returns `{ value, done }`. After the last value, `done` is `true`. */
    next(): IteratorResult<T>;
    /** Returns an array with the values that are left, and uses up the sequence. */
    toArray(): T[];
}

/** What `next()` of an iterator returns. */
interface IteratorResult<T> {
    /** The value of this step. When `done` is `true`, it is usually `undefined`. */
    value: T;
    /** Whether the sequence has ended. */
    done: boolean;
}

/** A block of raw bytes. To read or write it, use a `Uint8Array` or a `DataView` over it. */
interface ArrayBuffer {
    /** How many bytes the block has. */
    readonly byteLength: number;
    /** Returns a new block with a copy of the bytes from `start` up to `end`, without including `end`. */
    slice(start: number, end?: number): ArrayBuffer;
}

/** A list of bytes, of fixed length. Each item goes from 0 to 255, and a larger number keeps only its lowest 8 bits: 256 becomes 0. */
interface Uint8Array {
    /** How many bytes it has. The length does not change after it is created, and there is no `push`. */
    readonly length: number;
    /** The block of memory under the bytes. It can be larger than this array, when the array came from `subarray`. */
    readonly buffer: ArrayBuffer;
    /** The size in bytes, equal to `length` here. */
    readonly byteLength: number;
    /** Where this array starts inside `buffer`. Pass it along when you create a `DataView` over the same bytes. */
    readonly byteOffset: number;
    /** Returns the byte at `index`; a negative index counts from the end. Outside the array it returns `undefined`. */
    at(index: number): number | undefined;
    /** Copies all the bytes of `source` into this array, from `offset` on. When they do not fit, it throws a RangeError. */
    set(source: Uint8Array | number[], offset?: number): void;
    /** Returns a copy of the bytes from `start` up to `end`, without including `end`. Changing the copy does not touch the original. */
    slice(start?: number, end?: number): Uint8Array;
    /** Returns a view of the same bytes, without copying. Writing to it changes the original; for a copy, use `slice`. */
    subarray(start?: number, end?: number): Uint8Array;
    /** Writes `value` in all the bytes, or from `start` up to `end`. It changes the array and returns the array itself. */
    fill(value: number, start?: number, end?: number): Uint8Array;
    /** Copies the bytes from `start` up to `end` to the position `target` of the same array, even when the two parts overlap. The length stays the same. */
    copyWithin(target: number, start: number, end?: number): Uint8Array;
    /** Returns the index of the first byte equal to `byte` from `start` on, or -1 when there is none. */
    indexOf(byte: number, start?: number): number;
    /** Tells whether the array has that byte. */
    includes(byte: number, start?: number): boolean;
    /** Returns a text with the bytes in decimal, with `separator` between them (a comma by default). */
    join(separator?: string): string;
    /** Returns a new `Uint8Array` with the result for each byte. The results also become bytes; for text or larger numbers, use `Array.from`. */
    map(callback: (value: number, index: number) => number): Uint8Array;
    /** Returns a new `Uint8Array` with only the bytes for which the function returns true. */
    filter(predicate: (value: number, index: number) => boolean): Uint8Array;
    /** Goes through the bytes from left to right, accumulating a value, and returns it. */
    reduce<U>(callback: (total: U, value: number, index: number) => U, initial: U): U;
    /** Calls the function for each byte and returns nothing. */
    forEach(callback: (value: number, index: number) => void): void;
    /** Returns the index of the first byte for which the function returns true, or -1 when there is none. */
    findIndex(predicate: (value: number, index: number) => boolean): number;
    /** Tells whether the function returns true for at least one byte. */
    some(predicate: (value: number, index: number) => boolean): boolean;
    /** Tells whether the function returns true for all the bytes. With no bytes the answer is `true`. */
    every(predicate: (value: number, index: number) => boolean): boolean;
    /** Reverses the order of the bytes in the array itself and returns it. */
    reverse(): Uint8Array;
    /** Walks through the pairs of index and byte. */
    entries(): IterableIterator<[number, number]>;
}

/** Reads and writes numbers of several sizes in a block of bytes. Without `littleEndian`, the most significant byte comes first (big-endian), the order of the network. */
interface DataView {
    /** The block of memory that this view reads and writes. */
    readonly buffer: ArrayBuffer;
    /** How many bytes the view reaches. */
    readonly byteLength: number;
    /** Where the view starts inside `buffer`. */
    readonly byteOffset: number;
    /** Reads the byte at `offset` as a signed integer (-128 to 127). Past the end it throws a RangeError. */
    getInt8(offset: number): number;
    /** Reads the byte at `offset` as an unsigned integer (0 to 255). Past the end it throws a RangeError. */
    getUint8(offset: number): number;
    /** Reads the 2 bytes at `offset` as a signed integer (-32768 to 32767). It is big-endian unless `littleEndian` is `true`, and past the end it throws a RangeError. */
    getInt16(offset: number, littleEndian?: boolean): number;
    /** Reads the 2 bytes at `offset` as an unsigned integer (0 to 65535). It is big-endian unless `littleEndian` is `true`, and past the end it throws a RangeError. */
    getUint16(offset: number, littleEndian?: boolean): number;
    /** Reads the 4 bytes at `offset` as a signed integer. It is big-endian unless `littleEndian` is `true`, and past the end it throws a RangeError. */
    getInt32(offset: number, littleEndian?: boolean): number;
    /** Reads the 4 bytes at `offset` as an unsigned integer. It is big-endian unless `littleEndian` is `true`, and past the end it throws a RangeError. */
    getUint32(offset: number, littleEndian?: boolean): number;
    /** Reads the 4 bytes at `offset` as a 32-bit floating-point number. It is big-endian unless `littleEndian` is `true`. */
    getFloat32(offset: number, littleEndian?: boolean): number;
    /** Reads the 8 bytes at `offset` as a 64-bit floating-point number, the format of a JavaScript number. It is big-endian unless `littleEndian` is `true`. */
    getFloat64(offset: number, littleEndian?: boolean): number;
    /** Reads the 8 bytes at `offset` as a signed integer. It returns a `bigint`, which cannot be mixed with a number in arithmetic. */
    getBigInt64(offset: number, littleEndian?: boolean): bigint;
    /** Reads the 8 bytes at `offset` as an unsigned integer. It returns a `bigint`, which cannot be mixed with a number in arithmetic. */
    getBigUint64(offset: number, littleEndian?: boolean): bigint;
    /** Writes `value` in the byte at `offset`. Only the lowest 8 bits are kept. */
    setInt8(offset: number, value: number): void;
    /** Writes `value` in the byte at `offset`. Only the lowest 8 bits are kept. */
    setUint8(offset: number, value: number): void;
    /** Writes `value` in 2 bytes at `offset`, big-endian unless `littleEndian` is `true`. Only the lowest 16 bits are kept. */
    setInt16(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes `value` in 2 bytes at `offset`, big-endian unless `littleEndian` is `true`. Only the lowest 16 bits are kept. */
    setUint16(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes `value` in 4 bytes at `offset`, big-endian unless `littleEndian` is `true`. Only the lowest 32 bits are kept. */
    setInt32(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes `value` in 4 bytes at `offset`, big-endian unless `littleEndian` is `true`. Only the lowest 32 bits are kept. */
    setUint32(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes `value` in 4 bytes at `offset` as 32-bit floating point, which rounds it to about 7 digits. It is big-endian unless `littleEndian` is `true`. */
    setFloat32(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes `value` in 8 bytes at `offset` as 64-bit floating point, without losing anything. It is big-endian unless `littleEndian` is `true`. */
    setFloat64(offset: number, value: number, littleEndian?: boolean): void;
    /** Writes a signed `bigint` in 8 bytes at `offset`. A plain number throws a TypeError; convert it with `BigInt(n)`. */
    setBigInt64(offset: number, value: bigint, littleEndian?: boolean): void;
    /** Writes an unsigned `bigint` in 8 bytes at `offset`. A plain number throws a TypeError; convert it with `BigInt(n)`. */
    setBigUint64(offset: number, value: bigint, littleEndian?: boolean): void;
}

/** An error, to be thrown with `throw` and caught with `catch`. */
interface Error {
    /** The kind of error, such as `"Error"` or `"TypeError"`. */
    name: string;
    /** The text passed when the error was created. */
    message: string;
    /** The chain of calls up to the point of the error, as text. The format changes from one engine to another. */
    stack?: string;
    /** The original error, when this one was created with `new Error(message, { cause })`. */
    cause?: unknown;
    /** Returns the name and the message together: `"Error: the message"`. */
    toString(): string;
}

/** A value that will be ready later. Inside an `async` function, `await` waits for it. */
interface Promise<T> {
    /** Calls the function with the value when it is ready, always after the current code finishes. It returns a new promise with the result of the function. */
    then<U>(callback: (value: T) => U | Promise<U>): Promise<U>;
    /** Calls the function when the promise fails. It returns a new promise, which succeeds with what the function returns. */
    catch<U>(callback: (error: any) => U | Promise<U>): Promise<T | U>;
    /** Calls the function at the end, whether it succeeded or failed. The value or the error passes through unchanged. */
    finally(callback: () => void): Promise<T>;
}

interface Math {
    /** The number pi, about 3.14159. In radians, half a turn is `Math.PI`. */
    readonly PI: number;
    /** The base of natural logarithms, about 2.71828. */
    readonly E: number;
    /** The square root of 2, about 1.41421. */
    readonly SQRT2: number;
    /** Returns the number without its sign. */
    abs(x: number): number;
    /** Returns 1 for a positive number, -1 for a negative one and 0 for zero. */
    sign(x: number): number;
    /** Rounds down, toward the smaller integer: `Math.floor(-1.5)` is -2. */
    floor(x: number): number;
    /** Rounds up, toward the larger integer: `Math.ceil(1.2)` is 2. */
    ceil(x: number): number;
    /** Rounds to the nearest integer. A half goes up, so `Math.round(-2.5)` is -2. */
    round(x: number): number;
    /** Drops the decimal part: `Math.trunc(-1.5)` is -1, while `floor` gives -2. */
    trunc(x: number): number;
    /** Returns the largest of the numbers. With no numbers it returns `-Infinity`; for an array, use `Math.max(...list)`. */
    max(...values: number[]): number;
    /** Returns the smallest of the numbers. With no numbers it returns `Infinity`; for an array, use `Math.min(...list)`. */
    min(...values: number[]): number;
    /** Returns `base` raised to `exponent`. The `**` operator does the same. */
    pow(base: number, exponent: number): number;
    /** Returns the square root. For a negative number it returns `NaN`. */
    sqrt(x: number): number;
    /** Returns the cube root, which also exists for negative numbers. */
    cbrt(x: number): number;
    /** Returns the square root of the sum of the squares: the length of a vector. `Math.hypot(3, 4)` is 5. */
    hypot(...values: number[]): number;
    /** Returns the sine of an angle in radians. For degrees, multiply by `Math.PI / 180` first. */
    sin(radians: number): number;
    /** Returns the cosine of an angle in radians. For degrees, multiply by `Math.PI / 180` first. */
    cos(radians: number): number;
    /** Returns the tangent of an angle in radians. For degrees, multiply by `Math.PI / 180` first. */
    tan(radians: number): number;
    /** Returns the angle, in radians, whose sine is `x`. Outside -1 to 1 it returns `NaN`. */
    asin(x: number): number;
    /** Returns the angle, in radians, whose cosine is `x`. Outside -1 to 1 it returns `NaN`. */
    acos(x: number): number;
    /** Returns the angle, in radians, whose tangent is `x`. For the angle of a point, use `atan2`, which knows the quadrant. */
    atan(x: number): number;
    /** Returns the angle of the point (x, y), from -PI to PI. `y` comes first. */
    atan2(y: number, x: number): number;
    /** Returns `Math.E` raised to `x`. */
    exp(x: number): number;
    /** Returns the natural logarithm, in base `Math.E`. For base 10, use `log10`. */
    log(x: number): number;
    /** Returns the logarithm in base 2: `Math.log2(8)` is 3. */
    log2(x: number): number;
    /** Returns the logarithm in base 10: `Math.log10(1000)` is 3. */
    log10(x: number): number;
    /** Returns a random number from 0 up to 1, without including 1. For an integer from 0 to n-1, use `Math.floor(Math.random() * n)`. */
    random(): number;
    /** Multiplies as 32-bit integers and keeps only the lowest 32 bits, with sign. It is useful in hashes, where `*` would lose bits. */
    imul(a: number, b: number): number;
    /** Returns how many zero bits come before the first 1, in 32 bits: `Math.clz32(1)` is 31. */
    clz32(x: number): number;
    /** Rounds to the nearest number that fits in 32-bit floating point. */
    fround(x: number): number;
}
/** Mathematical functions and constants. */
declare var Math: Math;

interface JSON {
    /** Turns JSON text into a value. Invalid text throws a SyntaxError. */
    parse(text: string): any;
    /** Turns a value into JSON text; `space` indents it. Properties that are `undefined` or functions disappear, and `NaN` becomes `null`. */
    stringify(value: any, replacer?: any, space?: number | string): string;
}
/** Converts between values and JSON text. */
declare var JSON: JSON;

interface NumberConstructor {
    /** The gap between 1 and the next number that can be represented. It helps to compare results with decimals. */
    readonly EPSILON: number;
    /** The largest integer up to which none is lost: 9007199254740991, or 2^53 - 1. */
    readonly MAX_SAFE_INTEGER: number;
    /** The smallest integer down to which none is lost: -9007199254740991. */
    readonly MIN_SAFE_INTEGER: number;
    /** The largest number there is, about 1.8e308. Above it comes `Infinity`. */
    readonly MAX_VALUE: number;
    /** The smallest number greater than zero, about 5e-324. It is not the most negative one, which is `-Number.MAX_VALUE`. */
    readonly MIN_VALUE: number;
    /** The value `Infinity`, greater than any number. */
    readonly POSITIVE_INFINITY: number;
    /** The value `-Infinity`, smaller than any number. */
    readonly NEGATIVE_INFINITY: number;
    /** The result of a calculation that is not a number. `NaN === NaN` is `false`; to test for it, use `Number.isNaN`. */
    readonly NaN: number;
    /** Tells whether the value is a number other than `NaN` and the infinities. It does not convert text: `"5"` gives `false`. */
    isFinite(value: unknown): boolean;
    /** Tells whether the value is a number without a decimal part. `5.0` counts as an integer. */
    isInteger(value: unknown): boolean;
    /** Tells whether the value is `NaN`, without converting text to a number first. */
    isNaN(value: unknown): boolean;
    /** Tells whether the value is an integer between `MIN_SAFE_INTEGER` and `MAX_SAFE_INTEGER`, where none is lost. */
    isSafeInteger(value: unknown): boolean;
    /** Reads a number at the start of the text and ignores the rest: `"3.5px"` gives 3.5. Without a number at the start it returns `NaN`. */
    parseFloat(text: string): number;
    /** Reads an integer at the start of the text, in base `radix`, and ignores the rest: `"12px"` gives 12. Without a number at the start it returns `NaN`. */
    parseInt(text: string, radix?: number): number;
}
/** Constants and checks for numbers. `Number(text)` converts the whole text, or gives `NaN`; an empty text gives 0. */
declare var Number: NumberConstructor;

interface StringConstructor {
    /** Returns the text formed by these UTF-16 units. An emoji needs two of them; with its code point, use `fromCodePoint`. */
    fromCharCode(...codes: number[]): string;
    /** Returns the text formed by these code points, emoji included. A number that is not a code point throws a RangeError. */
    fromCodePoint(...codePoints: number[]): string;
}
/** Creates text from codes. `String(value)` converts any value to text. */
declare var String: StringConstructor;

interface ArrayConstructor {
    /** Tells whether the value is an array. `typeof` does not help here: it gives `"object"`. */
    isArray(value: any): boolean;
    /** Creates an array from a text, a `Set`, a `Map` or anything that can be walked through, passing each item through `callback`. `Array.from({ length: 3 }, (_, i) => i)` gives `[0, 1, 2]`. */
    from<T>(source: Iterable<T>, callback?: (value: T, index: number) => any): T[];
    /** Creates an array with these items. `Array.of(3)` gives `[3]`, while `new Array(3)` creates three empty positions. */
    of<T>(...items: T[]): T[];
}
/** Creates and recognizes arrays. */
declare var Array: ArrayConstructor;

interface ObjectConstructor {
    /** Returns the names of the object's own properties. Names that are whole numbers come first, in ascending order. */
    keys(object: object): string[];
    /** Returns the values of the object's own properties, in the same order as `keys`. */
    values<T>(object: Record<string, T>): T[];
    /** Returns the pairs `[name, value]` of the object, in the same order as `keys`. For a `Map`, use `map.entries()`. */
    entries<T>(object: Record<string, T>): [string, T][];
    /** Copies the properties of the others into `target` and returns it. It changes `target`; inner objects are shared, not copied. */
    assign<T>(target: T, ...sources: object[]): T;
    /** Prevents changes to the object and returns the object itself. Inner objects can still change. */
    freeze<T>(object: T): T;
    /** Creates an object from pairs `[name, value]`, such as those of a `Map`. It is the opposite of `entries`. */
    fromEntries<T>(entries: Iterable<[string, T]>): Record<string, T>;
    /** Tells whether the property belongs to the object itself. The `in` operator also counts inherited ones, such as `toString`. */
    hasOwn(object: object, key: string): boolean;
    /** Tells whether the two are the same value. It differs from `===` in two cases: `NaN` is equal to `NaN`, and 0 is different from -0. */
    is(a: any, b: any): boolean;
}
/** Functions that list, copy and protect the properties of an object. */
declare var Object: ObjectConstructor;

interface Uint8ArrayConstructor {
    /** Creates a `Uint8Array` with a copy of the numbers, passing each one through `callback`. Characters that are not digits become 0; for text, go through `charCodeAt`. */
    from(source: Iterable<number>, callback?: (value: number, index: number) => number): Uint8Array;
    /** Creates a `Uint8Array` with these bytes. */
    of(...bytes: number[]): Uint8Array;
}
/** Creates lists of bytes. `new Uint8Array(4)` has four zeros, and `new Uint8Array([4])` has a single byte, 4. */
declare var Uint8Array: Uint8ArrayConstructor;

interface PromiseConstructor {
    /** Returns a promise that already succeeded with this value. */
    resolve<T>(value: T): Promise<T>;
    /** Returns a promise that already failed with this error. */
    reject(reason: any): Promise<never>;
    /** Waits for all of them and gives the values in the order of the list. If one fails, the result fails right away. */
    all<T>(promises: Iterable<Promise<T>>): Promise<T[]>;
    /** Waits for all of them and never fails. Each result has `status`, and `value` or `reason`. */
    allSettled<T>(promises: Iterable<Promise<T>>): Promise<any[]>;
    /** Follows the first one to finish, whether it succeeds or fails. */
    race<T>(promises: Iterable<Promise<T>>): Promise<T>;
    /** Follows the first one to succeed. It fails only when all of them fail. */
    any<T>(promises: Iterable<Promise<T>>): Promise<T>;
}
/** Creates and combines promises. */
declare var Promise: PromiseConstructor;

interface Console {
    /** Shows the values in the test output, separated by spaces. It returns nothing. */
    log(...values: any[]): void;
    /** Shows the values, the same as `log`. */
    info(...values: any[]): void;
    /** Shows the values marked as a warning. */
    warn(...values: any[]): void;
    /** Shows the values marked as an error. It does not stop the code; `throw` does. */
    error(...values: any[]): void;
    /** Shows the values, the same as `log`. */
    debug(...values: any[]): void;
}
/** Shows values while the code runs. */
declare var console: Console;
