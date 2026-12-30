package main

import (
	"fmt"
	"strings"
	"unicode"
)

// FieldError says which field of the sign-up is empty.
type FieldError struct {
	Field string
}

func (e FieldError) Error() string {
	return "empty field: " + e.Field
}

func SignUp(name, email string) error {
	if name == "" {
		return fmt.Errorf("sign-up: %w", FieldError{Field: "name"})
	}
	if email == "" {
		return fmt.Errorf("sign-up: %w", FieldError{Field: "email"})
	}
	return nil
}

// Finds the field in any error with the same text.
func FailedField(err error) string {
	if err == nil {
		return ""
	}
	_, rest, found := strings.Cut(err.Error(), "empty field: ")
	if !found {
		return ""
	}
	return strings.FieldsFunc(rest, func(r rune) bool { return !unicode.IsLetter(r) })[0]
}
