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

// Só acerta quando o campo é a última coisa da mensagem.
func CampoComErro(err error) string {
	if err == nil || !strings.Contains(err.Error(), "campo vazio: ") {
		return ""
	}
	partes := strings.Split(err.Error(), ": ")
	return partes[len(partes)-1]
}
