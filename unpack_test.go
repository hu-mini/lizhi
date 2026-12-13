package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestStartup(t *testing.T) {
	base := filepath.Join(t.TempDir(), "用户 音乐")
	exe, err := prepare(base)
	if err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"Lychee.exe", "ffmpeg.dll", "resources/app/main.js", "resources/app/player.html", "resources/app/package.json"} {
		if _, err = os.Stat(filepath.Join(filepath.Dir(exe), name)); err != nil {
			t.Fatal(err)
		}
	}
	again, err := prepare(base)
	if err != nil || again != exe {
		t.Fatal(err)
	}
}
