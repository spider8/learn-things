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

// Only right when the field is the last thing in the message.
func FailedField(err error) string {
	if err == nil || !strings.Contains(err.Error(), "empty field: ") {
		return ""
	}
	parts := strings.Split(err.Error(), ": ")
	return parts[len(parts)-1]
}
