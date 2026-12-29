package main

import (
	"strings"
	"testing"
)

func leia(t *testing.T, ficha string) (Livro, string) {
	t.Helper()
	l, err := LerLivro([]byte(ficha))
	if err == nil {
		return l, "nil"
	}
	return l, err.Error()
}

// Uma ficha completa
func TestCompleta(t *testing.T) {
	l, erro := leia(t, `{"titulo": "Duna", "num_paginas": 412}`)
	confira(t, "o erro", erro, "nil")
	confira(t, "o título", l.Titulo, "Duna")
	confira(t, "as páginas", l.Paginas, 412)
}

// Uma ficha sem as páginas e com uma chave a mais
func TestSemPaginas(t *testing.T) {
	l, erro := leia(t, `{"titulo": "Duna", "editora": "Aleph"}`)
	confira(t, "o erro", erro, "nil")
	confira(t, "o título", l.Titulo, "Duna")
	confira(t, "as páginas", l.Paginas, 0)
}

// Uma ficha sem título
func TestSemTitulo(t *testing.T) {
	_, erro := leia(t, `{"num_paginas": 412}`)
	confira(t, "o erro", erro, "livro sem título")
}

// Um valor do tipo errado
func TestTipoErrado(t *testing.T) {
	l, erro := leia(t, `{"titulo": "Duna", "num_paginas": "muitas"}`)
	confira(t, "devolveu um erro", erro != "nil", true)
	confira(t, "o livro", l, Livro{})
}

// Um JSON sem os dois-pontos
func TestDoisPontos(t *testing.T) {
	_, erro := leia(t, `{"titulo" "Duna"}`)
	confira(t, "o erro do encoding/json chegou: "+erro, strings.Contains(erro, "invalid character"), true)
}
