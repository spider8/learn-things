// Faça compilar: a segunda linha tenta criar uma variável que já existe.

package main

// Pontos dá 3 pontos por acerto e tira 1 por erro.
func Pontos(acertos int, erros int) int {
	pontos := acertos * 3
	pontos := pontos - erros
	return pontos
}
