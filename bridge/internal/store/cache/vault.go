package cache

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"os"
	"path/filepath"

	"github.com/pixelurbia/cb-island/bridge/internal/atomicfile"
	"github.com/pixelurbia/cb-island/bridge/internal/filelock"
	"github.com/pixelurbia/cb-island/bridge/internal/store/seal"
)

// The vault keeps the cache encrypted at rest. The SQLite file the cache
// works on lives in the user's runtime directory (paths.Dirs.Runtime:
// $XDG_RUNTIME_DIR, which
// is in memory, private to the user and removed when they log out); the
// only copy on disk is <state>/cache.sealed: a consistent snapshot of that
// file sealed (AES-256-GCM) by the same sealer as the secrets, so on Linux
// with the key held by the desktop keyring. Prepare brings the working copy
// back from the sealed one; Persist seals the working copy again.
//
// Without a runtime directory (not a Linux desktop session) the vault is
// off and the cache stays where it always was, <state>/pcb.db.

// SealedName is the sealed cache file inside the state directory.
const SealedName = "cache.sealed"

// Sealer is what the vault seals with: the account's seal.Sealer.
type Sealer = seal.Sealer

// usableRuntime is runtime when it can hold the working copy: an absolute
// directory closed to other users; else "".
func usableRuntime(runtime string) string {
	if runtime == "" || runtime == "." || !filepath.IsAbs(runtime) {
		return ""
	}
	fi, err := os.Stat(runtime)
	if err != nil || !fi.IsDir() || fi.Mode().Perm()&0o077 != 0 {
		return ""
	}
	return runtime
}

// SealedPath is the sealed cache inside the state directory.
func SealedPath(stateDir string) string { return filepath.Join(stateDir, SealedName) }

// workDir is the directory in runtime holding stateDir's working copy, ""
// when the vault is off. It is named by a hash of the state directory, so
// each account (and each state root) gets its own.
func workDir(runtime, stateDir string) string {
	rt := usableRuntime(runtime)
	if rt == "" {
		return ""
	}
	abs, err := filepath.Abs(stateDir)
	if err != nil {
		return ""
	}
	// One name however the directory is reached (/home is a link to
	// /var/home on some systems): else the service and the CLI would each
	// work on a copy of their own.
	if real, err := filepath.EvalSymlinks(abs); err == nil {
		abs = real
	}
	h := sha256.Sum256([]byte(abs))
	return filepath.Join(rt, "pcb", hex.EncodeToString(h[:8]))
}

// WorkPath is the SQLite file the cache works on: in the runtime directory
// when the vault is on, else Path(stateDir).
func WorkPath(runtime, stateDir string) string {
	if d := workDir(runtime, stateDir); d != "" {
		return filepath.Join(d, "pcb.db")
	}
	return Path(stateDir)
}

// Vaulted reports whether the vault is on for stateDir.
func Vaulted(runtime, stateDir string) bool { return workDir(runtime, stateDir) != "" }

func vaultAAD(accountID string) []byte { return []byte("pcb-cache/v1/" + accountID) }

// Prepare makes the working copy ready and returns its path, for Open or
// OpenReadOnly. A working copy already there is used as it is (it is the
// newest). Else it is unsealed from cache.sealed; else a plaintext pcb.db
// of an older pcb is moved in, sealed, and its files removed. A sealed
// cache that does not open with this key and account (another account's,
// or damaged) is set aside: the cache starts empty and the next sync
// fills it. A key that is missing or locked is that error: the caller
// reports it as it does for the secrets.
func Prepare(ctx context.Context, runtime, stateDir string, s Sealer, accountID string) (string, error) {
	dir := workDir(runtime, stateDir)
	if dir == "" {
		return Path(stateDir), nil
	}
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return "", ioError(err)
	}
	if err := os.Chmod(filepath.Dir(dir), 0o700); err != nil {
		return "", ioError(err)
	}
	unlock, err := filelock.Lock(ctx, filepath.Join(dir, "vault.lock"))
	if err != nil {
		return "", fmt.Errorf("cache: %w", err)
	}
	defer unlock()
	work := filepath.Join(dir, "pcb.db")
	if fi, err := os.Stat(work); err == nil && fi.Size() > 0 {
		return work, nil
	}
	sealed, err := os.ReadFile(SealedPath(stateDir))
	switch {
	case err == nil:
		plain, oerr := s.Open(sealed, vaultAAD(accountID))
		if oerr != nil {
			if isCorruptSeal(oerr) {
				_ = os.Rename(SealedPath(stateDir), SealedPath(stateDir)+".unreadable")
				return work, nil
			}
			return "", oerr
		}
		if err := writePrivate(work, plain); err != nil {
			return "", ioError(err)
		}
		return work, nil
	case !errors.Is(err, os.ErrNotExist):
		return "", ioError(err)
	}
	// An older pcb's plaintext cache: fold its WAL into a copy here, seal
	// it, then remove the plaintext files.
	legacy := Path(stateDir)
	if fi, err := os.Stat(legacy); err != nil || fi.Size() == 0 {
		return work, nil
	}
	old, err := Open(legacy, accountID)
	if err != nil {
		return "", err
	}
	_ = Remove(work)
	_, err = old.db.ExecContext(ctx, `VACUUM INTO ?`, work)
	_ = old.Close()
	if err != nil {
		_ = Remove(work)
		return "", fmt.Errorf("cache: moving the cache into the vault: %w", err)
	}
	if err := os.Chmod(work, 0o600); err != nil {
		return "", ioError(err)
	}
	if err := sealFile(work, stateDir, s, accountID); err != nil {
		return "", err
	}
	if err := Remove(legacy); err != nil {
		return "", ioError(err)
	}
	return work, nil
}

// isCorruptSeal is a sealed file that will never open with this key and
// account (seal.ErrCorrupt), as opposed to a key that is missing or locked.
func isCorruptSeal(err error) bool { return errors.Is(err, seal.ErrCorrupt) }

// Persist seals a consistent snapshot of c into cache.sealed. It is a no-op
// when the vault is off.
func (c *Cache) Persist(ctx context.Context, runtime, stateDir string, s Sealer, accountID string) error {
	dir := workDir(runtime, stateDir)
	if dir == "" {
		return nil
	}
	f, err := os.CreateTemp(dir, ".snapshot-*")
	if err != nil {
		return ioError(err)
	}
	tmp := f.Name()
	_ = f.Close()
	_ = os.Remove(tmp) // VACUUM INTO wants a new file
	defer os.Remove(tmp)
	if _, err := c.db.ExecContext(ctx, `VACUUM INTO ?`, tmp); err != nil {
		return fmt.Errorf("cache: snapshot: %w", err)
	}
	return sealFile(tmp, stateDir, s, accountID)
}

func sealFile(path, stateDir string, s Sealer, accountID string) error {
	plain, err := os.ReadFile(path)
	if err != nil {
		return ioError(err)
	}
	sealed, err := s.Seal(plain, vaultAAD(accountID))
	if err != nil {
		return err
	}
	if err := atomicfile.Write(SealedPath(stateDir), sealed); err != nil {
		return ioError(err)
	}
	return nil
}

// RemoveAll removes the cache in every form: the working copy, the sealed
// copy and an older pcb's plaintext file.
func RemoveAll(runtime, stateDir string) error {
	var first error
	keep := func(err error) {
		if err != nil && first == nil {
			first = err
		}
	}
	if dir := workDir(runtime, stateDir); dir != "" {
		keep(Remove(filepath.Join(dir, "pcb.db")))
	}
	for _, p := range []string{SealedPath(stateDir), SealedPath(stateDir) + ".unreadable"} {
		if err := os.Remove(p); err != nil && !errors.Is(err, os.ErrNotExist) {
			keep(err)
		}
	}
	keep(Remove(Path(stateDir)))
	return first
}

func writePrivate(path string, data []byte) error {
	tmp := path + ".restore"
	if err := os.WriteFile(tmp, data, 0o600); err != nil {
		_ = os.Remove(tmp)
		return err
	}
	if err := os.Chmod(tmp, 0o600); err != nil {
		_ = os.Remove(tmp)
		return err
	}
	return os.Rename(tmp, path)
}
