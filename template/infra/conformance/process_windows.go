package main

import (
	"errors"
	"os"
	"os/exec"
	"syscall"
)

// Windows has no SIGTERM: the request to stop that a process can handle is
// CTRL_BREAK, which reaches one process only when it leads its own group.
const stopSignal = "CTRL_BREAK"

const (
	ctrlBreakEvent = 1
	wsaConnRefused = syscall.Errno(10061)
)

var generateConsoleCtrlEvent = syscall.NewLazyDLL("kernel32.dll").NewProc("GenerateConsoleCtrlEvent")

func prepareStop(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: syscall.CREATE_NEW_PROCESS_GROUP}
}

func requestStop(p *os.Process) error {
	if ok, _, err := generateConsoleCtrlEvent.Call(ctrlBreakEvent, uintptr(p.Pid)); ok == 0 {
		return err
	}
	return nil
}

// connRefused: the refusal keeps its Winsock number, not ECONNREFUSED.
func connRefused(err error) bool {
	return errors.Is(err, wsaConnRefused) || errors.Is(err, syscall.ECONNREFUSED)
}
