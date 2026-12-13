package cli

import (
	"fmt"
	"runtime"

	"github.com/spf13/cobra"

	"github.com/pixelurbia/cb-island/bridge/internal/buildinfo"
)

type versionData struct {
	Version string `json:"version"`
	Commit  string `json:"commit"`
	Date    string `json:"date"`
	Go      string `json:"go"`
	OS      string `json:"os"`
	Arch    string `json:"arch"`
}

// newVersion is pcb version: offline (CI and the release run it to check
// the tag it prints).
func (a *app) newVersion() *cobra.Command {
	c := &cobra.Command{
		Use:   "version",
		Short: "Print the pcb version",
		Args:  NoArgs,
		RunE: func(cmd *cobra.Command, _ []string) error {
			d := versionData{
				Version: buildinfo.Version, Commit: buildinfo.Commit, Date: buildinfo.Date,
				Go: runtime.Version(), OS: runtime.GOOS, Arch: runtime.GOARCH,
			}
			text := fmt.Sprintf("pcb %s (commit %s, built %s)", buildinfo.Version, buildinfo.Commit, buildinfo.Date)
			return Finish(cmd, d, text, nil)
		},
	}
	return c
}
