package main

import "testing"

// Os tamanhos como vêm
func TestExact(t *testing.T) {
	for text, want := range map[string]Size{"P": S, "M": M, "G": L, "GG": XL} {
		got, err := ParseSize(text)
		check(t, "ParseSize(\""+text+"\")", got, want)
		check(t, "o erro de ParseSize(\""+text+"\") é nil", err == nil, true)
	}
}

// Minúsculas e espaços
func TestNormalizes(t *testing.T) {
	got, err := ParseSize("  gg ")
	check(t, `ParseSize("  gg ")`, got, XL)
	check(t, `o erro de ParseSize("  gg ") é nil`, err == nil, true)
}

// Um tamanho que não existe
func TestUnknown(t *testing.T) {
	got, err := ParseSize("XG")
	check(t, `ParseSize("XG")`, got, Undefined)
	check(t, `o erro de ParseSize("XG") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), `tamanho desconhecido: "XG"`)
	}
}

// A mensagem traz o texto como veio
func TestOriginalMessage(t *testing.T) {
	_, err := ParseSize(" xg ")
	check(t, `o erro de ParseSize(" xg ") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), `tamanho desconhecido: " xg "`)
	}
}

// Texto vazio
func TestEmpty(t *testing.T) {
	_, err := ParseSize("")
	check(t, `o erro de ParseSize("") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), `tamanho desconhecido: ""`)
	}
}

// Um espaço no meio não é um espaço na ponta
func TestSpaceInTheMiddle(t *testing.T) {
	got, err := ParseSize("G G")
	check(t, `ParseSize("G G")`, got, Undefined)
	check(t, `o erro de ParseSize("G G") existe`, err != nil, true)
}
