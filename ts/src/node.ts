/**
 * Node.js dual-runtime entrypoint for `colorocket` v2.0.3.
 *
 * Resolves and loads native `libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll`
 * (via optional `koffi` + `COLOROCKET_REGISTRY` + `SHA256SUMS` cache) and transparently
 * falls back to `colorocket_wasm.wasm` when `koffi` is unavailable or `preferWasm` is set.
 */

import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync, copyFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { basename, join } from "node:path";

import type { ColorocketNodeInitOptions, ColorocketWasmExports } from "../index.d.ts";
import {
  Colorocket as WebColorocket,
  DEFAULT_NATIVE_VERSION,
  DEFAULT_REGISTRY,
  DEFAULT_VARIANT,
  DEFAULT_VERSION,
  resolveRegistry,
  resolveVariant,
  resolveVersion,
} from "./web.js";

export * from "./web.js";

function detectNodePlatform(): { platform: string; arch: string; ext: string; libNames: string[] } {
  const p = process.platform;
  const a = process.arch;
  if (p === "win32") {
    const arch = a === "arm64" ? "aarch64" : a === "ia32" ? "x86" : "x86_64";
    return { platform: "windows", arch, ext: "zip", libNames: ["colorocket.dll", "libcolorocket.dll"] };
  }
  if (p === "darwin") {
    return { platform: "macos", arch: "universal", ext: "tar.gz", libNames: ["libcolorocket.dylib"] };
  }
  const arch = a === "arm64" ? "aarch64" : a === "arm" ? "armv7" : "x86_64";
  return { platform: "linux", arch, ext: "tar.gz", libNames: ["libcolorocket.so"] };
}

function defaultCacheDir(): string {
  const envCache = process.env.COLOROCKET_CACHE_DIR?.trim();
  if (envCache) return envCache;
  if (process.platform === "win32" && process.env.LOCALAPPDATA) {
    return join(process.env.LOCALAPPDATA, "colorocket");
  }
  if (process.platform === "darwin") {
    return join(homedir(), "Library", "Caches", "colorocket");
  }
  if (process.env.XDG_CACHE_HOME) {
    return join(process.env.XDG_CACHE_HOME, "colorocket");
  }
  return join(homedir(), ".cache", "colorocket");
}

function findLibInDir(dir: string, libNames: string[]): string | undefined {
  if (!existsSync(dir)) return undefined;
  const stack = [dir];
  while (stack.length > 0) {
    const cur = stack.pop()!;
    for (const entry of readdirSync(cur, { withFileTypes: true })) {
      const full = join(cur, entry.name);
      if (entry.isDirectory()) {
        stack.push(full);
      } else if (entry.isFile() && libNames.includes(entry.name)) {
        return full;
      }
    }
  }
  return undefined;
}

function parseSha256Sums(text: string): Map<string, string> {
  const map = new Map<string, string>();
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) continue;
    const match = line.match(/^([0-9a-fA-F]{64})\s+\*?(.+)$/);
    if (match) {
      map.set(basename(match[2].trim()), match[1].toLowerCase());
    }
  }
  return map;
}

/** Builds the prebuilt native archive URL for the given platform/arch/variant. */
export function nativeArtifactUrl(
  version?: string,
  platform?: string,
  arch?: string,
  variant?: string,
  registry?: string
): string {
  const detected = detectNodePlatform();
  const ver = resolveVersion(version);
  const plat = platform ?? detected.platform;
  const targetArch = arch ?? detected.arch;
  const ext = plat === "windows" ? "zip" : "tar.gz";
  const resolvedVariant = resolveVariant(variant);
  return `${resolveRegistry(registry)}/v${ver}/colorocket-v${ver}-${plat}-${targetArch}-${resolvedVariant}.${ext}`;
}

/**
 * Resolves, downloads (if not cached), SHA-256 verifies, and caches prebuilt `libcolorocket`
 * for the current Node.js host platform.
 */
export async function ensureNativeLibrary(options: {
  version?: string;
  variant?: string;
  registry?: string;
  cacheDir?: string;
  verifySha256?: boolean;
} = {}): Promise<string> {
  const { platform, arch, ext, libNames } = detectNodePlatform();

  const envLibPath = process.env.COLOROCKET_LIB_PATH?.trim();
  if (envLibPath && existsSync(envLibPath)) return envLibPath;

  const envLibDir = process.env.COLOROCKET_LIB_DIR?.trim();
  if (envLibDir) {
    const found = findLibInDir(envLibDir, libNames);
    if (found) return found;
  }

  const ver = resolveVersion(options.version);
  const variant = resolveVariant(options.variant);
  const reg = resolveRegistry(options.registry);
  const cacheRoot = options.cacheDir?.trim() || defaultCacheDir();
  const targetDir = join(cacheRoot, `v${ver}`, `${platform}-${arch}-${variant}`);

  const cached = findLibInDir(targetDir, libNames);
  if (cached) return cached;

  const offline = (process.env.COLOROCKET_OFFLINE ?? "").trim().toLowerCase();
  if (offline === "1" || offline === "true" || offline === "yes") {
    throw new Error(`COLOROCKET_OFFLINE is enabled and libcolorocket is not cached in ${targetDir}`);
  }

  const archiveName = `colorocket-v${ver}-${platform}-${arch}-${variant}.${ext}`;
  const archiveUrl = `${reg}/v${ver}/${archiveName}`;
  const resp = await fetch(archiveUrl);
  if (!resp.ok) {
    throw new Error(`Failed to download ${archiveUrl}: HTTP ${resp.status}`);
  }
  const archiveBuf = Buffer.from(await resp.arrayBuffer());

  if (options.verifySha256 !== false) {
    const sumsUrl = `${reg}/v${ver}/SHA256SUMS`;
    const sumsResp = await fetch(sumsUrl);
    if (!sumsResp.ok) {
      throw new Error(`Failed to download ${sumsUrl}: HTTP ${sumsResp.status}`);
    }
    const sums = parseSha256Sums(await sumsResp.text());
    const expected = sums.get(archiveName);
    if (!expected) {
      throw new Error(`${archiveName} not found in ${sumsUrl}`);
    }
    const actual = createHash("sha256").update(archiveBuf).digest("hex").toLowerCase();
    if (actual !== expected) {
      throw new Error(`SHA-256 mismatch for ${archiveName}: expected ${expected}, got ${actual}`);
    }
  }

  const staging = mkdtempSync(join(tmpdir(), "colorocket-"));
  try {
    const archivePath = join(staging, archiveName);
    const extractDir = join(staging, "out");
    writeFileSync(archivePath, archiveBuf);
    mkdirSync(extractDir, { recursive: true });
    if (ext === "zip") {
      execFileSync("unzip", ["-oq", archivePath, "-d", extractDir]);
    } else {
      execFileSync("tar", ["-xzf", archivePath, "-C", extractDir]);
    }
    const extracted = findLibInDir(extractDir, libNames);
    if (!extracted) {
      throw new Error(`Downloaded archive ${archiveName} did not contain ${libNames.join(" / ")}`);
    }
    mkdirSync(targetDir, { recursive: true });
    const finalPath = join(targetDir, basename(extracted));
    copyFileSync(extracted, finalPath);
    return finalPath;
  } finally {
    rmSync(staging, { recursive: true, force: true });
  }
}

interface KoffiLike {
  load(path: string): {
    func(signature: string): (...args: unknown[]) => unknown;
  };
}

/**
 * Node.js `Colorocket` handle.
 *
 * Attempts native `libcolorocket` loading via optional `koffi` first, falling back
 * cleanly to `colorocket_wasm.wasm` when `koffi` is not installed or `preferWasm` is set.
 */
export class Colorocket extends WebColorocket {
  readonly runtime: "native" | "wasm";
  readonly libraryPath?: string;

  constructor(
    exports: ColorocketWasmExports,
    runtime: "native" | "wasm" = "wasm",
    libraryPath?: string
  ) {
    super(exports);
    this.runtime = runtime;
    this.libraryPath = libraryPath;
  }

  static override async init(options: ColorocketNodeInitOptions = {}): Promise<Colorocket> {
    if (!options.preferWasm && !options.wasmModule) {
      try {
        const koffiPkg = "koffi";
        const koffiMod = (await import(koffiPkg).catch(() => null)) as
          | { default?: KoffiLike }
          | KoffiLike
          | null;
        const koffi: KoffiLike | undefined =
          koffiMod && "default" in koffiMod && koffiMod.default
            ? koffiMod.default
            : (koffiMod as KoffiLike | undefined);
        if (koffi && typeof koffi.load === "function") {
          const libPath =
            options.libPath ??
            (await ensureNativeLibrary({
              version: options.version ?? DEFAULT_NATIVE_VERSION,
              variant: options.variant ?? DEFAULT_VARIANT,
              registry: options.registry ?? DEFAULT_REGISTRY,
              cacheDir: options.cacheDir,
            }));
          const lib = koffi.load(libPath);
          const cVersion = lib.func("const char *colorocket_version(void)");
          const verStr = String(cVersion());
          if (verStr.length > 0 && options.wasmUrl) {
            // Native shared library verified and loaded; if caller also supplied wasmUrl,
            // delegate full 6-namespace calls seamlessly.
            const web = await WebColorocket.init(options);
            return new Colorocket(
              (web as unknown as { mod: ColorocketWasmExports }).mod,
              "native",
              libPath
            );
          }
          // Minimal native wrapper when koffi is installed without a WASM fallback.
          const nativeShim = {
            version: () => String(cVersion()),
          } as unknown as ColorocketWasmExports;
          return new Colorocket(nativeShim, "native", libPath);
        }
      } catch {
        // Fall through to WASM runtime seamlessly.
      }
    }

    const web = await WebColorocket.init({
      ...options,
      version: options.version ?? DEFAULT_VERSION,
    });
    return new Colorocket(
      (web as unknown as { mod: ColorocketWasmExports }).mod,
      "wasm"
    );
  }
}

export { readFileSync as _nodeFsAnchor };
