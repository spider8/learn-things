package main

import (
	"fmt"
	"strings"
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

// Reads the message instead of the type: takes along whatever comes after the field.
func FailedField(err error) string {
	if err == nil {
		return ""
	}
	_, field, _ := strings.Cut(err.Error(), "empty field: ")
	return field
}
