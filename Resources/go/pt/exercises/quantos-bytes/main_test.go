package main

import (
	"errors"
	"io"
	"runtime"
	"strings"
	"testing"
)

// bitByBit entrega um pedaço por leitura e, com o último, o erro dado.
type bitByBit struct {
	pieces []string
	end    error
}

func (b *bitByBit) Read(p []byte) (int, error) {
	if len(b.pieces) == 0 {
		return 0, b.end
	}
	n := copy(p, b.pieces[0])
	b.pieces[0] = b.pieces[0][n:]
	if b.pieces[0] == "" {
		b.pieces = b.pieces[1:]
	}
	if len(b.pieces) == 0 {
		return n, b.end
	}
	return n, nil
}

func text(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// Um texto que cabe em poucas leituras
func TestText(t *testing.T) {
	n, err := Size(strings.NewReader("um texto com vinte e oito be"))
	check(t, "o tamanho", n, 28)
	check(t, "o erro", text(err), "nil")
}

// Uma fonte vazia
func TestEmpty(t *testing.T) {
	n, err := Size(strings.NewReader(""))
	check(t, "o tamanho", n, 0)
	check(t, "o erro", text(err), "nil")
}

// Os últimos bytes chegam junto com o io.EOF
func TestTogetherWithTheEnd(t *testing.T) {
	n, err := Size(&bitByBit{[]string{"abc", "de"}, io.EOF})
	check(t, "o tamanho", n, 5)
	check(t, "o erro", text(err), "nil")
}

// A rede cai no meio
func TestFailure(t *testing.T) {
	n, err := Size(&bitByBit{[]string{"abc", "de"}, errors.New("a rede caiu")})
	check(t, "o tamanho até a falha", n, 5)
	check(t, "o erro", text(err), "a rede caiu")
}

// A rede cai numa leitura que não traz nenhum byte
func TestFailureWithoutBytes(t *testing.T) {
	n, err := Size(io.MultiReader(strings.NewReader("abc"), &bitByBit{end: errors.New("a rede caiu")}))
	check(t, "o tamanho até a falha", n, 3)
	check(t, "o erro que veio com 0 bytes", text(err), "a rede caiu")
}

// notesTheBucket passa a leitura adiante e guarda o tamanho do maior balde que recebeu.
type notesTheBucket struct {
	source  io.Reader
	largest int
}

func (b *notesTheBucket) Read(p []byte) (int, error) {
	b.largest = max(b.largest, len(p))
	return b.source.Read(p)
}

// Cada leitura usa um balde de 8 bytes
func TestBucket(t *testing.T) {
	source := &notesTheBucket{source: strings.NewReader(strings.Repeat("a", 1000))}
	n, _ := Size(source)
	check(t, "o tamanho", n, 1000)
	check(t, "o maior balde, em bytes", source.largest, 8)
}

// Um megabyte passa sem ser guardado
func TestKeepsNothing(t *testing.T) {
	source := strings.NewReader(strings.Repeat("a", 1<<20))
	var before, after runtime.MemStats
	runtime.ReadMemStats(&before)
	Size(source)
	runtime.ReadMemStats(&after)
	check(t, "a memória pedida ficou abaixo de meio megabyte", after.TotalAlloc-before.TotalAlloc < 1<<19, true)
}
