package main

type Intervalo struct {
	Inicio int
	Fim    int
}

func (i Intervalo) Duracao() int {
	return i.Fim - i.Inicio
}

// Só confere se o outro começa dentro deste: esquece o caso em que o outro começa antes.
func (i Intervalo) Sobrepoe(outro Intervalo) bool {
	return outro.Inicio >= i.Inicio && outro.Inicio < i.Fim
}
