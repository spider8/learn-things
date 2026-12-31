package main

import (
	"encoding/json"
	"errors"
)

type Book struct {
	Title string
	Pages int
}

func ReadBook(data []byte) (Book, error) {
	var b Book
	if err := json.Unmarshal(data, &b); err != nil {
		return Book{}, err
	}
	if b.Title == "" {
		return Book{}, errors.New("livro sem título")
	}
	return b, nil
}
