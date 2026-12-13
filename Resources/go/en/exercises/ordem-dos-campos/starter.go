package main

import (
	"fmt"
	"unsafe"
)

type Reading struct {
	Sensor  int8
	Value   int32
	Battery int8
}

type Tidy struct {
	Value   int32
	Sensor  int8
	Battery int8
}

func main() {
	fmt.Println(unsafe.Sizeof(Reading{}), unsafe.Sizeof(Tidy{}))
}
