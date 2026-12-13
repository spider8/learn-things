package main

// Intervalo é um trecho do dia em minutos desde a meia-noite, de Inicio até Fim (sem incluir o Fim).
type Intervalo struct {
	Inicio int
	Fim    int
}

// Duracao devolve quantos minutos o intervalo tem.
func (i Intervalo) Duracao() int {
	return 0
}

// Sobrepoe diz se os dois intervalos têm algum minuto em comum.
func (i Intervalo) Sobrepoe(outro Intervalo) bool {
	return false
}
