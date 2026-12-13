// Faça compilar: a interface precisa de quem tem o método.

package main

// Interruptor é qualquer coisa que liga e desliga.
type Interruptor interface {
	Alternar()
}

// Lampada acende e apaga.
type Lampada struct {
	Acesa bool
}

// Alternar troca o estado da lâmpada.
func (l *Lampada) Alternar() {
	l.Acesa = !l.Acesa
}

// Ligar alterna o interruptor.
func Ligar(i Interruptor) {
	i.Alternar()
}

// NovaLigada devolve uma lâmpada já acesa.
func NovaLigada() Lampada {
	var l Lampada
	Ligar(l)
	return l
}
