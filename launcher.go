//go:build windows

package main

import (
	"bytes"
	"embed"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"unsafe"
)

//go:embed src/Start-PC-Care.ps1 src/Policy.ps1 src/Windows.cs
var source embed.FS

var kernel = syscall.NewLazyDLL("kernel32.dll")
var user = syscall.NewLazyDLL("user32.dll")

func message(title, body string, flags uintptr) {
	// Replace embedded NULs from a child process before passing text to Win32.
	safe := bytes.ReplaceAll([]byte(body), []byte{0}, []byte("?"))
	caption, _ := syscall.UTF16PtrFromString(title)
	text, _ := syscall.UTF16PtrFromString(string(safe))
	user.NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(text)), uintptr(unsafe.Pointer(caption)), flags)
}

func run(smoke bool) error {
	buf := make([]uint16, 32768)
	n, _, e := kernel.NewProc("GetSystemWindowsDirectoryW").Call(uintptr(unsafe.Pointer(&buf[0])), uintptr(len(buf)))
	if n == 0 {
		return fmt.Errorf("could not locate Windows: %w", e)
	}
	if n >= uintptr(len(buf)) {
		return fmt.Errorf("Windows directory path is too long")
	}
	win := syscall.UTF16ToString(buf[:n])
	shell := filepath.Join(win, "System32", "WindowsPowerShell", "v1.0", "powershell.exe")
	dir, err := os.MkdirTemp("", "PC-Care-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)

	for _, name := range []string{"Start-PC-Care.ps1", "Policy.ps1", "Windows.cs"} {
		data, err := source.ReadFile("src/" + name)
		if err != nil {
			return err
		}
		if err = os.WriteFile(filepath.Join(dir, name), data, 0600); err != nil {
			return err
		}
	}
	args := []string{"-NoLogo", "-NoProfile", "-STA", "-File", filepath.Join(dir, "Start-PC-Care.ps1")}
	if smoke {
		args = append(args, "-SmokeTest")
	}
	cmd := exec.Command(shell, args...)
	cmd.Dir = dir
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: 0x08000000}
	output, err := cmd.CombinedOutput()
	if err != nil {
		result := bytes.TrimSpace(output)
		if len(result) > 5000 {
			result = result[:5000]
		}
		return fmt.Errorf("Windows PowerShell did not finish successfully (%v).\n\n%s", err, result)
	}
	return nil
}

func main() {
	smoke := len(os.Args) == 2 && os.Args[1] == "--smoke-test"
	if err := run(smoke); err != nil {
		message("PC Care could not start", err.Error(), 0x10)
		os.Exit(1)
	}
	if smoke {
		message("PC Care", "The Windows smoke test passed.", 0x40)
	}
}
