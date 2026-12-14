package cache

import (
	"bytes"
	"errors"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/pixelurbia/cb-island/bridge/internal/store/seal"
)

// vaultDirs is a runtime directory (0700, as XDG_RUNTIME_DIR is), a state
// directory and a key-file sealer for the vault tests.
func vaultDirs(t *testing.T) (runtime, state string, s *seal.KeyFile) {
	t.Helper()
	runtime = filepath.Join(t.TempDir(), "run")
	if err := os.Mkdir(runtime, 0o700); err != nil {
		t.Fatal(err)
	}
	state = t.TempDir()
	return runtime, state, &seal.KeyFile{Path: filepath.Join(t.TempDir(), "secrets.key")}
}

func prepare(t *testing.T, runtime, state string, s Sealer, account string) string {
	t.Helper()
	path, err := Prepare(bg, runtime, state, s, account)
	if err != nil {
		t.Fatalf("Prepare: %v", err)
	}
	return path
}

func exists(path string) bool { _, err := os.Stat(path); return err == nil }

// A distinctive payload, to look for in files that must not hold it.
const marker = "Dentist-appointment-marker"

func markedRow(id string) Row {
	r := row(id, 1)
	r.Raw = []byte(`{"ID":"` + id + `","Note":"` + marker + `"}`)
	return r
}

func TestVaultKeepsOnlyASealedCopyOnDisk(t *testing.T) {
	runtime, state, s := vaultDirs(t)
	path := prepare(t, runtime, state, s, "acct-1")
	if !bytes.HasPrefix([]byte(path), []byte(runtime)) {
		t.Fatalf("working copy %s is not in the runtime directory %s", path, runtime)
	}
	c, err := Open(path, "acct-1")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := c.ReplaceCalendar(bg, "cal", "c1", []Row{markedRow("e1"), markedRow("e2")}, time.Unix(100, 0)); err != nil {
		t.Fatal(err)
	}
	if err := c.Persist(bg, runtime, state, s, "acct-1"); err != nil {
		t.Fatalf("Persist: %v", err)
	}
	_ = c.Close()

	entries, _ := os.ReadDir(state)
	for _, e := range entries {
		if e.Name() != SealedName {
			t.Errorf("state directory holds %s; want only %s", e.Name(), SealedName)
		}
		raw, _ := os.ReadFile(filepath.Join(state, e.Name()))
		if bytes.Contains(raw, []byte(marker)) || bytes.Contains(raw, []byte("SQLite format")) {
			t.Errorf("%s holds the cache in plaintext", e.Name())
		}
	}

	// A reboot empties the runtime directory: the cache comes back from the
	// sealed copy.
	if err := Remove(path); err != nil {
		t.Fatal(err)
	}
	again := prepare(t, runtime, state, s, "acct-1")
	c2 := openAt(t, again, "acct-1")
	if got := ids(t, c2, "cal"); len(got) != 2 {
		t.Fatalf("restored cache has %d events, want 2", len(got))
	}
}

func TestVaultMovesAnOlderPlaintextCacheIn(t *testing.T) {
	runtime, state, s := vaultDirs(t)
	old, err := Open(Path(state), "acct-1")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := old.ReplaceCalendar(bg, "cal", "c1", []Row{markedRow("e1")}, time.Unix(100, 0)); err != nil {
		t.Fatal(err)
	}
	_ = old.Close()

	path := prepare(t, runtime, state, s, "acct-1")
	for _, p := range []string{Path(state), Path(state) + "-wal", Path(state) + "-shm"} {
		if exists(p) {
			t.Errorf("plaintext %s survived the move", p)
		}
	}
	if !exists(SealedPath(state)) {
		t.Error("no sealed copy after the move")
	}
	c := openAt(t, path, "acct-1")
	if got := ids(t, c, "cal"); len(got) != 1 {
		t.Fatalf("moved cache has %d events, want 1", len(got))
	}
}

func TestVaultSetsAsideAnotherAccountsCache(t *testing.T) {
	runtime, state, s := vaultDirs(t)
	path := prepare(t, runtime, state, s, "acct-1")
	c, err := Open(path, "acct-1")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := c.ReplaceCalendar(bg, "cal", "c1", []Row{row("e1", 1)}, time.Unix(100, 0)); err != nil {
		t.Fatal(err)
	}
	if err := c.Persist(bg, runtime, state, s, "acct-1"); err != nil {
		t.Fatal(err)
	}
	_ = c.Close()
	_ = Remove(path)

	got := prepare(t, runtime, state, s, "acct-2")
	if exists(got) {
		t.Error("another account's cache was restored")
	}
	if !exists(SealedPath(state) + ".unreadable") {
		t.Error("the unreadable sealed copy was not set aside")
	}
}

func TestVaultReportsAMissingKey(t *testing.T) {
	runtime, state, s := vaultDirs(t)
	path := prepare(t, runtime, state, s, "acct-1")
	c, err := Open(path, "acct-1")
	if err != nil {
		t.Fatal(err)
	}
	if err := c.Persist(bg, runtime, state, s, "acct-1"); err != nil {
		t.Fatal(err)
	}
	_ = c.Close()
	_ = Remove(path)
	if err := os.Remove(s.Path); err != nil {
		t.Fatal(err)
	}
	if _, err := Prepare(bg, runtime, state, s, "acct-1"); !errors.Is(err, seal.ErrNoKey) {
		t.Fatalf("Prepare without the key = %v; want seal.ErrNoKey", err)
	}
	if !exists(SealedPath(state)) {
		t.Error("the sealed copy was set aside although only the key is missing")
	}
}

func TestVaultIsOffWithoutARuntimeDirectory(t *testing.T) {
	state := t.TempDir()
	s := &seal.KeyFile{Path: filepath.Join(t.TempDir(), "k")}
	for _, rt := range []string{"", ".", "relative"} {
		if got := prepare(t, rt, state, s, "acct-1"); got != Path(state) {
			t.Errorf("runtime %q: Prepare = %s; want %s", rt, got, Path(state))
		}
	}
	open := filepath.Join(t.TempDir(), "open")
	if err := os.Mkdir(open, 0o755); err != nil {
		t.Fatal(err)
	}
	if Vaulted(open, state) {
		t.Error("a runtime directory other users can read was used")
	}
}

func TestRemoveAllRemovesEveryCopy(t *testing.T) {
	runtime, state, s := vaultDirs(t)
	path := prepare(t, runtime, state, s, "acct-1")
	c, err := Open(path, "acct-1")
	if err != nil {
		t.Fatal(err)
	}
	if err := c.Persist(bg, runtime, state, s, "acct-1"); err != nil {
		t.Fatal(err)
	}
	_ = c.Close()
	if err := os.WriteFile(Path(state), []byte("old"), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := RemoveAll(runtime, state); err != nil {
		t.Fatal(err)
	}
	for _, p := range []string{path, SealedPath(state), Path(state)} {
		if exists(p) {
			t.Errorf("%s survived RemoveAll", p)
		}
	}
}

func TestVaultNamesTheWorkingCopyTheSameThroughALink(t *testing.T) {
	runtime, state, _ := vaultDirs(t)
	link := filepath.Join(t.TempDir(), "link")
	if err := os.Symlink(state, link); err != nil {
		t.Skip("no symlinks:", err)
	}
	if a, b := WorkPath(runtime, state), WorkPath(runtime, link); a != b {
		t.Fatalf("working copy through a link = %s; directly = %s", b, a)
	}
}
