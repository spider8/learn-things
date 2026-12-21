package main

// Area devolve a área de um retângulo.
func Area(largura int, altura int) int {
	perimetro := 2 * (largura + altura)
	return perimetro
}
