package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
)

type mock func(*http.Request) (*http.Response, error)

func (f mock) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }
func read(t *testing.T, path string) []byte {
	t.Helper()
	d, e := os.ReadFile(path)
	if e != nil {
		t.Fatal(e)
	}
	return d
}
func response(data []byte) *http.Response {
	return &http.Response{StatusCode: 200, Body: io.NopCloser(bytes.NewReader(data)), Header: make(http.Header)}
}
func TestCatalog(t *testing.T) {
	if _, e := verify(bootstrap, publicKey()); e != nil {
		t.Fatal(e)
	}
	var signed struct{ Body, Signature []byte }
	json.Unmarshal(bootstrap, &signed)
	signed.Body[6] ^= 1
	b, _ := json.Marshal(signed)
	if _, e := verify(b, publicKey()); e == nil {
		t.Fatal("modified manifest accepted")
	}
}
func TestBuild(t *testing.T) {
	assets := os.Getenv("ASSETS")
	builds := os.Getenv("BUILDS")
	if assets == "" || builds == "" {
		t.Skip("set BUILDS and ASSETS")
	}
	catalog := read(t, filepath.Join(assets, "stable.json"))
	m, e := verify(catalog, publicKey())
	if e != nil {
		t.Fatal(e)
	}
	pck := func(n int) []byte {
		return read(t, filepath.Join(builds, fmt.Sprintf("v03%d/linux/Il-Cono-del-Sol.pck", n)))
	}
	target := pck(m.Sequence)
	for n := 19; n < m.Sequence; n++ {
		var old []byte
		if n > 19 {
			old = pck(n)
		}
		a := m.Full
		if n > 19 {
			a = m.Deltas[digest(old)].File
		}
		data := read(t, filepath.Join(assets, a.Name))
		if digest(data) != a.Hash {
			t.Fatal("bad patch")
		}
		newPack, e := reconstruct(old, data, m)
		if e != nil || !bytes.Equal(newPack, target) {
			t.Fatal(n, e)
		}
		t.Log(a.Name, len(data), "bytes OK")
	}
	cache := t.TempDir()
	g := installation{cache: cache, pack: filepath.Join(cache, "game.pck"), key: publicKey(), emit: func(s status) {}}
	old := pck(m.Sequence - 1)
	if e = replace(g.pack, old); e != nil {
		t.Fatal(e)
	}
	a := m.Deltas[digest(old)].File
	blob := read(t, filepath.Join(assets, a.Name))
	mode := "offline"
	var downloaded int
	g.client = &http.Client{Transport: mock(func(r *http.Request) (*http.Response, error) {
		if mode == "offline" {
			return nil, errors.New("offline")
		}
		if r.URL.String() == channel {
			return response(catalog), nil
		}
		if !strings.HasSuffix(r.URL.Path, a.Name) {
			t.Fatal(r.URL.Path)
		}
		switch mode {
		case "bad":
			return response(make([]byte, len(blob))), nil
		case "cut":
			return response(blob[:len(blob)/2]), nil
		case "resume":
			start := len(blob) / 2
			if r.Header.Get("Range") != "bytes="+strconv.Itoa(start)+"-" {
				t.Fatal("missing range")
			}
			res := response(blob[start:])
			res.StatusCode = 206
			res.Header.Set("Content-Range", fmt.Sprintf("bytes %d-%d/%d", start, len(blob)-1, len(blob)))
			downloaded += len(blob) - start
			return res, nil
		default:
			t.Fatal("redundant download")
		}
		return nil, nil
	})}
	for _, mode = range []string{"offline", "bad", "cut"} {
		if _, e = g.update(context.Background()); e == nil || !bytes.Equal(read(t, g.pack), old) {
			t.Fatal(mode, e)
		}
	}
	mode = "resume"
	s, e := g.update(context.Background())
	if e != nil || s.State != "updated" || !bytes.Equal(read(t, g.pack), target) || downloaded == 0 {
		t.Fatal(e, s)
	}
	if saved, e := g.catalog(); e != nil || saved.Target != m.Target {
		t.Fatal("new version not available offline", e)
	}
	mode = "current"
	s, e = g.update(context.Background())
	if e != nil || s.State != "ready" {
		t.Fatal(e, s)
	}
	if e = g.restore(); e != nil || !bytes.Equal(read(t, g.pack), old) {
		t.Fatal("rollback", e)
	}
	if e = replace(g.path("precedent.pck"), []byte("corrupt")); e != nil {
		t.Fatal(e)
	}
	if g.restore() == nil {
		t.Fatal("invalid rollback accepted")
	}
}
