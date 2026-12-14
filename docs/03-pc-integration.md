# 03 — Desktop / PC Integration (C, Python, Go, .NET)

## Library Placement

Place `libcolorful.so` (Linux), `libcolorful.dylib` (macOS), or `colorful.dll` (Windows) in your application directory or system library path. If using the default profile lookup without overriding `opt.dst_profile`, place `profiles/cmy_device.icm` alongside the shared library.

## Python (`ctypes`)

```python
from colorful import ColorfulEngine, ColorfulOptions, IccBackend, PixelFormat

opts = ColorfulOptions(dst_profile="assets/default/v1/profiles/cmy_device.icm")
with ColorfulEngine(opts, backend=IccBackend.DEFAULT) as engine:
    planes, w, h = engine.run_ex(rgba_bytes, width, height, stride=stride, pixel_format=PixelFormat.RGBA8)
```

Environment variables:
- `COLORFUL_REGISTRY`: release download mirror base URL (default `https://github.com/prtmax/colorful/releases/download`)
- `COLORFUL_AUTO_DOWNLOAD=1`: automatically download & SHA-256 verify `libcolorful` into `~/.cache/colorful` when not found locally
- `COLORFUL_CACHE_DIR`: override local binary cache directory
- `COLORFUL_LIB_PATH`: explicit path to `libcolorful.so` / `libcolorful.dylib` / `colorful.dll`
- `COLORFUL_LIB_DIR`: directory containing the shared library

## Go (`cgo`)

```go
opts := colorful.DefaultOptions()
opts.DstProfile = "assets/default/v1/profiles/cmy_device.icm"

engine, err := colorful.NewEngineWithBackend(opts, nil, nil, colorful.BackendDefault)
if err != nil {
    log.Fatal(err)
}
defer engine.Close()

planes, w, h, err := engine.Run(rgbBytes, width, height)
```

## .NET / C# (`DllImport`)

```csharp
using Prtmax.Colorful;

var opts = new ColorfulOptions { DstProfile = "assets/default/v1/profiles/cmy_device.icm" };
using var engine = new ColorfulEngine(opts, backend: IccBackend.Default);
var (planes, width, height) = engine.Run(rgbBytes, inWidth, inHeight);
```

## CMake (C / C++)

```cmake
add_subdirectory(path/to/colorful/c colorful_sdk)
target_link_libraries(my_app PRIVATE colorful::colorful)
```

Pass `-DCOLORFUL_LIB_DIR=/path/to/lib` when configuring CMake.
