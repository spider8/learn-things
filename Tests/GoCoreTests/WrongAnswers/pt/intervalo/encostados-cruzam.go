package main

type Intervalo struct {
	Inicio int
	Fim    int
}

func (i Intervalo) Duracao() int {
	return i.Fim - i.Inicio
}

// Usa <=: um intervalo que termina quando o outro começa conta como cruzamento.
func (i Intervalo) Sobrepoe(outro Intervalo) bool {
	return i.Inicio <= outro.Fim && outro.Inicio <= i.Fim
}
