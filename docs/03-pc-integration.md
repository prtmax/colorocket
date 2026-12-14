# 03 — Desktop / PC Integration (C, Python, Go, .NET)

## Library Placement

Place `libcolorocket.so` (Linux), `libcolorocket.dylib` (macOS), or `colorocket.dll` (Windows) in your application directory or system library path. If using the default profile lookup without overriding `opt.dst_profile`, place `profiles/cmy_device.icm` alongside the shared library.

## Python (`ctypes`)

```python
from colorocket import ColorocketEngine, ColorocketOptions, IccBackend, PixelFormat

opts = ColorocketOptions(dst_profile="assets/default/v1/profiles/cmy_device.icm")
with ColorocketEngine(opts, backend=IccBackend.DEFAULT) as engine:
    planes, w, h = engine.run_ex(rgba_bytes, width, height, stride=stride, pixel_format=PixelFormat.RGBA8)
```

Environment variables:
- `COLOROCKET_REGISTRY`: release download mirror base URL (default `https://github.com/prtmax/colorocket/releases/download`)
- `COLOROCKET_AUTO_DOWNLOAD=1`: automatically download & SHA-256 verify `libcolorocket` into `~/.cache/colorocket` when not found locally
- `COLOROCKET_CACHE_DIR`: override local binary cache directory
- `COLOROCKET_LIB_PATH`: explicit path to `libcolorocket.so` / `libcolorocket.dylib` / `colorocket.dll`
- `COLOROCKET_LIB_DIR`: directory containing the shared library

## Go (`cgo`)

```go
opts := colorocket.DefaultOptions()
opts.DstProfile = "assets/default/v1/profiles/cmy_device.icm"

engine, err := colorocket.NewEngineWithBackend(opts, nil, nil, colorocket.BackendDefault)
if err != nil {
    log.Fatal(err)
}
defer engine.Close()

planes, w, h, err := engine.Run(rgbBytes, width, height)
```

## .NET / C# (`DllImport`)

```csharp
using Colorocket;

var opts = new ColorocketOptions { DstProfile = "assets/default/v1/profiles/cmy_device.icm" };
using var engine = new ColorocketEngine(opts, backend: IccBackend.Default);
var (planes, width, height) = engine.Run(rgbBytes, inWidth, inHeight);
```

## CMake (C / C++)

```cmake
add_subdirectory(path/to/colorocket/c colorocket_sdk)
target_link_libraries(my_app PRIVATE colorocket::colorocket)
```

Pass `-DCOLOROCKET_LIB_DIR=/path/to/lib` when configuring CMake.
