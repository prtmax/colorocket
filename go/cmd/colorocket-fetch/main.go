// Command colorocket-fetch pre-downloads, SHA-256 verifies, and caches the prebuilt
// libcolorocket shared library for build/CI/Docker workflows.
package main

import (
	"flag"
	"fmt"
	"os"

	colorocket "github.com/prtmax/colorocket/go"
)

func main() {
	version := flag.String("version", "", "Native release version (default: COLOROCKET_NATIVE_VERSION or "+colorocket.DefaultNativeVersion+")")
	variant := flag.String("variant", "", "ICC engine variant: moxcms, lcms2, or dual (default: COLOROCKET_VARIANT or moxcms)")
	registry := flag.String("registry", "", "Release download registry base URL (default: COLOROCKET_REGISTRY or GitHub Releases)")
	cacheDir := flag.String("cache-dir", "", "Local cache directory (default: COLOROCKET_CACHE_DIR or OS cache dir)")
	flag.Parse()

	path, err := colorocket.EnsureLibrary(*version, *variant, *registry, *cacheDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "colorocket-fetch: %v\n", err)
		os.Exit(1)
	}
	fmt.Println(path)
}
