package main

import (
	"encoding/json"
	"errors"
)

type Book struct {
	Title string `json:"title"`
	Pages int    `json:"page_count"`
}

func ReadBook(data []byte) (Book, error) {
	var b Book
	if err := json.Unmarshal(data, &b); err != nil {
		return Book{}, err
	}
	if b.Title == "" {
		return Book{}, errors.New("book without a title")
	}
	return b, nil
}
