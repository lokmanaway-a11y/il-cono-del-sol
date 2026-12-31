package main

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"syscall"
	"unsafe"
)

// Le lanceur du Bureau peut porter le même nom que le moteur. Ne jamais le
// réexécuter comme moteur ni lancer un homonyme rencontré dans un dossier.
const engineHash = "d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562"

func installed(dir string, self os.FileInfo) bool {
	if !filepath.IsAbs(dir) || strings.HasPrefix(dir, `\\`) {
		return false
	}
	p, err := os.Stat(filepath.Join(dir, pack))
	if err != nil || !p.Mode().IsRegular() {
		return false
	}
	f, err := os.Open(filepath.Join(dir, engine))
	if err != nil {
		return false
	}
	defer f.Close()
	info, err := f.Stat()
	if err != nil || !info.Mode().IsRegular() || os.SameFile(info, self) {
		return false
	}
	h := sha256.New()
	if _, err = io.Copy(h, f); err != nil {
		return false
	}
	return hex.EncodeToString(h.Sum(nil)) == engineHash
}

// Rafraîchir uniquement l’icône du fichier lancé, y compris si un
// exécutable précédent portait le même nom. Aucun effacement de cache.
func refreshDesktopIcon(path string) {
	name, err := syscall.UTF16PtrFromString(path)
	if err != nil {
		return
	}
	const updateItem = 0x00002000
	const pathW = 0x0005
	const flushNoWait = 0x2000
	syscall.NewLazyDLL("shell32.dll").NewProc("SHChangeNotify").Call(updateItem, pathW|flushNoWait, uintptr(unsafe.Pointer(name)), 0)
	runtime.KeepAlive(name)
}

func desktopDir(path string) (string, error) {
	refreshDesktopIcon(path)
	dir := filepath.Dir(path)
	self, err := os.Stat(path)
	if err != nil {
		return "", err
	}
	// La version dans le dossier du jeu reste autonome et portable.
	if strings.EqualFold(filepath.Base(path), "Launcher.exe") {
		if _, err := os.Stat(filepath.Join(dir, engine)); err == nil {
			if _, e := os.Stat(filepath.Join(dir, pack)); e == nil {
				return dir, nil
			}
		}
		if strings.EqualFold(filepath.Base(dir), "Launcher-Windows") && installed(filepath.Dir(dir), self) {
			return filepath.Dir(dir), nil
		}
	}
	if installed(dir, self) {
		return dir, nil
	}
	config, err := os.UserConfigDir()
	if err != nil {
		return "", err
	}
	memo := filepath.Join(config, "Il Cono del Sol", "installation.txt")
	if b, err := os.ReadFile(memo); err == nil && installed(string(b), self) {
		return string(b), nil
	}

	// Chercher uniquement les dossiers de distribution voisins. En cas de
	// doublon, laisser choisir le joueur au lieu de changer la mauvaise copie.
	selected := ""
	entries, _ := os.ReadDir(dir)
	for _, entry := range entries {
		name := strings.ToLower(entry.Name())
		if !entry.IsDir() || !(strings.HasPrefix(name, "il-cono-del-sol") || strings.HasPrefix(name, "il cono del sol")) {
			continue
		}
		candidate := filepath.Join(dir, entry.Name())
		if installed(candidate, self) {
			if selected != "" {
				selected = ""
				break
			}
			selected = candidate
		}
	}
	if selected == "" {
		if len(os.Args) > 1 {
			return "", errors.New("Ouvre le lanceur une fois par double-clic pour sélectionner le jeu.")
		}
		chosen, err := pickGame(dir)
		if err != nil || chosen == "" {
			return "", err
		}
		if !installed(chosen, self) {
			return "", errors.New("Sélectionne le fichier Il Cono del Sol.pck dans le dossier du jeu complet. Garde le lanceur sur le Bureau.")
		}
		selected = chosen
	}
	if os.MkdirAll(filepath.Dir(memo), 0700) == nil {
		_ = replace(memo, []byte(selected))
	}
	return selected, nil
}

// OPENFILENAMEW x64. La sélection porte sur les données, jamais sur
// une commande à exécuter. OFN_NOCHANGEDIR préserve le répertoire courant.
type openFileName struct {
	size                           uint32
	owner, instance                uintptr
	filter, customFilter           *uint16
	customMax, index               uint32
	file                           *uint16
	fileMax                        uint32
	fileTitle                      *uint16
	titleMax                       uint32
	initDir, title                 *uint16
	flags                          uint32
	offset, extension              uint16
	defExt                         *uint16
	data, hook, template, reserved uintptr
	reserved2, flagsEx             uint32
}

func pickGame(dir string) (string, error) {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	var file [32768]uint16
	filter := append(syscall.StringToUTF16("Données du jeu (Il Cono del Sol.pck)"), syscall.StringToUTF16(pack)...)
	filter = append(filter, 0)
	title, _ := syscall.UTF16PtrFromString("Il Cono del Sol – choisis le fichier .pck du jeu (une seule fois)")
	initial, _ := syscall.UTF16PtrFromString(dir)
	o := openFileName{filter: &filter[0], index: 1, file: &file[0], fileMax: uint32(len(file)), initDir: initial, title: title, flags: 0x80000 | 0x1000 | 0x800 | 0x8 | 0x4}
	o.size = uint32(unsafe.Sizeof(o))
	lib := syscall.NewLazyDLL("comdlg32.dll")
	ok, _, _ := lib.NewProc("GetOpenFileNameW").Call(uintptr(unsafe.Pointer(&o)))
	runtime.KeepAlive(&o)
	if ok == 0 {
		if code, _, _ := lib.NewProc("CommDlgExtendedError").Call(); code != 0 {
			return "", errors.New("Impossible d’ouvrir le sélecteur de dossier du jeu.")
		}
		return "", nil
	}
	name := syscall.UTF16ToString(file[:])
	if !strings.EqualFold(filepath.Base(name), pack) {
		return "", errors.New("Choisis le fichier Il Cono del Sol.pck.")
	}
	return filepath.Dir(name), nil
}
