use std::fs;
use std::io::{Cursor, Read};
use std::path::{Path, PathBuf};

use flate2::read::GzDecoder;
use sha2::{Digest, Sha256};

const DEFAULT_NATIVE_VERSION: &str = "2.0.3";
const DEFAULT_REGISTRY: &str = "https://github.com/prtmax/colorocket/releases/download";
const DEFAULT_VARIANT: &str = "moxcms";

fn main() {
    if std::env::var("CARGO_CFG_TARGET_ARCH").as_deref() == Ok("wasm32") {
        return;
    }
    println!("cargo:rerun-if-env-changed=COLOROCKET_FETCH_ON_BUILD");
    println!("cargo:rerun-if-env-changed=COLOROCKET_VARIANT");
    println!("cargo:rerun-if-env-changed=COLOROCKET_REGISTRY");
    println!("cargo:rerun-if-env-changed=COLOROCKET_NATIVE_VERSION");
    println!("cargo:rerun-if-env-changed=COLOROCKET_CACHE_DIR");

    let fetch = std::env::var("COLOROCKET_FETCH_ON_BUILD")
        .unwrap_or_default()
        .trim()
        .to_ascii_lowercase();
    if fetch != "1" && fetch != "true" {
        return;
    }

    if let Err(err) = prefetch_library() {
        panic!("colorocket build.rs pre-fetch failed (COLOROCKET_FETCH_ON_BUILD=1): {err}");
    }
}

fn prefetch_library() -> Result<(), String> {
    let version = std::env::var("COLOROCKET_NATIVE_VERSION")
        .ok()
        .map(|s| s.trim().trim_start_matches('v').to_owned())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| DEFAULT_NATIVE_VERSION.to_owned());

    let variant = std::env::var("COLOROCKET_VARIANT")
        .ok()
        .map(|s| s.trim().to_ascii_lowercase())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| DEFAULT_VARIANT.to_owned());

    if !matches!(variant.as_str(), "moxcms" | "lcms2" | "dual") {
        return Err(format!(
            "invalid COLOROCKET_VARIANT {variant:?}: expected moxcms, lcms2, or dual"
        ));
    }

    let registry = std::env::var("COLOROCKET_REGISTRY")
        .ok()
        .map(|s| s.trim().trim_end_matches('/').to_owned())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| DEFAULT_REGISTRY.to_owned());

    let (plat, arch, ext, lib_name) = target_platform_info();
    let cache_root = resolve_cache_dir()?;
    let target_dir = cache_root
        .join(format!("v{version}"))
        .join(format!("{plat}-{arch}-{variant}"));
    let final_path = target_dir.join(lib_name);
    if final_path.is_file() {
        return Ok(());
    }

    let asset = format!("colorocket-v{version}-{plat}-{arch}-{variant}.{ext}");
    let archive_url = format!("{registry}/v{version}/{asset}");
    let sums_url = format!("{registry}/v{version}/SHA256SUMS");

    let sums_bytes = http_get(&sums_url)?;
    let sums_text =
        String::from_utf8(sums_bytes).map_err(|e| format!("invalid UTF-8 in SHA256SUMS: {e}"))?;
    let expected = lookup_sha256(&sums_text, &asset)
        .ok_or_else(|| format!("{asset} not found in {sums_url}"))?;

    let archive_bytes = http_get(&archive_url)?;
    let actual = sha256_hex(&archive_bytes);
    if !actual.eq_ignore_ascii_case(&expected) {
        return Err(format!(
            "SHA-256 mismatch for {asset}: expected {expected}, got {actual}"
        ));
    }

    let lib_bytes = extract_lib(&archive_bytes, ext, lib_name)?;
    fs::create_dir_all(&target_dir).map_err(|e| format!("mkdir {}: {e}", target_dir.display()))?;
    let tmp_path = target_dir.join(format!("{lib_name}.tmp.{}", std::process::id()));
    fs::write(&tmp_path, &lib_bytes).map_err(|e| format!("write {}: {e}", tmp_path.display()))?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&tmp_path, fs::Permissions::from_mode(0o755));
    }
    fs::rename(&tmp_path, &final_path)
        .map_err(|e| format!("rename {}: {e}", final_path.display()))?;
    Ok(())
}

fn target_platform_info() -> (&'static str, &'static str, &'static str, &'static str) {
    let target_os = std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_else(|_| std::env::consts::OS.to_owned());
    let target_arch =
        std::env::var("CARGO_CFG_TARGET_ARCH").unwrap_or_else(|_| std::env::consts::ARCH.to_owned());

    let arch = match target_arch.as_str() {
        "x86_64" => "x86_64",
        "aarch64" => "aarch64",
        "x86" => "x86",
        "arm" => "armv7",
        _ => "x86_64",
    };

    match target_os.as_str() {
        "windows" => ("windows", arch, "zip", "colorocket.dll"),
        "macos" => ("macos", "universal", "tar.gz", "libcolorocket.dylib"),
        _ => ("linux", arch, "tar.gz", "libcolorocket.so"),
    }
}

fn resolve_cache_dir() -> Result<PathBuf, String> {
    if let Ok(dir) = std::env::var("COLOROCKET_CACHE_DIR") {
        let trimmed = dir.trim();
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
    Err("unable to determine cache directory (set COLOROCKET_CACHE_DIR)".to_owned())
}

fn http_get(url: &str) -> Result<Vec<u8>, String> {
    let mut resp = ureq::get(url)
        .call()
        .map_err(|e| format!("GET {url} failed: {e}"))?;
    resp.body_mut()
        .with_config()
        .limit(256 * 1024 * 1024)
        .read_to_vec()
        .map_err(|e| format!("reading body from {url} failed: {e}"))
}

fn sha256_hex(data: &[u8]) -> String {
    let digest = Sha256::digest(data);
    let mut out = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(&mut out, "{b:02x}");
    }
    out
}

fn lookup_sha256(content: &str, filename: &str) -> Option<String> {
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

fn extract_lib(data: &[u8], ext: &str, lib_name: &str) -> Result<Vec<u8>, String> {
    if ext == "zip" {
        let mut archive = zip::ZipArchive::new(Cursor::new(data))
            .map_err(|e| format!("open zip: {e}"))?;
        for i in 0..archive.len() {
            let mut file = archive.by_index(i).map_err(|e| format!("zip entry {i}: {e}"))?;
            if Path::new(file.name()).file_name().and_then(|s| s.to_str()) == Some(lib_name) {
                let mut out = Vec::new();
                file.read_to_end(&mut out).map_err(|e| format!("read zip: {e}"))?;
                return Ok(out);
            }
        }
        return Err(format!("{lib_name} not found in zip archive"));
    }

    let gz = GzDecoder::new(Cursor::new(data));
    let mut archive = tar::Archive::new(gz);
    let entries = archive.entries().map_err(|e| format!("tar entries: {e}"))?;
    for entry in entries {
        let mut entry = entry.map_err(|e| format!("tar entry: {e}"))?;
        let path = entry.path().map_err(|e| format!("tar path: {e}"))?;
        if path.file_name().and_then(|s| s.to_str()) == Some(lib_name) {
            let mut out = Vec::new();
            entry.read_to_end(&mut out).map_err(|e| format!("read tar: {e}"))?;
            return Ok(out);
        }
    }
    Err(format!("{lib_name} not found in tar.gz archive"))
}
