"use strict";
/*
 * The playground library: ParseError, Scanner and TokenStream.
 *
 * Written in TypeScript and compiled to JavaScript; runs inside the Web Worker, along with your
 * parser. The types here feed the editor's autocomplete.
 *
 * The central idea fits in one sentence: a cursor is just an index (pos) into the input, and all of
 * parsing comes down to LOOKING at what comes next without moving the index (peek, check) or
 * CONSUMING it, advancing the index (next, match, expect).
 */
/**
 * Parse error. It is the ONLY error that counts as "rejecting the input" in the tests; any other
 *   (TypeError, RangeError...) shows up as a parser bug.
 *
 * @example throw new ParseError('expected a digit', s.pos)
 */
class ParseError extends Error {
    /** Index in the text where the problem was found. */
    pos;
    /**
     *
     * @param message what went wrong
     * @param pos where it went wrong; if omitted, uses the position of the last cursor created
     */
    constructor(message, pos) {
        super(message);
        this.name = 'ParseError';
        this.pos = pos !== undefined ? pos : __cursorPos();
    }
}
/**
 * Cursor over the characters of a text.
 *
 * @example
 * const s = new Scanner('12:30');
 * s.peek();         // '1'  (only looks)
 * s.next();         // '1'  (consumes; pos becomes 1)
 * s.match(/[0-9]/); // '2'  (consumes if it matches)
 * s.expect(':');    // ':'  (consumes or throws ParseError)
 */
class Scanner {
    /** The full text being parsed. */
    src;
    /** Index of the next character to read. It can be read and also assigned, to go back. */
    pos = 0;
    /** @internal Identifies this cursor in the call tree. */
    __id;
    /** @param src the text to parse */
    constructor(src) {
        this.src = String(src);
        this.__id = __track(this); // the playground notes the cursor to draw the trace
    }
    /** Has it reached the end of the text? */
    eof() {
        return this.pos >= this.src.length;
    }
    /**
     * Peeks at a character WITHOUT consuming it.
     * Use it to choose between alternatives by the first character (in a switch).
     * @param k how many characters ahead (0 = the next one)
     * @returns the character, or '' (empty string) past the end of the text
     */
    peek(k = 0) {
        return this.src[this.pos + k] ?? '';
    }
    /**
     * Consumes and returns the next character, without checking which one it is.
     * Use it when an earlier check/peek has already guaranteed that the character will do.
     * @throws ParseError if already at the end of the text
     */
    next() {
        if (this.eof())
            this.error(__scPt() ? 'fim inesperado da entrada' : 'unexpected end of input');
        return this.src[this.pos++];
    }
    /**
     * Tests whether `p` matches at the current position, WITHOUT consuming.
     * Use it when ANOTHER function will consume: a loop `{ A }` condition and an alternative `A |
     * B` one. If nobody consumes afterwards, the cursor does not move.
     * @returns the text that would match, or null
     * @example while (s.check(/[0-9]/)) s.next();
     */
    check(p) {
        return this.#matchAt(p);
    }
    /**
     * If `p` matches at the current position, consumes and returns the matched text.
     * Use it for OPTIONAL parts that you consume yourself: `[ "x" ]` and separators `{ "," A }`. If
     * it does not match, returns null and touches nothing. Ideal for optional parts.
     * @example if (s.match('-')) negative = true;
     */
    match(p) {
        const m = this.#matchAt(p);
        if (m !== null)
            this.pos += m.length;
        return m;
    }
    /**
     * Like `match`, but mandatory: if `p` does not match, throws ParseError at the current
     *   position. Use it for every MANDATORY symbol of the grammar: the closing ")", the ":" of
     *   the time, the final ";".
     * @param what description for the error message, for example 'um dígito'
     * @returns the consumed text
     * @example const n = Number(s.expect(/[0-9]+/, 'um número'));
     */
    expect(p, what) {
        const m = this.match(p);
        if (m === null)
            this.error((__scPt() ? 'esperava ' : 'expected ') + (what ?? formatPattern(p)) + (__scPt() ? ', encontrou ' : ', got ') + describeChar(this.peek()));
        return m;
    }
    /** Skips spaces, tabs and line breaks. */
    skipWs() {
        while (!this.eof() && ' \t\n\r'.includes(this.peek()))
            this.pos++;
    }
    /**
     * Requires the text to be over.
     * @throws ParseError if any character is left
     */
    expectEnd() {
        if (!this.eof())
            this.error((__scPt() ? 'esperava fim da entrada, encontrou ' : 'expected end of input, got ') + describeChar(this.peek()));
    }
    /**
     * Throws a ParseError. Never returns.
     * @param msg the message
     * @param pos where (default: the current position)
     */
    error(msg, pos = this.pos) {
        throw new ParseError(msg, pos);
    }
    /** Matches `p` exactly at `pos` and returns the matched text, or null. */
    #matchAt(p) {
        if (typeof p === 'string') {
            return p !== '' && this.src.startsWith(p, this.pos) ? p : null;
        }
        if (!(p instanceof RegExp))
            throw new TypeError(__scPt() ? 'use uma string ou uma RegExp' : 'use a string or a RegExp');
        // The 'y' (sticky) flag makes the RegExp match EXACTLY at lastIndex, instead of searching
        // further ahead in the text as it normally would.
        const re = sticky(p);
        re.lastIndex = this.pos;
        const m = re.exec(this.src);
        return m ? m[0] : null;
    }
    /** @internal Start of the current passage, for the call tree. */
    __a() { return this.pos; }
    /** @internal End of the consumed passage, for the call tree. */
    __b() { return this.pos; }
}
/**
 * Cursor over a list of tokens (the output of your lexer). It is the same idea as Scanner,
 *   except that it compares by token type and value instead of characters.
 *
 * @example
 * const ts = new TokenStream(lex(src), src);
 * ts.match('op', '+');   // the token, if it is the + operator, or null
 * ts.expect('ident');    // any token of type 'ident', or ParseError
 */
class TokenStream {
    /** All the tokens. */
    tokens;
    /** The original text (optional), used to point at the end in messages. */
    src;
    /** Index of the next token. It can be assigned, to go back. */
    pos = 0;
    /** Position in the text that stands for the end of input. */
    eofPos;
    /** @internal */
    __id;
    /**
     *
     * @param tokens the list produced by the lexer
     * @param src the original text, so the end error points at the right position
     */
    constructor(tokens, src) {
        this.tokens = tokens || [];
        this.src = src;
        const last = this.tokens[this.tokens.length - 1];
        this.eofPos = src != null ? String(src).length : last ? last.end : 0;
        this.__id = __track(this);
    }
    /** Are the tokens used up? */
    eof() {
        return this.pos >= this.tokens.length;
    }
    /**
     * Peeks at a token WITHOUT consuming it.
     * @param k how many tokens ahead (0 = the next one)
     * @returns the token, or a `{ type: 'eof' }` token past the end
     */
    peek(k = 0) {
        return this.tokens[this.pos + k] ?? { type: 'eof', value: null, start: this.eofPos, end: this.eofPos };
    }
    /**
     * Consumes and returns the next token.
     * @throws ParseError if there are no more tokens
     */
    next() {
        if (this.eof())
            this.error(__scPt() ? 'fim inesperado da entrada' : 'unexpected end of input');
        return this.tokens[this.pos++];
    }
    /**
     * Is the next token of type `type` (and, if given, does it have the value `value`)? Does not
     *   consume. Use it when another function will consume, as in `if (ts.check('kw', 'if'))
     *   return ifStmt();`.
     * @returns the token, or null
     */
    check(type, value) {
        const t = this.peek();
        return t.type === type && (value === undefined || t.value === value) ? t : null;
    }
    /**
     * If the next token fits, consumes and returns it; otherwise returns null without touching
     *   anything. Use it for optional parts and separators.
     * @example while (ts.match('op', ',')) args.push(expr());
     */
    match(type, value) {
        const t = this.check(type, value);
        if (t)
            this.pos++;
        return t;
    }
    /**
     * Like `match`, but mandatory. Use it for every mandatory token of the grammar.
     * @throws ParseError at the start of the current token if it does not fit
     */
    expect(type, value) {
        const t = this.match(type, value);
        if (!t)
            this.error((__scPt() ? 'esperava ' : 'expected ') + (value !== undefined ? JSON.stringify(value) : type) + (__scPt() ? ', encontrou ' : ', got ') + describeToken(this.peek()));
        return t;
    }
    /**
     * Requires the tokens to be used up.
     * @throws ParseError if any token is left
     */
    expectEnd() {
        if (!this.eof())
            this.error((__scPt() ? 'esperava fim da entrada, encontrou ' : 'expected end of input, got ') + describeToken(this.peek()));
    }
    /**
     * Throws a ParseError. Never returns.
     * @param msg the message
     * @param at the token to point at (default: the current one) or a position in the text
     */
    error(msg, at = this.peek()) {
        const pos = typeof at === 'number' ? at : at && typeof at.start === 'number' ? at.start : this.__a();
        throw new ParseError(msg, pos);
    }
    /** @internal Start of the current passage, in the original text. */
    __a() {
        const t = this.tokens[this.pos];
        return t ? t.start : this.eofPos;
    }
    /** @internal End of the last consumed token, in the original text. */
    __b() {
        const t = this.tokens[this.pos - 1];
        return this.pos > 0 && t ? t.end : 0;
    }
}
/* ---------- helpers for the error messages ---------- */
/** @internal "Sticky" copies (y flag) of each RegExp, created only once. */
const stickyCache = new WeakMap();
/** @internal */
function sticky(p) {
    let re = stickyCache.get(p);
    if (!re) {
        re = new RegExp(p.source, p.flags.replace(/[gy]/g, '') + 'y');
        stickyCache.set(p, re);
    }
    return re;
}
/** @internal How a pattern appears in the message: "x" or /x/. */
function formatPattern(p) {
    return typeof p === 'string' ? JSON.stringify(p) : String(p);
}
function __scPt() {
    return typeof __LANG !== 'undefined' && __LANG === 'pt';
}
/** @internal How a character appears in the message. */
function describeChar(c) {
    return c === '' ? (__scPt() ? 'fim da entrada' : 'end of input') : JSON.stringify(c);
}
/** @internal How a token appears in the message. */
function describeToken(t) {
    return !t || t.type === 'eof' ? (__scPt() ? 'fim da entrada' : 'end of input') : t.type + ' ' + JSON.stringify(t.value);
}
