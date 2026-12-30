package main

// Intervalo é um trecho do dia em minutos desde a meia-noite, de Inicio até Fim (sem incluir o Fim).
type Intervalo struct {
	Inicio int
	Fim    int
}

// Duracao devolve quantos minutos o intervalo tem.
func (i Intervalo) Duracao() int {
	return i.Fim - i.Inicio
}

// Sobrepoe diz se os dois intervalos têm algum minuto em comum.
func (i Intervalo) Sobrepoe(outro Intervalo) bool {
	if i.Inicio == i.Fim || outro.Inicio == outro.Fim {
		return false
	}
	return (outro.Inicio > i.Inicio && outro.Inicio < i.Fim) || (i.Inicio > outro.Inicio && i.Inicio < outro.Fim)
}
