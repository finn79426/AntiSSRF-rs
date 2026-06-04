pub mod cidr;
pub mod domains;
pub mod error;
pub mod ip_address_ranges;

pub use cidr::CIDRBlock;
pub use error::AntiSSRFError;

/// Result type alias for AntiSSRF operations.
pub type Result<T> = std::result::Result<T, AntiSSRFError>;
