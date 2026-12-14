package service_test

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/pixelurbia/cb-island/bridge/internal/proton/protontest"
	"github.com/pixelurbia/cb-island/bridge/internal/service"
	"github.com/pixelurbia/cb-island/bridge/internal/store/cache"
)

// With a runtime directory, the cache works there and the state directory
// holds only its sealed copy; logout removes both.
func TestCacheIsSealedAtRest(t *testing.T) {
	t.Parallel()
	e := newEnv(t, protontest.Options{})
	e.dirs.Runtime = filepath.Join(t.TempDir(), "run")
	if err := os.Mkdir(e.dirs.Runtime, 0o700); err != nil {
		t.Fatal(err)
	}
	e.cfg.Proton.BaseURL = e.f.URL
	e.svc = e.open(t)
	cal := e.f.AddCalendar(e.f.Username, protontest.Calendar{Name: "Work"})
	e.f.AddEvent(cal, protontest.Event{UID: "a@x", Start: base, End: base + 60})
	e.signIn(t)
	e.sync(t, false)

	for _, name := range []string{"pcb.db", "pcb.db-wal", "pcb.db-shm"} {
		if _, err := os.Stat(filepath.Join(e.dirs.State, name)); err == nil {
			t.Errorf("%s is in the state directory: the cache is not sealed at rest", name)
		}
	}
	if _, err := os.Stat(cache.SealedPath(e.dirs.State)); err != nil {
		t.Fatalf("no sealed cache after a sync: %v", err)
	}
	work := cache.WorkPath(e.dirs.Runtime, e.dirs.State)
	if _, err := os.Stat(work); err != nil {
		t.Fatalf("no working copy in the runtime directory: %v", err)
	}

	// A reboot clears the runtime directory: the events come back from the
	// sealed copy, with no network call needed.
	if err := cache.Remove(work); err != nil {
		t.Fatal(err)
	}
	if evs := e.events(t, service.EventsRequest{Calendar: cal}); len(evs) != 1 {
		t.Fatalf("events after a reboot = %d; want 1", len(evs))
	}

	if _, err := e.svc.Logout(t.Context(), service.LogoutRequest{}); err != nil {
		t.Fatal(err)
	}
	for _, p := range []string{work, cache.SealedPath(e.dirs.State)} {
		if _, err := os.Stat(p); !os.IsNotExist(err) {
			t.Errorf("%s survived the logout: %v", p, err)
		}
	}
}
