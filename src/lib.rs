pub mod cidr;
pub mod domains;
pub mod error;
pub mod ip_address_ranges;
#[cfg(feature = "reqwest-integration")]
pub mod network;
pub mod policy;
pub mod uri_validator;

pub use cidr::CIDRBlock;
pub use error::AntiSSRFError;
pub use policy::{AntiSSRFPolicy, PolicyConfigOptions};
pub use uri_validator::URIValidator;

/// Result type alias for AntiSSRF operations.
pub type Result<T> = std::result::Result<T, AntiSSRFError>;
