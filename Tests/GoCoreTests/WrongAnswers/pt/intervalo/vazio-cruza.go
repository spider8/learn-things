package main

type Interval struct {
	Start int
	End   int
}

func (i Interval) Duration() int {
	return i.End - i.Start
}

// Compara só as pontas: um intervalo sem nenhum minuto, dentro do outro, conta como cruzamento.
func (i Interval) Overlaps(other Interval) bool {
	return i.Start < other.End && other.Start < i.End
}
