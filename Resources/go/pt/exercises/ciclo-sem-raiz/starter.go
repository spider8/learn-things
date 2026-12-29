package main

import (
	"fmt"
	"runtime"
	"weak"
)

type No struct{ outro *No }

// circulo liga dois objetos um ao outro.
func circulo() (*No, weak.Pointer[No]) {
	a, b := &No{}, &No{}
	a.outro, b.outro = b, a
	return a, weak.Make(b)
}

func main() {
	a, fraco := circulo()
	runtime.GC()
	fmt.Println(fraco.Value() != nil)
	runtime.KeepAlive(a)

	a = nil
	runtime.GC()
	fmt.Println(fraco.Value() != nil)
}
