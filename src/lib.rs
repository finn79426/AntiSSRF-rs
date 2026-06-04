pub mod cidr;
pub mod error;

pub use cidr::CIDRBlock;
pub use error::AntiSSRFError;

/// Result type alias for AntiSSRF operations.
pub type Result<T> = std::result::Result<T, AntiSSRFError>;
