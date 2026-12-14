"""Release artifact resolver & local cache for `libcolorocket` prebuilt binaries."""

from __future__ import annotations

import hashlib
import os
import platform
import shutil
import sys
import tarfile
import tempfile
import urllib.request
import zipfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple, Union

DEFAULT_REGISTRY = "https://github.com/prtmax/colorocket/releases/download"
DEFAULT_NATIVE_VERSION = "2.0.2"
DEFAULT_VERSION = DEFAULT_NATIVE_VERSION
DEFAULT_VARIANT = "moxcms"
VALID_VARIANTS = ("moxcms", "lcms2", "dual")


def resolve_registry(registry: Optional[str] = None) -> str:
    """Resolve the release download registry base URL."""
    base = registry or os.environ.get("COLOROCKET_REGISTRY") or DEFAULT_REGISTRY
    return base.rstrip("/")


def resolve_variant(variant: Optional[str] = None) -> str:
    """Resolve and validate the ICC variant (explicit > COLOROCKET_VARIANT > moxcms)."""
    raw = (variant or os.environ.get("COLOROCKET_VARIANT") or DEFAULT_VARIANT).strip().lower()
    if raw not in VALID_VARIANTS:
        raise ValueError(f"invalid variant {raw!r}; expected one of {VALID_VARIANTS}")
    return raw


def resolve_version(version: Optional[str] = None) -> str:
    """Resolve the native library release version (explicit > COLOROCKET_NATIVE_VERSION > DEFAULT_NATIVE_VERSION)."""
    raw = (version or os.environ.get("COLOROCKET_NATIVE_VERSION") or DEFAULT_NATIVE_VERSION).strip()
    return raw.lstrip("v")


def default_cache_dir() -> Path:
    """Return the platform-appropriate cache directory for downloaded libraries."""
    env_cache = os.environ.get("COLOROCKET_CACHE_DIR")
    if env_cache:
        return Path(env_cache)
    if sys.platform.startswith("win"):
        local_app_data = os.environ.get("LOCALAPPDATA")
        if local_app_data:
            return Path(local_app_data) / "colorocket"
    elif sys.platform == "darwin":
        return Path.home() / "Library" / "Caches" / "colorocket"
    xdg = os.environ.get("XDG_CACHE_HOME")
    if xdg:
        return Path(xdg) / "colorocket"
    return Path.home() / ".cache" / "colorocket"


def platform_lib_names() -> List[str]:
    if sys.platform.startswith("win"):
        return ["colorocket.dll", "libcolorocket.dll"]
    if sys.platform == "darwin":
        return ["libcolorocket.dylib"]
    return ["libcolorocket.so"]


def detect_platform_arch() -> Tuple[str, str, str]:
    """Detect `(platform, arch, archive_ext)` matching release archive naming."""
    machine = platform.machine().lower()
    if sys.platform.startswith("win"):
        plat = "windows"
        ext = "zip"
        if machine in ("amd64", "x86_64"):
            arch = "x86_64"
        elif machine in ("arm64", "aarch64"):
            arch = "aarch64"
        elif machine in ("x86", "i386", "i686"):
            arch = "x86"
        else:
            arch = machine
    elif sys.platform == "darwin":
        plat = "macos"
        arch = "universal"
        ext = "tar.gz"
    else:
        plat = "linux"
        ext = "tar.gz"
        if machine in ("x86_64", "amd64"):
            arch = "x86_64"
        elif machine in ("aarch64", "arm64"):
            arch = "aarch64"
        elif machine.startswith("armv7"):
            arch = "armv7"
        else:
            arch = machine
    return plat, arch, ext


def parse_sha256sums(text: str) -> Dict[str, str]:
    """Parse standard `SHA256SUMS` content (`<hex>  <filename>`)."""
    out: Dict[str, str] = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            continue
        digest, name = parts[0].lower(), parts[1].strip().lstrip("*")
        out[Path(name).name] = digest
    return out


class ColorocketResolver:
    """Downloads, SHA-256 verifies, and caches prebuilt `libcolorocket` archives."""

    def __init__(
        self,
        version: Optional[str] = None,
        variant: Optional[str] = None,
        *,
        registry: Optional[str] = None,
        cache_dir: Optional[Union[str, os.PathLike[str]]] = None,
        verify_sha256: bool = True,
        timeout: float = 60.0,
    ) -> None:
        self.version = resolve_version(version)
        self.variant = resolve_variant(variant)
        self.registry = resolve_registry(registry)
        self.cache_dir = Path(cache_dir) if cache_dir is not None else default_cache_dir()
        self.verify_sha256 = verify_sha256
        self.timeout = timeout

    def archive_name(self) -> str:
        plat, arch, ext = detect_platform_arch()
        return f"colorocket-v{self.version}-{plat}-{arch}-{self.variant}.{ext}"

    def artifact_url(self) -> str:
        return f"{self.registry}/v{self.version}/{self.archive_name()}"

    def checksums_url(self) -> str:
        return f"{self.registry}/v{self.version}/SHA256SUMS"

    def _target_dir(self) -> Path:
        plat, arch, _ = detect_platform_arch()
        return self.cache_dir / f"v{self.version}" / f"{plat}-{arch}-{self.variant}"

    def _find_in_dir(self, directory: Path) -> Optional[Path]:
        if not directory.is_dir():
            return None
        names = set(platform_lib_names())
        for candidate in directory.rglob("*"):
            if candidate.is_file() and candidate.name in names:
                return candidate
        return None

    def _download_bytes(self, url: str) -> bytes:
        req = urllib.request.Request(url, headers={"User-Agent": "colorocket-python-sdk"})
        with urllib.request.urlopen(req, timeout=self.timeout) as resp:
            return resp.read()

    def _extract_archive(self, archive_path: Path, dest_dir: Path) -> None:
        dest_root = dest_dir.resolve()
        if archive_path.name.endswith(".zip"):
            with zipfile.ZipFile(archive_path, "r") as zf:
                for member in zf.infolist():
                    target = (dest_root / member.filename).resolve()
                    if not str(target).startswith(str(dest_root)):
                        raise ValueError(f"unsafe zip member path: {member.filename}")
                zf.extractall(dest_root)
        else:
            with tarfile.open(archive_path, "r:gz") as tf:
                for member in tf.getmembers():
                    target = (dest_root / member.name).resolve()
                    if not str(target).startswith(str(dest_root)):
                        raise ValueError(f"unsafe tar member path: {member.name}")
                tf.extractall(dest_root)

    def ensure_library(self, *, ignore_env_overrides: bool = False) -> Path:
        """Return path to `libcolorocket`, downloading & verifying from registry if needed."""
        if not ignore_env_overrides:
            env_path = os.environ.get("COLOROCKET_LIB_PATH")
            if env_path and Path(env_path).is_file():
                return Path(env_path)
            env_dir = os.environ.get("COLOROCKET_LIB_DIR")
            if env_dir:
                found = self._find_in_dir(Path(env_dir))
                if found is not None:
                    return found

        target_dir = self._target_dir()
        cached = self._find_in_dir(target_dir)
        if cached is not None:
            return cached

        if os.environ.get("COLOROCKET_OFFLINE", "").strip().lower() in ("1", "true", "yes"):
            raise FileNotFoundError(
                f"COLOROCKET_OFFLINE is enabled and {self.archive_name()} is not cached in {target_dir}"
            )

        archive_name = self.archive_name()
        data = self._download_bytes(self.artifact_url())

        if self.verify_sha256:
            sums_raw = self._download_bytes(self.checksums_url()).decode("utf-8")
            sums = parse_sha256sums(sums_raw)
            expected = sums.get(archive_name)
            if not expected:
                raise ValueError(f"{archive_name} not found in {self.checksums_url()}")
            actual = hashlib.sha256(data).hexdigest().lower()
            if actual != expected:
                raise ValueError(
                    f"SHA-256 mismatch for {archive_name}: expected {expected}, got {actual}"
                )

        target_dir.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=target_dir.parent) as staging:
            staging_path = Path(staging)
            archive_file = staging_path / archive_name
            archive_file.write_bytes(data)
            extract_dir = staging_path / "extracted"
            extract_dir.mkdir()
            self._extract_archive(archive_file, extract_dir)

            lib_file = self._find_in_dir(extract_dir)
            if lib_file is None:
                raise FileNotFoundError(
                    f"downloaded archive {archive_name} did not contain any of {platform_lib_names()}"
                )
            final_path = target_dir / lib_file.name
            shutil.copy2(lib_file, final_path)
            return final_path


def ensure_library(
    version: Optional[str] = None,
    variant: Optional[str] = None,
    *,
    registry: Optional[str] = None,
    cache_dir: Optional[Union[str, os.PathLike[str]]] = None,
    verify_sha256: bool = True,
) -> Path:
    """Download (if not cached), SHA-256 verify, and return the path to `libcolorocket`."""
    return ColorocketResolver(
        version=version,
        variant=variant,
        registry=registry,
        cache_dir=cache_dir,
        verify_sha256=verify_sha256,
    ).ensure_library()
