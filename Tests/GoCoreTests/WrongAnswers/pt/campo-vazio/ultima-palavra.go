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

// Só acerta quando o campo é a última coisa da mensagem.
func FailedField(err error) string {
	if err == nil || !strings.Contains(err.Error(), "campo vazio: ") {
		return ""
	}
	parts := strings.Split(err.Error(), ": ")
	return parts[len(parts)-1]
}
