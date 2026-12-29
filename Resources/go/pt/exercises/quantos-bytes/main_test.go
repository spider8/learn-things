package main

import (
	"errors"
	"io"
	"strings"
	"testing"
)

// aosPoucos entrega um pedaço por leitura e, com o último, o erro dado.
type aosPoucos struct {
	pedacos []string
	fim     error
}

func (a *aosPoucos) Read(p []byte) (int, error) {
	if len(a.pedacos) == 0 {
		return 0, a.fim
	}
	n := copy(p, a.pedacos[0])
	a.pedacos[0] = a.pedacos[0][n:]
	if a.pedacos[0] == "" {
		a.pedacos = a.pedacos[1:]
	}
	if len(a.pedacos) == 0 {
		return n, a.fim
	}
	return n, nil
}

func texto(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// Um texto que cabe em poucas leituras
func TestTexto(t *testing.T) {
	n, err := Tamanho(strings.NewReader("um texto com vinte e oito be"))
	confira(t, "o tamanho", n, 28)
	confira(t, "o erro", texto(err), "nil")
}

// Uma fonte vazia
func TestVazia(t *testing.T) {
	n, err := Tamanho(strings.NewReader(""))
	confira(t, "o tamanho", n, 0)
	confira(t, "o erro", texto(err), "nil")
}

// Os últimos bytes chegam junto com o io.EOF
func TestJuntoComOFim(t *testing.T) {
	n, err := Tamanho(&aosPoucos{[]string{"abc", "de"}, io.EOF})
	confira(t, "o tamanho", n, 5)
	confira(t, "o erro", texto(err), "nil")
}

// A rede cai no meio
func TestFalha(t *testing.T) {
	n, err := Tamanho(&aosPoucos{[]string{"abc", "de"}, errors.New("a rede caiu")})
	confira(t, "o tamanho até a falha", n, 5)
	confira(t, "o erro", texto(err), "a rede caiu")
}
