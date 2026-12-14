package service

import (
	"context"
	"errors"
	"time"

	"github.com/pixelurbia/cb-island/bridge/internal/store/cache"
	"github.com/pixelurbia/cb-island/bridge/internal/store/seal"
)

// The event cache is kept sealed at rest (cache.Prepare, cache.Persist): the
// working copy is in the runtime directory, and cache.sealed in the state
// directory is resealed after a pass that changed it, at least every
// vaultMaxAge while serving, and when the handle closes.

// vaultMaxAge bounds how long a change that does not move the counter (a
// calendar's name or cursor) waits to be sealed.
const vaultMaxAge = 15 * time.Minute

// vaultMark is the cache state last sealed.
type vaultMark struct {
	account string
	epoch   string
	seq     int64
	at      time.Time
}

// persistCache seals db now. A failure is logged and left for the next
// try: the working copy is intact, only the sealed copy is older.
func (l *Local) persistCache(ctx context.Context, db *cache.Cache, account string) {
	epoch, _ := db.Epoch(ctx)
	seq, _ := db.Seq(ctx)
	if err := db.Persist(ctx, l.o.Dirs.Runtime, l.o.Dirs.State, l.o.Sealer, account); err != nil {
		l.log().Warn("could not seal the event cache; will try again", "cause", err.Error())
		return
	}
	l.vmu.Lock()
	l.vault = vaultMark{account: account, epoch: epoch, seq: seq, at: l.o.Now()}
	l.vmu.Unlock()
}

// persistIfChanged seals db when it changed since it was last sealed, or
// when that was more than vaultMaxAge ago.
func (l *Local) persistIfChanged(ctx context.Context, db *cache.Cache, account string) {
	if !cache.Vaulted(l.o.Dirs.Runtime, l.o.Dirs.State) {
		return
	}
	epoch, err := db.Epoch(ctx)
	if err != nil {
		return
	}
	seq, err := db.Seq(ctx)
	if err != nil {
		return
	}
	l.vmu.Lock()
	m := l.vault
	l.vmu.Unlock()
	if m.account == account && m.epoch == epoch && m.seq == seq && l.o.Now().Sub(m.at) < vaultMaxAge {
		return
	}
	l.persistCache(ctx, db, account)
}

// vaultError is a cache.Prepare failure as the service reports it: a key
// that is missing or locked as for the secrets, anything else as the
// cache's.
func (l *Local) vaultError(err error) error {
	if errors.Is(err, seal.ErrNoKey) || errors.Is(err, seal.ErrLocked) || errors.Is(err, seal.ErrNoService) ||
		errors.Is(err, seal.ErrProtect) || errors.Is(err, seal.ErrKeyMode) {
		return storeError(err, l.keyFile())
	}
	return cacheError(err)
}
