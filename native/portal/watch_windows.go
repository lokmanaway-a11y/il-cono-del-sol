package main

import (
	"os"
	"syscall"
)

func watch(pid int) {
	h, e := syscall.OpenProcess(syscall.SYNCHRONIZE, false, uint32(pid))
	if e == nil {
		syscall.WaitForSingleObject(h, syscall.INFINITE)
		syscall.CloseHandle(h)
	}
	os.Exit(0)
}
