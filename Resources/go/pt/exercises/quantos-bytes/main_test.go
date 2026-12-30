package main

import (
	"errors"
	"io"
	"runtime"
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

// A rede cai numa leitura que não traz nenhum byte
func TestFalhaSemBytes(t *testing.T) {
	n, err := Tamanho(io.MultiReader(strings.NewReader("abc"), &aosPoucos{fim: errors.New("a rede caiu")}))
	confira(t, "o tamanho até a falha", n, 3)
	confira(t, "o erro que veio com 0 bytes", texto(err), "a rede caiu")
}

// anotaOBalde passa a leitura adiante e guarda o tamanho do maior balde que recebeu.
type anotaOBalde struct {
	fonte io.Reader
	maior int
}

func (a *anotaOBalde) Read(p []byte) (int, error) {
	a.maior = max(a.maior, len(p))
	return a.fonte.Read(p)
}

// Cada leitura usa um balde de 8 bytes
func TestBalde(t *testing.T) {
	fonte := &anotaOBalde{fonte: strings.NewReader(strings.Repeat("a", 1000))}
	n, _ := Tamanho(fonte)
	confira(t, "o tamanho", n, 1000)
	confira(t, "o maior balde, em bytes", fonte.maior, 8)
}

// Um megabyte passa sem ser guardado
func TestSemGuardar(t *testing.T) {
	fonte := strings.NewReader(strings.Repeat("a", 1<<20))
	var antes, depois runtime.MemStats
	runtime.ReadMemStats(&antes)
	Tamanho(fonte)
	runtime.ReadMemStats(&depois)
	confira(t, "a memória pedida ficou abaixo de meio megabyte", depois.TotalAlloc-antes.TotalAlloc < 1<<19, true)
}
