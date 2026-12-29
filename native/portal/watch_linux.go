package main

import (
	"os"
	"syscall"
	"time"
)

func watch(pid int) {
	for syscall.Kill(pid, 0) == nil {
		time.Sleep(time.Second)
	}
	os.Exit(0)
}
