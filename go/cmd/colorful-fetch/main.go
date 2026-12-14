// Command colorful-fetch pre-downloads, SHA-256 verifies, and caches the prebuilt
// libcolorful shared library for build/CI/Docker workflows.
package main

import (
	"flag"
	"fmt"
	"os"

	colorful "github.com/prtmax/colorful/go"
)

func main() {
	version := flag.String("version", "", "Native release version (default: COLORFUL_NATIVE_VERSION or "+colorful.DefaultNativeVersion+")")
	variant := flag.String("variant", "", "ICC engine variant: moxcms, lcms2, or dual (default: COLORFUL_VARIANT or moxcms)")
	registry := flag.String("registry", "", "Release download registry base URL (default: COLORFUL_REGISTRY or GitHub Releases)")
	cacheDir := flag.String("cache-dir", "", "Local cache directory (default: COLORFUL_CACHE_DIR or OS cache dir)")
	flag.Parse()

	path, err := colorful.EnsureLibrary(*version, *variant, *registry, *cacheDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "colorful-fetch: %v\n", err)
		os.Exit(1)
	}
	fmt.Println(path)
}
