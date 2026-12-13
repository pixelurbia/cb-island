// Command pcb is the Proton Calendar to CalDAV bridge.
package main

import (
	"os"

	"github.com/pixelurbia/cb-island/bridge/internal/cli"
)

func main() {
	os.Exit(int(cli.Execute(os.Args[1:], os.Stdout, os.Stderr)))
}
