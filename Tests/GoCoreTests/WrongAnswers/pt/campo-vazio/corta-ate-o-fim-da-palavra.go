package main

import (
	"fmt"
	"strings"
	"unicode"
)

// ErroDeCampo diz qual campo do cadastro está vazio.
type ErroDeCampo struct {
	Campo string
}

func (e ErroDeCampo) Error() string {
	return "campo vazio: " + e.Campo
}

func Cadastrar(nome, email string) error {
	if nome == "" {
		return fmt.Errorf("cadastro: %w", ErroDeCampo{Campo: "nome"})
	}
	if email == "" {
		return fmt.Errorf("cadastro: %w", ErroDeCampo{Campo: "email"})
	}
	return nil
}

// Acha o campo em qualquer erro que tenha o mesmo texto.
func CampoComErro(err error) string {
	if err == nil {
		return ""
	}
	_, resto, achou := strings.Cut(err.Error(), "campo vazio: ")
	if !achou {
		return ""
	}
	return strings.FieldsFunc(resto, func(r rune) bool { return !unicode.IsLetter(r) })[0]
}
