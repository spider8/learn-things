## Reading is filling a bucket

A file can have 3 bytes or 30 gigabytes, and the data of a network connection arrives a little at a time, when it arrives. If each of those places had its own way of being read, every program would have to be written several times. Go solves this with an interface of a single method:

```go,ignore
type Reader interface {
	Read(p []byte) (n int, err error)
}
```

Whoever reads brings the bucket: a slice of bytes, as big as you like. `Read` writes into it and returns `n`, how many bytes it put there. That way the memory used is the bucket's, not the file's: a 32 KB bucket is enough to copy 30 GB. `strings.NewReader` turns a text into an `io.Reader`, which is handy for testing:

```go
r := strings.NewReader("one two")
b := make([]byte, 3)
for {
	n, err := r.Read(b)
	fmt.Printf("%d %q\n", n, b[:n])
	if err == io.EOF {
		break
	}
}
```

The text has 7 bytes and the bucket has 3, so there are three reads with data, the last one with just 1 byte. The fourth brings nothing and returns `io.EOF`, an error that means "it's over" (*end of file*). It isn't a failure: it's how `Read` says there is nothing left to read, and every reading loop ends with it.

```figure reader-buffer
`Read` fills the bucket with whatever is there, which may be less than fits.
```

Look at the part of the bucket that wasn't used. `Read` doesn't clean anything, and what was left from the previous read is still there. That's why what counts is always `b[:n]`, never the whole `b`. And an `n` smaller than the bucket doesn't mean it's over: over the network, it's common to get half now and half in a moment. When you need the bucket full, `io.ReadFull(r, b)` repeats `Read` until it is.

## The bytes before the error

The contract of `Read` has a detail that breaks a lot of code: it can return data and an error **in the same call**. A source is allowed to deliver the last bytes together with `io.EOF`, or the ones it managed to read before the network went down. If you look at the error first, you throw those bytes away:

```go
type hasty struct{ text string }

func (h *hasty) Read(p []byte) (int, error) {
	n := copy(p, h.text)
	h.text = h.text[n:]
	if h.text == "" {
		return n, io.EOF
	}
	return n, nil
}

r := &hasty{"one two"}
b := make([]byte, 4)
total := 0
for {
	n, err := r.Read(b)
	if err != nil {
		break
	}
	total += n
}
fmt.Println("counted", total, "of 7")
```

The second read brought 3 bytes together with `io.EOF`, and the `break` left before the sum. The right order is to use the `n` bytes and only then look at the error. Moving the line `total += n` above the `if` fixes the program, and it still works for sources that return `io.EOF` on its own.

What's left is telling the end from a failure. If the error is `io.EOF`, everything went well; any other has to go up to the caller. That's why the complete loop has two `if`s:

```go
func Count(r io.Reader) (int, error) {
	b := make([]byte, 4)
	total := 0
	for {
		n, err := r.Read(b)
		total += n
		if err == io.EOF {
			return total, nil
		}
		if err != nil {
			return total, err
		}
	}
}

fmt.Println(Count(strings.NewReader("one two")))
```

In practice, you rarely write this loop. `io.ReadAll(r)` reads everything into memory, `io.Copy(destination, r)` carries it from one side to the other with a 32 KB bucket, and both already deal with `io.EOF`. But this contract is what lies underneath them, and it shows up the day you implement a `Read` of your own.

## Line by line

A lot of text comes in lines, and the bucket doesn't respect lines: it cuts wherever it got full. Joining the pieces by hand is laborious, and `bufio.Scanner` does it for you. Each `Scan` moves to the next line and returns `false` when there are none left; `Text` gives you the current line, without the line break:

```go
text := "bread\ncoffee\n\nmilk"
s := bufio.NewScanner(strings.NewReader(text))
for s.Scan() {
	fmt.Printf("%q\n", s.Text())
}
if err := s.Err(); err != nil {
	fmt.Println("stopped halfway:", err)
}
```

`Scan` returns `false` in both cases, at the end and on failure, and the loop finishes the same way. What tells them apart is `s.Err()`, which returns `nil` when it was the end. Forgetting it is the most common mistake with `Scanner`: a file cut in half passes for a whole file.

It also has a limit. `Scanner` keeps the whole line in a bucket that grows up to 64 KB, and a line that doesn't fit there makes `Scan` stop with an error:

```go
s := bufio.NewScanner(strings.NewReader(strings.Repeat("a", 70_000)))
fmt.Println(s.Scan(), s.Err())
```

If your lines can be longer, `s.Buffer(nil, 1_000_000)` before the first `Scan` raises the limit. And `s.Split(bufio.ScanWords)` changes the unit: words instead of lines.

## Files

`os.Open` opens a file for reading and returns an `*os.File`, which is an `io.Reader`. Everything you've seen so far applies to it:

```go
os.WriteFile("list.txt", []byte("bread\ncoffee\n"), 0o644)

f, err := os.Open("list.txt")
if err != nil {
	fmt.Println(err)
	return
}
defer f.Close()

s := bufio.NewScanner(f)
for s.Scan() {
	fmt.Println("-", s.Text())
}
fmt.Println(s.Err())
```

`0o644` is the permissions of the new file: the owner reads and writes, everyone else only reads. `defer f.Close()` comes right after checking the error, and in that order: if opening failed, there is nothing to close. Each open file takes a place in a table of the system, which has a limit, and a server that forgets to close them can no longer open files after a few hours.

When the file doesn't exist, the error wraps `os.ErrNotExist`, and `errors.Is` recognizes it:

```go
_, err := os.Open("does-not-exist.txt")
fmt.Println(err)
fmt.Println(errors.Is(err, os.ErrNotExist))
```

For small files, `os.ReadFile` and `os.WriteFile` open, read or write everything and close in a single call. `os.WriteFile` erases what was there before, and so does `os.Create`, which opens for writing.

## Writing, and what gets left on the way

The other side is `io.Writer`, which you've already seen in interfaces: `Write(p []byte) (n int, err error)`. Its contract is simpler, because there is no such thing as half a write without an error: if `n` is less than `len(p)`, `err` can't be `nil`. `fmt.Fprintf` formats straight into any `Writer`.

Each `Write` to a file is a request to the operating system, which costs a lot more than copying a few bytes in memory. If you write a thousand short lines, you make a thousand requests. `bufio.NewWriter` puts a 4 KB bucket in front: the writes fill the bucket, and only the full bucket goes to the file. What it charges for that is one more line at the end:

```go
f, err := os.Create("output.txt")
if err != nil {
	fmt.Println(err)
	return
}
defer f.Close()

w := bufio.NewWriter(f)
fmt.Fprintln(w, "first line")

before, _ := os.ReadFile("output.txt")
fmt.Println("before Flush:", len(before), "bytes")

if err := w.Flush(); err != nil {
	fmt.Println(err)
}
after, _ := os.ReadFile("output.txt")
fmt.Println("after Flush:", len(after), "bytes")
```

Without `Flush`, the last bucket never reaches the file, and nothing warns you: the file's `Close` doesn't know there is a `bufio.Writer` in front of it. The error of `Flush` counts too. That's where a full disk shows up, since the `Fprintln` calls before it only wrote to memory.

## Structs as JSON

To send a struct to another program, it has to become text in a format both of them know. The most common is **JSON**, with pairs of key and value inside braces. The `encoding/json` package does the conversion, and `json.Marshal` returns the bytes:

```go
type Book struct {
	Title string
	Pages int
}

b, err := json.Marshal(Book{"Dune", 412})
fmt.Println(string(b), err)
```

Each field became a key with its name. But whoever reads the JSON usually expects another name, in lowercase and sometimes with `_`. You can't write the field in lowercase, because `encoding/json` is another package and only sees what is exported. The way out is the **tag**, that text after the type which the compiler keeps without using:

```figure json-fields
Change each field and see what `json.Marshal` writes.
```

The package reads the tags while the program runs, through a mechanism called *reflection*, which lets a program ask a value what its fields are. That's why the compiler is no help here: a tag with the wrong name compiles, and only shows up when the other side can't find the field. `go vet` catches the spelling mistakes, such as missing quotes.

The tag takes options after a comma. The most used is `omitempty`, which leaves the field out when it's empty, and the name `-` always leaves it out:

```go
type Account struct {
	Email    string `json:"email"`
	Name     string `json:"name,omitempty"`
	Password string `json:"-"`
}

b, _ := json.Marshal(Account{Email: "ana@example.com", Password: "secret"})
fmt.Println(string(b))
```

## JSON that comes from outside

On the way back, `json.Unmarshal` takes the bytes and a **pointer** to where it should store them. Without the `&`, it would only have a copy to fill in, so it returns an error. Before running it, predict what ends up in `Pages`:

```go
type Book struct {
	Title string `json:"title"`
	Pages int    `json:"pages"`
}

var b Book
err := json.Unmarshal([]byte(`{"title": "Dune", "publisher": "Ace"}`), &b)
fmt.Printf("%+v %v\n", b, err)

err = json.Unmarshal([]byte(`{"title": "Dune", "pages": "many"}`), &b)
fmt.Println(err)
```

The key `publisher`, which the struct doesn't have, was ignored. The key `pages`, which was missing, left the field with its zero value. Neither is an error, and that's on purpose: it lets an old program keep reading the JSON of a new one, which gained fields. What does give an error is malformed text or a value of another type, as in the second read.

The price is yours to pay: `encoding/json` checks the form, not the meaning. A book with zero pages may be a book that came without the field. After `Unmarshal`, check what your program requires before trusting the data. If you need to tell "it came as zero" from "it didn't come", use a pointer in the field, `*int`, which stays `nil` when the key is missing.

## Ask for a Reader, not a file

A function that takes the name of a file only works for files, and testing it means creating one. If it takes an `io.Reader`, it works for a file, a response from the network, a text in memory or the output of another program, and the test becomes one line:

```go
func Sum(r io.Reader) (int, error) {
	s := bufio.NewScanner(r)
	total := 0
	for s.Scan() {
		n, err := strconv.Atoi(s.Text())
		if err != nil {
			return 0, fmt.Errorf("summing: %w", err)
		}
		total += n
	}
	return total, s.Err()
}

fmt.Println(Sum(strings.NewReader("10\n20\n12")))
fmt.Println(Sum(strings.NewReader("10\ntwenty")))
```

The rule that comes out of this: whoever opens it closes it, and whoever processes it only asks for the method it uses. `main` opens the file, does `defer f.Close()` and passes `f` along. The function that does the math doesn't even know there is a file.
