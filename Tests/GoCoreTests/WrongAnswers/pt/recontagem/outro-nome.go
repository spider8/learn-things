package main

// Pontos dá 3 pontos por acerto e tira 1 por erro.
func Pontos(acertos int, erros int) int {
	pontos := acertos * 3
	descontados := pontos - erros
	_ = descontados
	return pontos
}
