// Package report is what is left of crash reporting in cb-island's bridge:
// the helpers that name a panic for the log. Nothing is kept on disk and
// nothing is ever sent anywhere.
package report

import (
	"bufio"
	"bytes"
	"fmt"
	"runtime"
	"strings"
)

// PanicSummary is a panic value's type and, for a runtime error, its
// message; any other value's text is withheld, since it may carry data.
func PanicSummary(v any) (typ, msg string) {
	typ, msg = fmt.Sprintf("%T", v), "removed"
	if re, ok := v.(runtime.Error); ok {
		msg = re.Error()
	}
	return typ, msg
}

// PanicSite is the last function of the bridge's own code in a stack taken
// by debug.Stack() in a recovering deferred call, "" when there is none.
func PanicSite(stack []byte) string {
	const own = "github.com/pixelurbia/cb-island/bridge/"
	site := ""
	sc := bufio.NewScanner(bytes.NewReader(stack))
	for sc.Scan() {
		line := sc.Text()
		if strings.HasPrefix(line, "panic(") || strings.HasPrefix(line, "runtime.gopanic") {
			site = "" // frames before the panic are the recovery's own
			continue
		}
		if strings.HasPrefix(line, own) {
			if i := strings.LastIndex(line, "("); i > 0 {
				line = line[:i]
			}
			site = line
		}
	}
	return site
}

// RecordError, RecordPanic and RecordRecovered keep nothing: there are no
// crash reports.
func RecordError(error)           {}
func RecordPanic(any, []byte)     {}
func RecordRecovered(any, []byte) {}
