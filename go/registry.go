package colorocket

import (
	"archive/tar"
	"archive/zip"
	"bufio"
	"bytes"
	"compress/gzip"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

// DefaultNativeVersion is the decoupled default prebuilt libcolorocket release version.
const DefaultNativeVersion = "2.0.3"

// DefaultRegistry is the default GitHub Releases download base URL for prebuilt libcolorocket archives.
const DefaultRegistry = "https://github.com/prtmax/colorocket/releases/download"

// DefaultVariant is the default ICC engine variant.
const DefaultVariant = "moxcms"

// ResolveVariant returns the effective ICC variant (explicit > COLOROCKET_VARIANT > DefaultVariant).
func ResolveVariant(variant string) (string, error) {
	v := strings.ToLower(strings.TrimSpace(variant))
	if v == "" {
		v = strings.ToLower(strings.TrimSpace(os.Getenv("COLOROCKET_VARIANT")))
	}
	if v == "" {
		v = DefaultVariant
	}
	if v != "moxcms" && v != "lcms2" && v != "dual" {
		return "", fmt.Errorf("invalid variant %q: expected moxcms, lcms2, or dual", v)
	}
	return v, nil
}

// ResolveVersion returns the effective native library version (explicit > COLOROCKET_NATIVE_VERSION > DefaultNativeVersion).
func ResolveVersion(version string) string {
	v := strings.TrimSpace(version)
	if v == "" {
		v = strings.TrimSpace(os.Getenv("COLOROCKET_NATIVE_VERSION"))
	}
	if v == "" {
		v = DefaultNativeVersion
	}
	return strings.TrimPrefix(v, "v")
}

// ResolveRegistry returns the effective release registry base URL (explicit > COLOROCKET_REGISTRY > DefaultRegistry).
func ResolveRegistry(registry string) string {
	base := strings.TrimSpace(registry)
	if base == "" {
		base = strings.TrimSpace(os.Getenv("COLOROCKET_REGISTRY"))
	}
	if base == "" {
		base = DefaultRegistry
	}
	return strings.TrimRight(base, "/")
}

// DefaultCacheDir returns the platform cache directory for downloaded libcolorocket binaries.
func DefaultCacheDir() (string, error) {
	if env := strings.TrimSpace(os.Getenv("COLOROCKET_CACHE_DIR")); env != "" {
		return env, nil
	}
	dir, err := os.UserCacheDir()
	if err != nil {
		return "", err
	}
	return filepath.Join(dir, "colorocket"), nil
}

func platformArchiveInfo() (plat, arch, ext, libName string) {
	switch runtime.GOOS {
	case "windows":
		plat, ext, libName = "windows", "zip", "colorocket.dll"
	case "darwin":
		plat, arch, ext, libName = "macos", "universal", "tar.gz", "libcolorocket.dylib"
		return
	default:
		plat, ext, libName = "linux", "tar.gz", "libcolorocket.so"
	}
	switch runtime.GOARCH {
	case "amd64":
		arch = "x86_64"
	case "arm64":
		arch = "aarch64"
	case "386":
		arch = "x86"
	case "arm":
		arch = "armv7"
	default:
		arch = runtime.GOARCH
	}
	return
}

// ArtifactName returns the prebuilt archive filename for the current host and given version/variant.
func ArtifactName(version, variant string) (string, error) {
	v, err := ResolveVariant(variant)
	if err != nil {
		return "", err
	}
	ver := ResolveVersion(version)
	plat, arch, ext, _ := platformArchiveInfo()
	return fmt.Sprintf("colorocket-v%s-%s-%s-%s.%s", ver, plat, arch, v, ext), nil
}

// ArtifactURL returns the full download URL for the current host archive.
func ArtifactURL(version, variant, registry string) (string, error) {
	name, err := ArtifactName(version, variant)
	if err != nil {
		return "", err
	}
	ver := ResolveVersion(version)
	return fmt.Sprintf("%s/v%s/%s", ResolveRegistry(registry), ver, name), nil
}

// EnsureLibrary downloads (if not cached), SHA-256 verifies, and caches the prebuilt shared library.
func EnsureLibrary(version, variant, registry, cacheDir string) (string, error) {
	ver := ResolveVersion(version)
	resolvedVariant, err := ResolveVariant(variant)
	if err != nil {
		return "", err
	}
	name, err := ArtifactName(ver, resolvedVariant)
	if err != nil {
		return "", err
	}
	if cacheDir == "" {
		cacheDir, err = DefaultCacheDir()
		if err != nil {
			return "", err
		}
	}

	plat, arch, ext, libName := platformArchiveInfo()
	targetDir := filepath.Join(cacheDir, "v"+ver, fmt.Sprintf("%s-%s-%s", plat, arch, resolvedVariant))
	finalPath := filepath.Join(targetDir, libName)
	if st, statErr := os.Stat(finalPath); statErr == nil && !st.IsDir() {
		return finalPath, nil
	}

	base := ResolveRegistry(registry)
	archiveURL := fmt.Sprintf("%s/v%s/%s", base, ver, name)
	sumsURL := fmt.Sprintf("%s/v%s/SHA256SUMS", base, ver)

	archiveBytes, err := httpGetBytes(archiveURL)
	if err != nil {
		return "", err
	}
	sumsBytes, err := httpGetBytes(sumsURL)
	if err != nil {
		return "", err
	}

	expected := lookupSHA256(string(sumsBytes), name)
	if expected == "" {
		return "", fmt.Errorf("%s not found in %s", name, sumsURL)
	}
	sum := sha256.Sum256(archiveBytes)
	actual := hex.EncodeToString(sum[:])
	if !strings.EqualFold(actual, expected) {
		return "", fmt.Errorf("SHA-256 mismatch for %s: expected %s, got %s", name, expected, actual)
	}

	libBytes, err := extractLibFromArchive(archiveBytes, ext, libName)
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(targetDir, 0o755); err != nil {
		return "", err
	}
	if err := os.WriteFile(finalPath, libBytes, 0o755); err != nil {
		return "", err
	}
	return finalPath, nil
}

func httpGetBytes(url string) ([]byte, error) {
	resp, err := http.Get(url) // #nosec G107 -- caller-configured registry URL
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("GET %s: HTTP %d", url, resp.StatusCode)
	}
	return io.ReadAll(resp.Body)
}

func lookupSHA256(content, filename string) string {
	sc := bufio.NewScanner(strings.NewReader(content))
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) >= 2 && filepath.Base(strings.TrimPrefix(fields[1], "*")) == filename {
			return strings.ToLower(fields[0])
		}
	}
	return ""
}

func extractLibFromArchive(data []byte, ext, libName string) ([]byte, error) {
	if ext == "zip" {
		zr, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
		if err != nil {
			return nil, err
		}
		for _, f := range zr.File {
			if filepath.Base(f.Name) == libName {
				rc, err := f.Open()
				if err != nil {
					return nil, err
				}
				defer rc.Close()
				return io.ReadAll(rc)
			}
		}
		return nil, fmt.Errorf("%s not found in zip archive", libName)
	}

	gz, err := gzip.NewReader(bytes.NewReader(data))
	if err != nil {
		return nil, err
	}
	defer gz.Close()
	tr := tar.NewReader(gz)
	for {
		hdr, err := tr.Next()
		if err == io.EOF {
			break
		}
		if err != nil {
			return nil, err
		}
		if filepath.Base(hdr.Name) == libName {
			return io.ReadAll(tr)
		}
	}
	return nil, fmt.Errorf("%s not found in tar.gz archive", libName)
}

func resolveLibPath(cfg Config) (string, error) {
	if p := strings.TrimSpace(cfg.LibPath); p != "" {
		return p, nil
	}
	if p := strings.TrimSpace(os.Getenv("COLOROCKET_LIB_PATH")); p != "" {
		return p, nil
	}
	if dir := strings.TrimSpace(os.Getenv("COLOROCKET_LIB_DIR")); dir != "" {
		_, _, _, libName := platformArchiveInfo()
		candidate := filepath.Join(dir, libName)
		if st, err := os.Stat(candidate); err == nil && !st.IsDir() {
			return candidate, nil
		}
		return "", fmt.Errorf("libcolorocket not found in COLOROCKET_LIB_DIR=%q (expected %s)", dir, candidate)
	}
	ver := ResolveVersion(cfg.Version)
	return EnsureLibrary(ver, cfg.Variant, cfg.Registry, cfg.CacheDir)
}
