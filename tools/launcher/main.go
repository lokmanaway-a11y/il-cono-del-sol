package main

import (
	"context"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"time"
)

//go:embed display.pck
var display []byte

// Reuse the installed Godot runtime under a different basename for the launcher UI.
// On filesystems without hard links the temporary copy lives only during setup.
func prepareUI(dir string) error {
	binary := filepath.Join(dir, runner)
	if os.Link(engine, binary) != nil {
		data, e := os.ReadFile(engine)
		if e != nil {
			return e
		}
		if e = os.WriteFile(binary, data, 0700); e != nil {
			return e
		}
	}
	return os.WriteFile(filepath.Join(dir, "Accueil.pck"), display, 0600)
}
func (g *installation) launch(offline bool) error {
	b, e := os.ReadFile(g.pack)
	if e != nil {
		return e
	}
	m, e := g.catalog()
	if e != nil {
		return e
	}
	if m.version(digest(b)) == "" {
		return errors.New("Version inconnue. Vérifie la connexion et relance la mise à jour.")
	}
	args := []string{}
	if offline {
		args = []string{"--", "--hors-ligne"}
	}
	game := exec.Command("./"+engine, args...)
	game.Stdout = os.Stdout
	game.Stderr = os.Stderr
	if e = game.Start(); e != nil {
		return e
	}
	return game.Wait()
}
func (g *installation) session() (int, error) {
	dir, e := os.MkdirTemp(g.cache, "accueil-")
	if e != nil {
		return 0, e
	}
	defer os.RemoveAll(dir)
	if e = prepareUI(dir); e != nil {
		return 0, e
	}
	g.emit = func(s status) {
		data, _ := json.Marshal(s)
		if e := replace(filepath.Join(dir, "etat.json"), data); e != nil {
			log.Print(e)
		}
	}
	g.emit(status{State: "check"})
	ui := exec.Command(filepath.Join(dir, runner), "--audio-driver", "Dummy", "--", g.pack)
	ui.Dir = dir
	if e = ui.Start(); e != nil {
		return 0, e
	}
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan struct{})
	go func() {
		defer close(done)
		s, e := g.update(ctx)
		if e != nil {
			log.Print(e)
			s.State = "error"
			s.Info = "Vérification impossible. Réessaie ou joue hors ligne."
			if s.Target != "" {
				s.Info = "Mise à jour interrompue. Vérifie le réseau et l’espace disque."
			}
			if s.Version == "" {
				s.Info = "Fichiers à réparer. Vérifie la connexion et réessaie."
			}
		}
		g.emit(s)
	}()
	e = ui.Wait()
	cancel()
	<-done
	code := ui.ProcessState.ExitCode()
	if code == 0 || code >= 20 && code <= 23 {
		return code, nil
	}
	return code, e
}
func run() error {
	path, e := os.Executable()
	if e != nil {
		return e
	}
	dir, e := desktopDir(path)
	if e != nil || dir == "" {
		return e
	}
	if e = os.Chdir(dir); e != nil {
		return e
	}
	if _, e = os.Stat(engine); e != nil {
		return errors.New("Extrais le launcher dans le dossier du jeu, à côté de " + engine + ".")
	}
	cache := filepath.Join(dir, ".kasumi")
	if e = os.MkdirAll(cache, 0700); e != nil {
		return errors.New("Le dossier du jeu doit être accessible en écriture.")
	}
	guard, e := lock(filepath.Join(cache, "session.lock"))
	if e != nil {
		return errors.New("Jeu ou launcher déjà ouvert. Ferme-le avant de réessayer.")
	}
	defer guard.Close()
	g := installation{pack: filepath.Join(dir, pack), cache: cache, key: publicKey(), client: &http.Client{Timeout: 10 * time.Minute, CheckRedirect: func(req *http.Request, via []*http.Request) error {
		if req.URL.Scheme != "https" || len(via) > 6 {
			return errors.New("redirection refusée")
		}
		return nil
	}}}
	if len(os.Args) == 2 {
		switch os.Args[1] {
		case "--update-only":
			g.emit = func(s status) { json.NewEncoder(os.Stdout).Encode(s) }
			s, e := g.update(context.Background())
			if e == nil {
				g.emit(s)
			}
			return e
		case "--rollback":
			return g.restore()
		case "--offline":
			return g.launch(true)
		}
	}
	if f, e := os.OpenFile(g.path("launcher.log"), os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0600); e == nil {
		defer f.Close()
		log.SetOutput(f)
	}
	for {
		code, e := g.session()
		if e != nil {
			return fmt.Errorf("Ouverture du launcher impossible (%w). Lance le jeu directement pour jouer hors ligne.", e)
		}
		switch code {
		case 20:
			return g.launch(false)
		case 21:
			return g.launch(true)
		case 22:
			continue
		case 23:
			if e = g.restore(); e != nil {
				return e
			}
			return g.launch(true)
		default:
			return nil
		}
	}
}
func main() {
	if e := run(); e != nil {
		if len(os.Args) > 1 {
			fmt.Fprintln(os.Stderr, e)
		} else {
			notify(e.Error())
		}
		os.Exit(1)
	}
}
