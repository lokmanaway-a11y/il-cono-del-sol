package main

import (
	"bytes"
	"compress/gzip"
	"context"
	"crypto/ed25519"
	"crypto/sha256"
	_ "embed"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

//go:embed public.hex
var pubHex string

//go:embed bootstrap.json
var bootstrap []byte

const repo = "lokmanaway-a11y/il-cono-del-sol"
const channel = "https://raw.githubusercontent.com/" + repo + "/launcher/stable.json"
const releases = "https://github.com/" + repo + "/releases/download/"
const limit = 512 << 20
const catalogLimit = 1 << 20

type asset struct {
	Name, Hash string
	Size       int64
}
type delta struct {
	Version string
	File    asset
}
type manifest struct {
	Sequence        int
	Version, Target string
	Size            int
	Full            asset
	Deltas          map[string]delta
}
type status struct {
	State, Version, Target, Previous, Info string
	Done, Total                            int64
	Rate                                   float64
}
type installation struct {
	pack, cache string
	client      *http.Client
	key         ed25519.PublicKey
	emit        func(status)
}

func digest(b []byte) string { return fmt.Sprintf("%x", sha256.Sum256(b)) }
func verify(raw []byte, key ed25519.PublicKey) (manifest, error) {
	var signed struct{ Body, Signature []byte }
	var m manifest
	if len(raw) > catalogLimit || json.Unmarshal(raw, &signed) != nil || len(key) != ed25519.PublicKeySize || !ed25519.Verify(key, signed.Body, signed.Signature) {
		return m, errors.New("signature non valide")
	}
	if json.Unmarshal(signed.Body, &m) != nil || m.Sequence < 25 || m.Size < 112 || m.Size > limit || m.Version != fmt.Sprintf("0.3.%d", m.Sequence) || len(m.Target) != 64 {
		return m, errors.New("catalogue non valide")
	}
	return m, nil
}
func (m manifest) version(hash string) string {
	if hash == m.Target {
		return m.Version
	}
	return m.Deltas[hash].Version
}
func (g *installation) path(name string) string { return filepath.Join(g.cache, name) }
func (g *installation) catalog() (manifest, error) {
	m, err := verify(bootstrap, g.key)
	if err != nil {
		return m, err
	}
	if saved, e := os.ReadFile(g.path("catalogue.json")); e == nil {
		if prev, e := verify(saved, g.key); e == nil && prev.Sequence > m.Sequence {
			m = prev
		}
	}
	return m, nil
}
func (g *installation) latest(ctx context.Context, known manifest) (manifest, error) {
	ctx, cancel := context.WithTimeout(ctx, 7*time.Second)
	defer cancel()
	req, e := http.NewRequestWithContext(ctx, "GET", channel, nil)
	if e != nil {
		return known, e
	}
	req.Header.Set("Cache-Control", "no-cache")
	res, e := g.client.Do(req)
	if e != nil {
		return known, e
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return known, errors.New(res.Status)
	}
	data, e := io.ReadAll(io.LimitReader(res.Body, catalogLimit+1))
	if e != nil {
		return known, e
	}
	m, e := verify(data, g.key)
	if e != nil {
		return known, e
	}
	if m.Sequence < known.Sequence || (m.Sequence == known.Sequence && m.Target != known.Target) {
		return known, errors.New("catalogue périmé")
	}
	if m.Sequence > known.Sequence {
		if e = replace(g.path("catalogue.json"), data); e != nil {
			return known, e
		}
	}
	return m, nil
}

// Temporary file on the same filesystem. The installed PCK is never truncated.
func replace(path string, b []byte) error {
	f, e := os.CreateTemp(filepath.Dir(path), ".kasumi-*")
	if e != nil {
		return e
	}
	name := f.Name()
	defer os.Remove(name)
	_, e = f.Write(b)
	if e == nil {
		e = f.Sync()
	}
	if err := f.Close(); e == nil {
		e = err
	}
	if e != nil {
		return e
	}
	return os.Rename(name, path)
}

func (g *installation) download(ctx context.Context, url string, a asset, s status) ([]byte, error) {
	if a.Size < 1 || a.Size > limit || len(a.Hash) != 64 || strings.ContainsAny(a.Name, "/\\?#") {
		return nil, errors.New("fichier invalide")
	}
	file := g.path(a.Hash + ".part")
	offset := int64(0)
	if stat, err := os.Lstat(file); err == nil {
		if !stat.Mode().IsRegular() {
			return nil, errors.New("cache non valide")
		}
		if stat.Size() <= a.Size {
			offset = stat.Size()
		}
	}
	s.Total = a.Size
	s.Done = offset
	s.State = "download"
	g.emit(s)
	if offset < a.Size {
		req, err := http.NewRequestWithContext(ctx, "GET", url, nil)
		if err != nil {
			return nil, err
		}
		req.Header.Set("Accept-Encoding", "identity")
		if offset > 0 {
			req.Header.Set("Range", fmt.Sprintf("bytes=%d-", offset))
		}
		res, err := g.client.Do(req)
		if err != nil {
			return nil, err
		}
		defer res.Body.Close()
		switch res.StatusCode {
		case http.StatusPartialContent:
			if res.Header.Get("Content-Range") != fmt.Sprintf("bytes %d-%d/%d", offset, a.Size-1, a.Size) {
				return nil, errors.New("plage non valide")
			}
		case http.StatusOK:
			offset = 0
		default:
			return nil, errors.New(res.Status)
		}
		flags := os.O_CREATE | os.O_WRONLY
		if offset == 0 {
			flags |= os.O_TRUNC
		} else {
			flags |= os.O_APPEND
		}
		f, err := os.OpenFile(file, flags, 0600)
		if err != nil {
			return nil, err
		}
		start := time.Now()
		last := start
		s.Done = offset
		buf := make([]byte, 64*1024)
		reader := io.LimitReader(res.Body, a.Size-offset+1)
		for {
			n, rerr := reader.Read(buf)
			if n > 0 {
				if s.Done+int64(n) > a.Size {
					f.Close()
					os.Remove(file)
					return nil, errors.New("taille inattendue")
				}
				if _, err = f.Write(buf[:n]); err != nil {
					f.Close()
					return nil, err
				}
				s.Done += int64(n)
				if time.Since(last) > 100*time.Millisecond || s.Done == a.Size {
					s.Rate = float64(s.Done-offset) / time.Since(start).Seconds()
					g.emit(s)
					last = time.Now()
				}
			}
			if rerr == io.EOF {
				break
			}
			if rerr != nil {
				f.Close()
				return nil, rerr
			}
		}
		if err = f.Close(); err != nil {
			return nil, err
		}
	}
	data, err := os.ReadFile(file)
	if err != nil {
		return nil, err
	}
	if int64(len(data)) != a.Size {
		return nil, io.ErrUnexpectedEOF
	}
	if digest(data) != a.Hash {
		os.Remove(file)
		return nil, errors.New("empreinte du téléchargement incorrecte")
	}
	return data, nil
}

// Only two operations are allowed. Copy from the old pack or read literal bytes.
// No instruction can name a file or execute a command.
func reconstruct(old, patch []byte, m manifest) ([]byte, error) {
	z, e := gzip.NewReader(bytes.NewReader(patch))
	if e != nil {
		return nil, e
	}
	defer z.Close()
	buf := make([]byte, m.Size)
	for pos := 0; pos < len(buf); {
		var op [2]uint32
		if err := binary.Read(z, binary.LittleEndian, &op); err != nil {
			return nil, err
		}
		from, n := int(op[0]), int(op[1])
		if n == 0 || n > len(buf)-pos {
			return nil, errors.New("taille de segment incorrecte")
		}
		if from == 0xffffffff {
			if _, err := io.ReadFull(z, buf[pos:pos+n]); err != nil {
				return nil, err
			}
		} else {
			if from > len(old)-n {
				return nil, errors.New("segment hors du pack")
			}
			copy(buf[pos:pos+n], old[from:from+n])
		}
		pos += n
	}
	if _, err := io.ReadFull(z, make([]byte, 1)); err != io.EOF || !bytes.HasPrefix(buf, []byte("GDPC")) || digest(buf) != m.Target {
		return nil, errors.New("pack reconstruit invalide")
	}
	return buf, nil
}
func (g *installation) previous(m manifest) string {
	b, e := os.ReadFile(g.path("precedent.pck"))
	if e != nil {
		return ""
	}
	return m.version(digest(b))
}
func (g *installation) restore() error {
	m, e := g.catalog()
	if e != nil {
		return e
	}
	data, e := os.ReadFile(g.path("precedent.pck"))
	if e != nil {
		return e
	}
	if m.version(digest(data)) == "" {
		return errors.New("sauvegarde invalide")
	}
	return replace(g.pack, data)
}
func (g *installation) update(ctx context.Context) (s status, err error) {
	s.State = "check"
	m, err := g.catalog()
	if err != nil {
		return s, err
	}
	old, err := os.ReadFile(g.pack)
	if err != nil && !os.IsNotExist(err) {
		return s, err
	}
	current := digest(old)
	s.Version = m.version(current)
	// Vérifier le point de restauration pendant la requête du catalogue.
	// Attendre sa lecture avant tout remplacement de la sauvegarde.
	previous := make(chan string, 1)
	go func(local manifest) { previous <- g.previous(local) }(m)
	g.emit(s)
	m, err = g.latest(ctx, m)
	s.Previous = <-previous
	if err != nil {
		return s, err
	}
	s.Version = m.version(current)
	s.Target = m.Version
	if current == m.Target {
		s.State = "ready"
		return s, nil
	}
	a := m.Full
	if change, ok := m.Deltas[current]; ok {
		a = change.File
	}
	patch, e := g.download(ctx, releases+"v"+m.Version+"/"+a.Name, a, s)
	if e != nil {
		return s, e
	}
	s.State = "verify"
	s.Total = a.Size
	s.Done = a.Size
	g.emit(s)
	target, e := reconstruct(old, patch, m)
	if e != nil {
		return s, e
	}
	if e = ctx.Err(); e != nil {
		return s, e
	}
	if len(old) > 0 {
		backup := "precedent.pck"
		if s.Version == "" {
			backup = "origine-" + current + ".pck"
		}
		if e = replace(g.path(backup), old); e != nil {
			return s, e
		}
		if s.Version != "" {
			s.Previous = s.Version
		}
	}
	if e = replace(g.pack, target); e != nil {
		return s, e
	}
	os.Remove(g.path(a.Hash + ".part"))
	s.State = "updated"
	s.Version = m.Version
	return s, nil
}

func publicKey() ed25519.PublicKey {
	b, err := hex.DecodeString(strings.TrimSpace(pubHex))
	if err != nil {
		panic(err)
	}
	return b
}
