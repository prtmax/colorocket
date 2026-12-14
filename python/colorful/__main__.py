"""CLI entry point for `python3 -m colorful` (e.g., `python3 -m colorful fetch`)."""

from __future__ import annotations

import argparse
import sys

from .resolver import (
    DEFAULT_NATIVE_VERSION,
    DEFAULT_REGISTRY,
    DEFAULT_VARIANT,
    VALID_VARIANTS,
    ColorfulResolver,
)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="python3 -m colorful",
        description="Colorful Python SDK prebuilt native library utility.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    fetch_cmd = sub.add_parser(
        "fetch",
        help="Pre-download, SHA-256 verify, and cache the prebuilt libcolorful binary.",
    )
    fetch_cmd.add_argument(
        "--variant",
        choices=VALID_VARIANTS,
        default=None,
        help=f"ICC backend variant (default: COLORFUL_VARIANT or {DEFAULT_VARIANT})",
    )
    fetch_cmd.add_argument(
        "--version",
        default=None,
        help=f"Native release version (default: COLORFUL_NATIVE_VERSION or {DEFAULT_NATIVE_VERSION})",
    )
    fetch_cmd.add_argument(
        "--registry",
        default=None,
        help=f"Release download registry base URL (default: COLORFUL_REGISTRY or {DEFAULT_REGISTRY})",
    )
    fetch_cmd.add_argument(
        "--cache-dir",
        default=None,
        help="Local cache directory (default: COLORFUL_CACHE_DIR or OS cache dir)",
    )
    fetch_cmd.add_argument(
        "--no-verify",
        action="store_true",
        help="Skip SHA256SUMS verification (not recommended).",
    )

    args = parser.parse_args(argv)
    if args.command == "fetch":
        resolver = ColorfulResolver(
            version=args.version,
            variant=args.variant,
            registry=args.registry,
            cache_dir=args.cache_dir,
            verify_sha256=not args.no_verify,
        )
        lib_path = resolver.ensure_library(ignore_env_overrides=True)
        print(lib_path)
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
