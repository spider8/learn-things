package main

import (
	"context"
	"fmt"
	"time"
)

func main() {
	pai, cancelarPai := context.WithCancel(context.Background())
	banco, cancelarBanco := context.WithTimeout(pai, time.Hour)
	cache, cancelarCache := context.WithCancel(pai)
	defer cancelarCache()

	cancelarBanco()
	fmt.Println(pai.Err(), banco.Err(), cache.Err())
	cancelarPai()
	fmt.Println(pai.Err(), banco.Err(), cache.Err())
}
