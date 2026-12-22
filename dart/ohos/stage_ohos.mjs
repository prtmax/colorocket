#!/usr/bin/env node
/**
 * HarmonyOS (OHOS) build-time native library staging helper for Colorocket.
 *
 * Downloads prebuilt `colorocket-v{ver}-ohos-{abi}-{variant}.tar.gz` archives
 * (`arm64-v8a` and `x86_64`) from `COLOROCKET_REGISTRY`, verifies SHA-256 against
 * `SHA256SUMS`, caches locally, and extracts `libcolorocket.so` into
 * `<outDir>/<abi>/libcolorocket.so` (default: `entry/libs/<abi>/libcolorocket.so`).
 *
 * Usage in `hvigorfile.ts`:
 *   import { stageOhosLibraries } from './node_modules/.../stage_ohos.mjs';
 *   await stageOhosLibraries({ outDir: 'entry/libs' });
 *
 * CLI usage:
 *   node dart/ohos/stage_ohos.mjs [--out-dir entry/libs] [--variant moxcms] [--version 2.2.0]
 */

import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { homedir } from 'node:os';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const DEFAULT_NATIVE_VERSION = '2.2.0';
export const DEFAULT_REGISTRY =
  'https://github.com/prtmax/colorocket/releases/download';
export const DEFAULT_VARIANT = 'moxcms';
export const SUPPORTED_VARIANTS = new Set(['moxcms', 'lcms2', 'dual']);
export const DEFAULT_ABIS = ['arm64-v8a', 'x86_64'];

function resolveCacheDir(cacheDir) {
  if (cacheDir && cacheDir.trim()) return cacheDir.trim();
  if (process.env.COLOROCKET_CACHE_DIR?.trim()) {
    return process.env.COLOROCKET_CACHE_DIR.trim();
  }
  return join(homedir(), '.cache', 'colorocket');
}

function sha256Buffer(buf) {
  return createHash('sha256').update(buf).digest('hex').toLowerCase();
}

function parseSha256Sums(text, filename) {
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const m = /^([0-9a-fA-F]{64})\s+\*?(.+)$/.exec(line);
    if (!m) continue;
    if (basename(m[2].trim().replace(/\\/g, '/')) === filename) {
      return m[1].toLowerCase();
    }
  }
  return null;
}

async function fetchBuffer(url) {
  const res = await fetch(url, { redirect: 'follow' });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} downloading ${url}`);
  }
  return Buffer.from(await res.arrayBuffer());
}

/**
 * Stages prebuilt HarmonyOS `libcolorocket.so` binaries for each ABI.
 */
export async function stageOhosLibraries(options = {}) {
  const version = (
    options.version ||
    process.env.COLOROCKET_NATIVE_VERSION ||
    DEFAULT_NATIVE_VERSION
  )
    .trim()
    .replace(/^v/, '');
  const variant = (
    options.variant ||
    process.env.COLOROCKET_VARIANT ||
    DEFAULT_VARIANT
  )
    .trim()
    .toLowerCase();
  if (!SUPPORTED_VARIANTS.has(variant)) {
    throw new Error(
      `Unsupported COLOROCKET_VARIANT "${variant}". Expected one of: moxcms, lcms2, dual`
    );
  }
  const registry = (
    options.registry ||
    process.env.COLOROCKET_REGISTRY ||
    DEFAULT_REGISTRY
  )
    .trim()
    .replace(/\/+$/, '');
  const abis = options.abis || DEFAULT_ABIS;
  const outDir = resolve(options.outDir || 'entry/libs');
  const cacheRoot = resolveCacheDir(options.cacheDir);
  const offline =
    options.offline === true ||
    process.env.COLOROCKET_OFFLINE === '1' ||
    process.env.COLOROCKET_OFFLINE === 'true';

  let sumsText = null;
  const staged = {};

  for (const abi of abis) {
    const asset = `colorocket-v${version}-ohos-${abi}-${variant}.tar.gz`;
    const cacheDir = join(cacheRoot, `v${version}`, variant, `ohos-${abi}`);
    const cachedLib = join(cacheDir, 'libcolorocket.so');
    const markerFile = join(cacheDir, '.complete');

    let ready = false;
    if (existsSync(cachedLib) && existsSync(markerFile)) {
      const expectedLibHash = readFileSync(markerFile, 'utf8').trim().toLowerCase();
      const actualLibHash = sha256Buffer(readFileSync(cachedLib));
      if (expectedLibHash === actualLibHash) {
        ready = true;
      }
    }

    if (!ready) {
      if (offline) {
        throw new Error(
          `COLOROCKET_OFFLINE=1 and no verified OHOS cache at ${cacheDir}`
        );
      }
      if (sumsText === null) {
        const sumsUrl = `${registry}/v${version}/SHA256SUMS`;
        sumsText = (await fetchBuffer(sumsUrl)).toString('utf8');
      }
      const expectedSha = parseSha256Sums(sumsText, asset);
      if (!expectedSha) {
        throw new Error(`${asset} not found in SHA256SUMS`);
      }

      const archiveUrl = `${registry}/v${version}/${asset}`;
      const archiveBuf = await fetchBuffer(archiveUrl);
      const actualSha = sha256Buffer(archiveBuf);
      if (actualSha !== expectedSha) {
        throw new Error(
          `SHA-256 mismatch for ${asset}: expected ${expectedSha}, got ${actualSha}`
        );
      }

      mkdirSync(cacheDir, { recursive: true });
      const tmpArchive = join(cacheDir, `${asset}.tmp`);
      const tmpExtract = join(cacheDir, 'extract_tmp');
      try {
        writeFileSync(tmpArchive, archiveBuf);
        mkdirSync(tmpExtract, { recursive: true });
        execFileSync('tar', ['-xzf', tmpArchive, '-C', tmpExtract]);
        const candidates = [
          join(tmpExtract, 'lib', 'libcolorocket.so'),
          join(tmpExtract, 'libcolorocket.so'),
        ];
        const found = candidates.find((c) => existsSync(c));
        if (!found) {
          throw new Error(`libcolorocket.so not found inside ${asset}`);
        }
        copyFileSync(found, cachedLib);
        const libHash = sha256Buffer(readFileSync(cachedLib));
        writeFileSync(markerFile, `${libHash}\n`);
      } finally {
        rmSync(tmpArchive, { force: true });
        rmSync(tmpExtract, { recursive: true, force: true });
      }
    }

    const destDir = join(outDir, abi);
    mkdirSync(destDir, { recursive: true });
    const destLib = join(destDir, 'libcolorocket.so');
    copyFileSync(cachedLib, destLib);
    staged[abi] = destLib;
  }

  return staged;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const opts = {};
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--out-dir' && args[i + 1]) opts.outDir = args[++i];
    else if (args[i] === '--variant' && args[i + 1]) opts.variant = args[++i];
    else if (args[i] === '--version' && args[i + 1]) opts.version = args[++i];
    else if (args[i] === '--registry' && args[i + 1]) opts.registry = args[++i];
    else if (args[i] === '--cache-dir' && args[i + 1]) opts.cacheDir = args[++i];
  }
  stageOhosLibraries(opts)
    .then((staged) => {
      for (const [abi, path] of Object.entries(staged)) {
        console.log(`Staged OHOS ${abi}: ${path}`);
      }
    })
    .catch((err) => {
      console.error(err.message || err);
      process.exit(1);
    });
}
