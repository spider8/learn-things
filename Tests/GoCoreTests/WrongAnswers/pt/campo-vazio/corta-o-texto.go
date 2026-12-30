package main

import (
	"fmt"
	"strings"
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

// Lê a mensagem no lugar do tipo: leva junto o que vier depois do campo.
func CampoComErro(err error) string {
	if err == nil {
		return ""
	}
	_, campo, _ := strings.Cut(err.Error(), "campo vazio: ")
	return campo
}
