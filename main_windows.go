package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"unsafe"
)

func launch() error {
	self, err := os.Executable()
	if err != nil {
		return err
	}
	cache, err := os.UserCacheDir()
	if err != nil {
		return err
	}
	exe, err := prepare(filepath.Join(cache, "lizhi", "Runtime"))
	if err != nil {
		return err
	}
	player := exec.Command(exe)
	player.Dir = filepath.Dir(exe)
	player.Env = append(os.Environ(), "LIZHI_LIBRARY_DIR="+filepath.Dir(self))
	return player.Start()
}
func main() {
	if err := launch(); err != nil {
		msg, _ := syscall.UTF16PtrFromString("播放器启动失败。\n" + err.Error())
		title, _ := syscall.UTF16PtrFromString("Lychee")
		syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(msg)), uintptr(unsafe.Pointer(title)), 16)
		os.Exit(1)
	}
}
