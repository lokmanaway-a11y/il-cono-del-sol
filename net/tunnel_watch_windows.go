// Keeps a handle to the game so its PID cannot be reused during crash cleanup.
package main

import (
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"unsafe"
)

func main() {
	if len(os.Args) != 3 {
		os.Exit(2)
	}
	pid, err := strconv.ParseUint(os.Args[1], 10, 32)
	if err != nil || pid == 0 {
		os.Exit(2)
	}
	parent, err := syscall.OpenProcess(syscall.SYNCHRONIZE, false, uint32(pid))
	if err != nil {
		os.Exit(3)
	}
	defer syscall.CloseHandle(parent)

	directory := os.Args[2]
	ready := filepath.Join(directory, "watch.ready")
	if err := os.WriteFile(ready, nil, 0600); err != nil {
		os.Exit(4)
	}
	if result, err := syscall.WaitForSingleObject(parent, syscall.INFINITE); err != nil || result != syscall.WAIT_OBJECT_0 {
		os.Exit(5)
	}
	stopTunnels(uint32(pid))
	for _, name := range []string{"watch.ready", "VIDE.yml", "tunnel.log"} {
		os.Remove(filepath.Join(directory, name))
	}
	os.Remove(directory)
}

func stopTunnels(parent uint32) {
	snapshot, err := syscall.CreateToolhelp32Snapshot(syscall.TH32CS_SNAPPROCESS, 0)
	if err != nil {
		return
	}
	defer syscall.CloseHandle(snapshot)
	var entry syscall.ProcessEntry32
	entry.Size = uint32(unsafe.Sizeof(entry))
	for err := syscall.Process32First(snapshot, &entry); err == nil; err = syscall.Process32Next(snapshot, &entry) {
		name := syscall.UTF16ToString(entry.ExeFile[:])
		if entry.ParentProcessID != parent || !strings.EqualFold(name, "cloudflared.exe") {
			continue
		}
		child, err := syscall.OpenProcess(syscall.PROCESS_TERMINATE|syscall.SYNCHRONIZE, false, entry.ProcessID)
		if err == nil {
			if syscall.TerminateProcess(child, 1) == nil {
				syscall.WaitForSingleObject(child, 2000)
			}
			syscall.CloseHandle(child)
		}
	}
}
