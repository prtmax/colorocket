use thiserror::Error;

/// Unified status/error codes returned by the `libcolorocket` C ABI (`COLOROCKET_OK` / `COLOROCKET_E_*`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(i32)]
pub enum StatusCode {
    Ok = 0,
    Arg = 1,
    Buffer = 2,
    Config = 3,
    Run = 4,
    Io = 5,
    Codec = 6,
}

impl StatusCode {
    pub fn from_raw(code: i32) -> Option<Self> {
        match code {
            0 => Some(Self::Ok),
            1 => Some(Self::Arg),
            2 => Some(Self::Buffer),
            3 => Some(Self::Config),
            4 => Some(Self::Run),
            5 => Some(Self::Io),
            6 => Some(Self::Codec),
            _ => None,
        }
    }
}

/// Errors returned by the `colorocket` Rust SDK.
#[derive(Debug, Error)]
pub enum Error {
    #[error("colorocket ABI error ({code:?}): {message}")]
    Abi {
        code: Option<StatusCode>,
        raw_code: i32,
        message: String,
    },

    #[error("invalid argument: {0}")]
    InvalidArgument(String),

    #[cfg(not(target_arch = "wasm32"))]
    #[error("failed to load shared library '{path}': {source}")]
    LibraryLoad {
        path: String,
        #[source]
        source: libloading::Error,
    },

    #[cfg(not(target_arch = "wasm32"))]
    #[error("failed to resolve symbol '{symbol}': {source}")]
    SymbolLoad {
        symbol: &'static str,
        #[source]
        source: libloading::Error,
    },

    #[error("registry error: {0}")]
    Registry(String),

    #[cfg(target_arch = "wasm32")]
    #[error("wasm bridge error: {0}")]
    Wasm(String),

    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),
}

pub type Result<T> = std::result::Result<T, Error>;
