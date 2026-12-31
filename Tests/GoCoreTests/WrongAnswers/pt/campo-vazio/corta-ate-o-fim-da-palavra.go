package main

import (
	"fmt"
	"strings"
	"unicode"
)

// FieldError diz qual campo do cadastro está vazio.
type FieldError struct {
	Field string
}

func (e FieldError) Error() string {
	return "campo vazio: " + e.Field
}

func SignUp(name, email string) error {
	if name == "" {
		return fmt.Errorf("cadastro: %w", FieldError{Field: "nome"})
	}
	if email == "" {
		return fmt.Errorf("cadastro: %w", FieldError{Field: "email"})
	}
	return nil
}

// Acha o campo em qualquer erro que tenha o mesmo texto.
func FailedField(err error) string {
	if err == nil {
		return ""
	}
	_, rest, found := strings.Cut(err.Error(), "campo vazio: ")
	if !found {
		return ""
	}
	return strings.FieldsFunc(rest, func(r rune) bool { return !unicode.IsLetter(r) })[0]
}
