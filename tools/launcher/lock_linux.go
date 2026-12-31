package main

import (
	"fmt"
	"os"
	"path/filepath"
	"syscall"
)

func lock(name string) (*os.File, error) {
	f, e := os.OpenFile(name, os.O_CREATE|os.O_RDWR, 0600)
	if e != nil {
		return nil, e
	}
	if e = syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); e != nil {
		f.Close()
		return nil, e
	}
	return f, nil
}
func notify(text string) { fmt.Fprintln(os.Stderr, text) }

const engine = "Il-Cono-del-Sol.x86_64"
const pack = "Il-Cono-del-Sol.pck"
const runner = "Accueil.x86_64"

func desktopDir(path string) (string, error) {
	dir := filepath.Dir(path)
	if filepath.Base(dir) == "Launcher-Linux" {
		if _, err := os.Stat(filepath.Join(dir, engine)); os.IsNotExist(err) {
			parent := filepath.Dir(dir)
			if f, err := os.Stat(filepath.Join(parent, engine)); err == nil && f.Mode().IsRegular() {
				if p, err := os.Stat(filepath.Join(parent, pack)); err == nil && p.Mode().IsRegular() {
					return parent, nil
				}
			}
		}
	}
	return dir, nil
}
