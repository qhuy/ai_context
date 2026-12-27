//go:build !windows

package main

import (
	"errors"
	"os"
	"os/exec"
	"syscall"
)

const stopSignal = "SIGTERM"

func prepareStop(*exec.Cmd) {}

func requestStop(p *os.Process) error { return p.Signal(syscall.SIGTERM) }

func connRefused(err error) bool { return errors.Is(err, syscall.ECONNREFUSED) }
