package main

import (
	"context"
	"fmt"
	"time"
)

func main() {
	parent, cancelParent := context.WithCancel(context.Background())
	database, cancelDatabase := context.WithTimeout(parent, time.Hour)
	cache, cancelCache := context.WithCancel(parent)
	defer cancelCache()

	cancelDatabase()
	fmt.Println(parent.Err(), database.Err(), cache.Err())
	cancelParent()
	fmt.Println(parent.Err(), database.Err(), cache.Err())
}
