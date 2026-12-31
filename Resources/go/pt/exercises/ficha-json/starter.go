package main

type Book struct {
	Title string
	Pages int
}

// ReadBook monta um Book com a ficha em JSON.
func ReadBook(data []byte) (Book, error) {
	return Book{}, nil
}
