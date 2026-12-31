package main

import "fmt"

// FieldError diz qual campo do cadastro está vazio.
type FieldError struct {
	Field string
}

func (e FieldError) Error() string {
	return "campo vazio: " + e.Field
}

// SignUp confere o nome e depois o email.
func SignUp(name, email string) error {
	if name == "" {
		return fmt.Errorf("cadastro: %w", FieldError{Field: "nome"})
	}
	if email == "" {
		return fmt.Errorf("cadastro: %w", FieldError{Field: "email"})
	}
	return nil
}

// FailedField diz qual campo falhou, ou "" se o erro for outro.
func FailedField(err error) string {
	if field, ok := err.(FieldError); ok {
		return field.Field
	}
	return ""
}
