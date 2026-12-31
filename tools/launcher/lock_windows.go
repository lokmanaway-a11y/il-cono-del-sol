package main

import (
	"os"
	"syscall"
	"unsafe"
)

func lock(name string) (*os.File, error) {
	p, e := syscall.UTF16PtrFromString(name)
	if e != nil {
		return nil, e
	}
	h, e := syscall.CreateFile(p, syscall.GENERIC_READ|syscall.GENERIC_WRITE, 0, nil, syscall.OPEN_ALWAYS, syscall.FILE_ATTRIBUTE_NORMAL, 0)
	if e != nil {
		return nil, e
	}
	return os.NewFile(uintptr(h), name), nil
}
func notify(text string) {
	title, _ := syscall.UTF16PtrFromString("Il Cono del Sol")
	msg, _ := syscall.UTF16PtrFromString(text)
	syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(msg)), uintptr(unsafe.Pointer(title)), 48)
}

const engine = "Il Cono del Sol.exe"
const pack = "Il Cono del Sol.pck"
const runner = "Accueil.exe"
