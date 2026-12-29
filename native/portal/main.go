// Portail local de la partie. Seuls les fichiers de l'export et la socket
// du jeu sur la boucle locale sont accessibles depuis le tunnel.
package main

import (
	"fmt"
	"log"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

func serve(dir string, target *url.URL) http.Handler {
	types := map[string]string{"index.html": "text/html; charset=utf-8", "index.wasm": "application/wasm", "index.pck": "application/octet-stream", "index.js": "text/javascript", "index.audio.position.worklet.js": "text/javascript", "index.audio.worklet.js": "text/javascript", "index.icon.png": "image/png", "index.png": "image/png", "index.apple-touch-icon.png": "image/png", "cover.png": "image/png", "browser.js": "text/javascript"}
	proxy := &httputil.ReverseProxy{Rewrite: func(p *httputil.ProxyRequest) {
		p.SetURL(target)
		p.Out.Host = target.Host
		// Le serveur Godot n'a besoin que des en-têtes WebSocket.
		h := p.Out.Header
		p.Out.Header = make(http.Header)
		for _, k := range []string{"Upgrade", "Connection", "Sec-WebSocket-Key", "Sec-WebSocket-Version", "Sec-WebSocket-Protocol"} {
			if v := h.Get(k); v != "" {
				p.Out.Header.Set(k, v)
			}
		}
	}}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" && r.Method != "HEAD" {
			http.Error(w, "Méthode refusée", 405)
			return
		}
		if r.URL.Path == "/partie" && strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
			if origin := r.Header.Get("Origin"); origin != "" && origin != "https://"+r.Host && origin != "http://"+r.Host {
				http.Error(w, "Origine refusée", 403)
				return
			}
			proxy.ServeHTTP(w, r)
			return
		}
		name := strings.TrimPrefix(r.URL.Path, "/")
		if name == "" {
			name = "index.html"
		}
		mime, ok := types[name]
		if !ok {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", mime)
		w.Header().Set("Referrer-Policy", "no-referrer")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("X-Frame-Options", "DENY")
		w.Header().Set("Cache-Control", "private, max-age=3600")
		if name == "index.html" {
			w.Header().Set("Cache-Control", "no-store")
		}
		if strings.HasSuffix(name, ".wasm") || strings.HasSuffix(name, ".pck") || strings.HasSuffix(name, ".js") {
			w.Header().Set("Content-Encoding", "gzip")
			name += ".gz"
		}
		http.ServeFile(w, r, filepath.Join(dir, name))
	})
}

func main() {
	if len(os.Args) != 4 {
		log.Fatal("portal PORT_JEU PORT_HTTP PID")
	}
	port, err := strconv.ParseUint(os.Args[1], 10, 16)
	if err != nil || port == 0 {
		log.Fatal("Port jeu invalide")
	}
	endpoint, err := strconv.ParseUint(os.Args[2], 10, 16)
	if err != nil || endpoint == 0 {
		log.Fatal("Port HTTP invalide")
	}
	pid, err := strconv.Atoi(os.Args[3])
	if err != nil || pid <= 0 {
		log.Fatal("PID invalide")
	}
	bin, err := os.Executable()
	if err != nil {
		log.Fatal(err)
	}
	target, _ := url.Parse(fmt.Sprintf("http://127.0.0.1:%d", port))
	l, err := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", endpoint))
	if err != nil {
		log.Fatal(err)
	}
	go watch(pid)
	s := http.Server{Handler: serve(filepath.Join(filepath.Dir(bin), "web"), target), ReadHeaderTimeout: 6 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 32768}
	log.Fatal(s.Serve(l))
}
