package main

type Intervalo struct {
	Inicio int
	Fim    int
}

func (i Intervalo) Duracao() int {
	return i.Fim - i.Inicio
}

// Compara só as pontas: um intervalo sem nenhum minuto, dentro do outro, conta como cruzamento.
func (i Intervalo) Sobrepoe(outro Intervalo) bool {
	return i.Inicio < outro.Fim && outro.Inicio < i.Fim
}
