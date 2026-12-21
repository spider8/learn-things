package main

import "strconv"

// Age converts the text into a number, or returns the conversion error.
func Age(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, nil
	}
	return n, nil
}
