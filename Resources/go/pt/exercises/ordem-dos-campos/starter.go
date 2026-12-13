package main

import (
	"fmt"
	"unsafe"
)

type Leitura struct {
	Sensor  int8
	Valor   int32
	Bateria int8
}

type Arrumada struct {
	Valor   int32
	Sensor  int8
	Bateria int8
}

func main() {
	fmt.Println(unsafe.Sizeof(Leitura{}), unsafe.Sizeof(Arrumada{}))
}
