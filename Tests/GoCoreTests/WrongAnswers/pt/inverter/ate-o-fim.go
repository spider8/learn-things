package main

// Troca até o fim: cada par é trocado duas vezes e tudo volta ao lugar.
func Inverter(v []int) {
	for i := 0; i < len(v); i++ {
		j := len(v) - 1 - i
		v[i], v[j] = v[j], v[i]
	}
}
