package main

type Book struct {
	Title string
	Pages int
}

// ReadBook builds a Book from the card in JSON.
func ReadBook(data []byte) (Book, error) {
	return Book{}, nil
}
