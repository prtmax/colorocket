use std::fs;
use std::io::{Cursor, Read};
use std::path::{Path, PathBuf};

use flate2::read::GzDecoder;
use sha2::{Digest, Sha256};

use crate::error::{Error, Result};
use crate::types::Config;

/// Default GitHub Releases download base URL for prebuilt `libcolorocket` archives.
pub const DEFAULT_REGISTRY: &str = "https://github.com/prtmax/colorocket/releases/download";

/// Default ICC engine variant.
pub const DEFAULT_VARIANT: &str = "moxcms";

/// Default native library release version (decoupled from SDK crate version).
pub const DEFAULT_NATIVE_VERSION: &str = "2.0.2";

/// Default library release version alias matching [`DEFAULT_NATIVE_VERSION`].
pub const DEFAULT_VERSION: &str = DEFAULT_NATIVE_VERSION;

/// Prebuilt `libcolorocket` binary resolver, verifier, and cache manager.
pub struct Registry;

impl Registry {
    /// Returns the effective ICC variant (`explicit` > `COLOROCKET_VARIANT` > `DEFAULT_VARIANT`).
    pub fn resolve_variant(explicit: Option<&str>) -> Result<String> {
        let raw = explicit
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(|s| s.to_ascii_lowercase())
            .or_else(|| {
                std::env::var("COLOROCKET_VARIANT")
                    .ok()
                    .map(|s| s.trim().to_ascii_lowercase())
                    .filter(|s| !s.is_empty())
            })
            .unwrap_or_else(|| DEFAULT_VARIANT.to_owned());
        if !matches!(raw.as_str(), "moxcms" | "lcms2" | "dual") {
            return Err(Error::Registry(format!(
                "invalid variant {raw:?}: expected \"moxcms\", \"lcms2\", or \"dual\""
            )));
        }
        Ok(raw)
    }

    /// Returns the effective native library version (`explicit` > `COLOROCKET_NATIVE_VERSION` > `DEFAULT_NATIVE_VERSION`).
    pub fn resolve_version(explicit: Option<&str>) -> String {
        let raw = explicit
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(ToOwned::to_owned)
            .or_else(|| {
                std::env::var("COLOROCKET_NATIVE_VERSION")
                    .ok()
                    .map(|s| s.trim().to_owned())
                    .filter(|s| !s.is_empty())
            })
            .unwrap_or_else(|| DEFAULT_NATIVE_VERSION.to_owned());
        raw.trim_start_matches('v').to_owned()
    }

    /// Returns the effective release registry base URL (`explicit` > `COLOROCKET_REGISTRY` > `DEFAULT_REGISTRY`).
    pub fn resolve_registry(explicit: Option<&str>) -> String {
        let base = explicit
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(ToOwned::to_owned)
            .or_else(|| {
                std::env::var("COLOROCKET_REGISTRY")
                    .ok()
                    .map(|s| s.trim().to_owned())
                    .filter(|s| !s.is_empty())
            })
            .unwrap_or_else(|| DEFAULT_REGISTRY.to_owned());
        base.trim_end_matches('/').to_owned()
    }

    /// Returns the platform cache directory for downloaded `libcolorocket` binaries
    /// (`COLOROCKET_CACHE_DIR` > `~/.cache/colorocket` / platform user cache dir).
    pub fn default_cache_dir() -> Result<PathBuf> {
        if let Ok(env) = std::env::var("COLOROCKET_CACHE_DIR") {
            let trimmed = env.trim();
            if !trimmed.is_empty() {
                return Ok(PathBuf::from(trimmed));
            }
        }
        if let Some(dir) = dirs::cache_dir() {
            return Ok(dir.join("colorocket"));
        }
        if let Ok(home) = std::env::var("HOME") {
            let trimmed = home.trim();
            if !trimmed.is_empty() {
                return Ok(PathBuf::from(trimmed).join(".cache").join("colorocket"));
            }
        }
        Err(Error::Registry(
            "unable to determine cache directory (set COLOROCKET_CACHE_DIR)".to_owned(),
        ))
    }

    /// Returns `(platform, arch, archive_ext, shared_lib_filename)` for the current host.
    pub fn platform_info() -> (&'static str, &'static str, &'static str, &'static str) {
        let arch = match std::env::consts::ARCH {
            "x86_64" => "x86_64",
            "aarch64" => "aarch64",
            "x86" => "x86",
            "arm" => "armv7",
            other => other,
        };
        match std::env::consts::OS {
            "windows" => ("windows", arch, "zip", "colorocket.dll"),
            "macos" => ("macos", "universal", "tar.gz", "libcolorocket.dylib"),
            _ => ("linux", arch, "tar.gz", "libcolorocket.so"),
        }
    }

    /// Returns the prebuilt archive filename for the current host and given version/variant.
    pub fn artifact_name(version: &str, variant: &str) -> Result<String> {
        let variant = if variant.is_empty() {
            DEFAULT_VARIANT
        } else {
            variant
        };
        if !matches!(variant, "moxcms" | "lcms2" | "dual") {
            return Err(Error::Registry(format!(
                "invalid variant {variant:?}: expected \"moxcms\", \"lcms2\", or \"dual\""
            )));
        }
        let ver = version.trim_start_matches('v');
        let (plat, arch, ext, _) = Self::platform_info();
        Ok(format!("colorocket-v{ver}-{plat}-{arch}-{variant}.{ext}"))
    }

    /// Returns the full download URL for the current host archive.
    pub fn artifact_url(version: &str, variant: &str, registry: Option<&str>) -> Result<String> {
        let name = Self::artifact_name(version, variant)?;
        let ver = version.trim_start_matches('v');
        let base = Self::resolve_registry(registry);
        Ok(format!("{base}/v{ver}/{name}"))
    }

    /// Resolves the shared library path from `config` and environment overrides, downloading
    /// and verifying it from the registry if no local override is specified.
    pub fn resolve_library_path(config: &Config) -> Result<PathBuf> {
        if let Some(ref p) = config.lib_path {
            return Ok(p.clone());
        }
        if let Ok(env_path) = std::env::var("COLOROCKET_LIB_PATH") {
            let trimmed = env_path.trim();
            if !trimmed.is_empty() {
                return Ok(PathBuf::from(trimmed));
            }
        }
        let (_, _, _, lib_name) = Self::platform_info();
        if let Some(ref dir) = config.lib_dir {
            return Ok(dir.join(lib_name));
        }
        if let Ok(env_dir) = std::env::var("COLOROCKET_LIB_DIR") {
            let trimmed = env_dir.trim();
            if !trimmed.is_empty() {
                return Ok(PathBuf::from(trimmed).join(lib_name));
            }
        }

        let version = Self::resolve_version(config.version.as_deref());
        let variant = Self::resolve_variant(config.variant.as_deref())?;
        Self::ensure_library(
            &version,
            &variant,
            config.registry.as_deref(),
            config.cache_dir.as_deref(),
        )
    }

    /// Downloads (if not cached), SHA-256 verifies against `SHA256SUMS`, extracts, and caches
    /// the prebuilt shared library, returning its local path.
    pub fn ensure_library(
        version: &str,
        variant: &str,
        registry: Option<&str>,
        cache_dir: Option<&Path>,
    ) -> Result<PathBuf> {
        let variant = Self::resolve_variant(if variant.is_empty() {
            None
        } else {
            Some(variant)
        })?;
        let version = Self::resolve_version(if version.trim().is_empty() {
            None
        } else {
            Some(version)
        });
        let name = Self::artifact_name(&version, &variant)?;
        let cache_root = match cache_dir {
            Some(dir) => dir.to_path_buf(),
            None => Self::default_cache_dir()?,
        };

        let ver = version.as_str();
        let (plat, arch, ext, lib_name) = Self::platform_info();
        let target_dir = cache_root
            .join(format!("v{ver}"))
            .join(format!("{plat}-{arch}-{variant}"));
        let final_path = target_dir.join(lib_name);
        if final_path.is_file() {
            return Ok(final_path);
        }

        let base = Self::resolve_registry(registry);
        let archive_url = format!("{base}/v{ver}/{name}");
        if matches!(
            std::env::var("COLOROCKET_OFFLINE")
                .unwrap_or_default()
                .trim()
                .to_ascii_lowercase()
                .as_str(),
            "1" | "true" | "yes"
        ) {
            return Err(Error::Registry(format!(
                "COLOROCKET_OFFLINE is enabled and {name} is not cached in {}",
                target_dir.display()
            )));
        }
        let sums_url = format!("{base}/v{ver}/SHA256SUMS");

        let archive_bytes = http_get_bytes(&archive_url)?;
        let sums_bytes = http_get_bytes(&sums_url)?;
        let sums_text = String::from_utf8(sums_bytes)
            .map_err(|e| Error::Registry(format!("invalid UTF-8 in {sums_url}: {e}")))?;

        let expected = lookup_sha256(&sums_text, &name)
            .ok_or_else(|| Error::Registry(format!("{name} not found in {sums_url}")))?;
        let actual = sha256_hex(&archive_bytes);
        if !actual.eq_ignore_ascii_case(&expected) {
            return Err(Error::Registry(format!(
                "SHA-256 mismatch for {name}: expected {expected}, got {actual}"
            )));
        }

        let lib_bytes = extract_lib_from_archive(&archive_bytes, ext, lib_name)?;
        fs::create_dir_all(&target_dir)?;

        let tmp_path = target_dir.join(format!("{lib_name}.tmp.{}", std::process::id()));
        fs::write(&tmp_path, &lib_bytes)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(&tmp_path, fs::Permissions::from_mode(0o755))?;
        }
        fs::rename(&tmp_path, &final_path)?;

        Ok(final_path)
    }
}

fn http_get_bytes(url: &str) -> Result<Vec<u8>> {
    let mut resp = ureq::get(url)
        .call()
        .map_err(|e| Error::Registry(format!("GET {url} failed: {e}")))?;
    let body = resp
        .body_mut()
        .with_config()
        .limit(256 * 1024 * 1024)
        .read_to_vec()
        .map_err(|e| Error::Registry(format!("reading body from {url} failed: {e}")))?;
    Ok(body)
}

pub(crate) fn sha256_hex(data: &[u8]) -> String {
    let digest = Sha256::digest(data);
    let mut out = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(&mut out, "{b:02x}");
    }
    out
}

pub(crate) fn lookup_sha256(content: &str, filename: &str) -> Option<String> {
    for line in content.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        let mut fields = trimmed.split_whitespace();
        let hash = fields.next()?;
        let path_field = fields.next()?;
        let candidate = path_field.trim_start_matches('*');
        let base = Path::new(candidate)
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or(candidate);
        if base == filename {
            return Some(hash.to_ascii_lowercase());
        }
    }
    None
}

fn extract_lib_from_archive(data: &[u8], ext: &str, lib_name: &str) -> Result<Vec<u8>> {
    if ext == "zip" {
        let mut archive = zip::ZipArchive::new(Cursor::new(data))
            .map_err(|e| Error::Registry(format!("failed to open zip archive: {e}")))?;
        for i in 0..archive.len() {
            let mut file = archive
                .by_index(i)
                .map_err(|e| Error::Registry(format!("failed to read zip entry {i}: {e}")))?;
            let entry_base = Path::new(file.name())
                .file_name()
                .and_then(|s| s.to_str());
            if entry_base == Some(lib_name) {
                let mut out = Vec::new();
                file.read_to_end(&mut out)?;
                return Ok(out);
            }
        }
        return Err(Error::Registry(format!(
            "{lib_name} not found in zip archive"
        )));
    }

    let gz = GzDecoder::new(Cursor::new(data));
    let mut archive = tar::Archive::new(gz);
    let entries = archive
        .entries()
        .map_err(|e| Error::Registry(format!("failed to read tar.gz entries: {e}")))?;
    for entry in entries {
        let mut entry =
            entry.map_err(|e| Error::Registry(format!("failed to iterate tar.gz entry: {e}")))?;
        let path = entry
            .path()
            .map_err(|e| Error::Registry(format!("invalid path in tar.gz: {e}")))?;
        if path.file_name().and_then(|s| s.to_str()) == Some(lib_name) {
            let mut out = Vec::new();
            entry.read_to_end(&mut out)?;
            return Ok(out);
        }
    }
    Err(Error::Registry(format!(
        "{lib_name} not found in tar.gz archive"
    )))
}
