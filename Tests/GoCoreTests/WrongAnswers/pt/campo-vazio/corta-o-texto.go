package main

import (
	"fmt"
	"strings"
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

// Lê a mensagem no lugar do tipo: leva junto o que vier depois do campo.
func FailedField(err error) string {
	if err == nil {
		return ""
	}
	_, field, _ := strings.Cut(err.Error(), "campo vazio: ")
	return field
}
