package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	_ "embed"
	"fmt"
	"io"
	"os"
	"path/filepath"
)

//go:embed runtime.zip
var runtimeZip []byte

func extract(file *zip.File, dir string) error {
	if !filepath.IsLocal(file.Name) {
		return fmt.Errorf("invalid path: %s", file.Name)
	}
	target := filepath.Join(dir, file.Name)
	if err := os.MkdirAll(filepath.Dir(target), 0700); err != nil {
		return err
	}
	src, err := file.Open()
	if err != nil {
		return err
	}
	defer src.Close()
	dst, err := os.OpenFile(target, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return err
	}
	_, err = io.Copy(dst, src)
	closeErr := dst.Close()
	if err != nil {
		return err
	}
	return closeErr
}

func prepare(base string) (string, error) {
	sum := sha256.Sum256(runtimeZip)
	dir := filepath.Join(base, fmt.Sprintf("player-%x", sum[:10]))
	exe := filepath.Join(dir, "Lychee.exe")
	if _, err := os.Stat(exe); err == nil {
		return exe, nil
	}
	archive, err := zip.NewReader(bytes.NewReader(runtimeZip), int64(len(runtimeZip)))
	if err != nil {
		return "", err
	}
	if err = os.MkdirAll(base, 0700); err != nil {
		return "", err
	}
	temp, err := os.MkdirTemp(base, "loading-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(temp)
	for _, file := range archive.File {
		if err = extract(file, temp); err != nil {
			return "", err
		}
	}
	if err = os.Rename(temp, dir); err != nil {
		if _, statErr := os.Stat(exe); statErr != nil {
			return "", err
		}
	}
	return exe, nil
}
