#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
dest=../builds/v0316/windows
mkdir -p "$dest"
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags '-s -w -H=windowsgui' -o "$dest/tunnel-watch.exe" net/tunnel_watch_windows.go
