package main

// Interval é um trecho do dia em minutos desde a meia-noite, de Start até End (sem incluir o End).
type Interval struct {
	Start int
	End   int
}

// Duration devolve quantos minutos o intervalo tem.
func (i Interval) Duration() int {
	return i.End - i.Start
}

// Overlaps diz se os dois intervalos têm algum minuto em comum.
func (i Interval) Overlaps(other Interval) bool {
	return max(i.Start, other.Start) < min(i.End, other.End)
}
