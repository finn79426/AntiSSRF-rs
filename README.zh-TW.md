<div align="center">

# AntiSSRF-rs

[![Crates.io](https://img.shields.io/crates/v/antissrf-rs)](https://crates.io/crates/antissrf)
[![Docs.rs](https://docs.rs/antissrf/badge.svg)](https://docs.rs/antissrf-rs)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Rust](https://img.shields.io/badge/rust-2024%20edition-orange.svg)](https://blog.rust-lang.org/)

**Rust 實作版本的 [Microsoft AntiSSRF](https://microsoft.github.io/AntiSSRF/) — 專為防止伺服器端請求偽造（SSRF）攻擊而設計的安全函式庫。**

</div>

---

## 目錄

- [AntiSSRF-rs](#antissrf-rs)
  - [目錄](#目錄)
  - [專案簡介](#專案簡介)
  - [功能特性](#功能特性)
  - [架構](#架構)
  - [快速開始](#快速開始)
    - [1. 加入 `Cargo.toml`](#1-加入-cargotoml)
    - [2. 基本策略](#2-基本策略)
    - [3. 搭配 reqwest（DNS 層級 IP 驗證）](#3-搭配-reqwestdns-層級-ip-驗證)
    - [4. 搭配 reqwest\_middleware（標頭 + 協定驗證）](#4-搭配-reqwest_middleware標頭--協定驗證)
    - [5. 精細策略設定](#5-精細策略設定)
    - [6. 網域驗證](#6-網域驗證)
  - [策略設定選項](#策略設定選項)
  - [模組](#模組)
  - [執行測試](#執行測試)
  - [安全設計](#安全設計)
  - [授權條款](#授權條款)
  - [參考資料](#參考資料)

---

## 專案簡介

AntiSSRF-rs 是 Microsoft AntiSSRF 函式庫的 Rust 實作版本，專為防止**伺服器端請求偽造（SSRF）**攻擊而設計。它透過可設定的安全策略驗證每一筆對外網路請求，並與 [`reqwest`](https://docs.rs/reqwest) 及 [`reqwest-middleware`](https://docs.rs/reqwest-middleware) 無縫整合，提供 DNS 層級 IP 封鎖、標頭驗證、協定強制執行，以及重新導向鏈的逐跳驗證。

## 功能特性

| 功能 | 說明 |
|---------|-------------|
| **IP 封鎖** | 使用 CIDR 範圍封鎖內部與敏感 IP 位址（本機、私有網路、雲端中繼資料服務） |
| **IPv6 正規化** | 自動將 IPv4 對應至 IPv6-mapped 位址（`::ffff:`），確保 CIDR 比對一致性 |
| **標頭強制執行** | 要求特定標頭（例如 `X-Forwarded-For`）並拒絕危險標頭 |
| **協定控管** | 拒絕對不信任端點使用明文 HTTP |
| **重新導向驗證** | 對重新導向鏈的每一跳重新執行相同策略驗證 |
| **網域驗證** | 比對 URL 與信任網域（支援子網域）及 Azure 服務端點 |
| **不可變策略** | 策略首次使用後即鎖定，防止執行階段竄改 |
| **可選網路層** | 核心函式庫零網路依賴；`reqwest-integration` 功能啟用 HTTP 用戶端支援 |

## 架構

```
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────────┐
│    策略層       │────▶│    驗證層       │────▶│    網路層         │
│   policy.rs     │     │ uri_validator.rs │     │    network.rs       │
├─────────────────┤     ├──────────────────┤     ├─────────────────────┤
│ • IP 允許/拒絕 │     │ • 網域檢查      │     │ • reqwest 解析器   │
│ • 標頭規則      │     │ • 子網域比對    │     │ • 標頭注入         │
│ • 協定控管      │     │ • Azure 網域    │     │ • 重新導向檢查     │
│ • 編輯鎖定      │     │ • Punycode      │     │                     │
└─────────────────┘     └──────────────────┘     └─────────────────────┘
```

## 快速開始

### 1. 加入 `Cargo.toml`

```toml
[dependencies]
antissrf = "0.1"
```

或明確控制功能：

```toml
[dependencies]
# 僅核心（無 HTTP 用戶端依賴）
antissrf = { version = "0.1", default-features = false }

# 完整 reqwest 整合（預設）
antissrf = { version = "0.1", features = ["reqwest-integration"] }
```

### 2. 基本策略

```rust
use antissrf::{AntiSSRFPolicy, PolicyConfigOptions};

// 封鎖所有已知危險 IP（IMDS、WireServer、私有網路等）
let policy = AntiSSRFPolicy::new(PolicyConfigOptions::ExternalOnlyLatest);
```

### 3. 搭配 reqwest（DNS 層級 IP 驗證）

```rust
use antissrf::{AntiSSRFPolicy, PolicyConfigOptions};
use antissrf::network::reqwest_integration::AntiSSRFClientBuilder;

let policy = AntiSSRFPolicy::new(PolicyConfigOptions::ExternalOnlyLatest);
let client = AntiSSRFClientBuilder::new(policy)
    .timeout(std::time::Duration::from_secs(30))
    .build()
    .expect("Client should build");
```

### 4. 搭配 reqwest_middleware（標頭 + 協定驗證）

```rust
use antissrf::{AntiSSRFPolicy, PolicyConfigOptions};
use antissrf::network::reqwest_integration::AntiSSRFMiddleware;
use reqwest_middleware::ClientBuilder;

let policy = AntiSSRFPolicy::new(PolicyConfigOptions::ExternalOnlyLatest);
let middleware = AntiSSRFMiddleware::new(policy);

let client = ClientBuilder::new(reqwest::Client::new())
    .with(middleware)
    .build();
```

### 5. 精細策略設定

```rust
use antissrf::{AntiSSRFPolicy, PolicyConfigOptions, AntiSSRFError};

let mut policy = AntiSSRFPolicy::new(PolicyConfigOptions::ExternalOnlyLatest);

// 允許清單優先於拒絕清單
policy.add_allowed_addresses(&["10.0.0.0/24"])?;

// 要求特定標頭
policy.add_required_headers(&["x-request-id"])?;

// 拒絕危險標頭
policy.add_denied_headers(&["x-forwarded-host", "x-http-host-override"])?;

// 封鎖明文 HTTP
policy.set_allow_plaintext_http(false)?;

// 驗證對外請求
let mut headers = vec![
    ("x-request-id".to_string(), "abc123".to_string()),
];
let allowed = policy.validate_request("https:", &mut headers)?;
assert!(allowed);
```

### 6. 網域驗證

```rust
use antissrf::uri_validator;

// 檢查 URL 是否在信任網域（支援子網域）
assert!(uri_validator::in_domain("https://api.example.com/path", &["example.com"]));

// Azure Key Vault 網域驗證
assert!(uri_validator::in_azure_key_vault_domain("https://myvault.vault.azure.net"));

// 拒絕包含 '--' 的主機名稱（Azure 命名限制）
assert!(!uri_validator::in_azure_key_vault_domain("https://my--vault.vault.azure.net"));
```

## 策略設定選項

| 選項 | 行為 |
|--------|----------|
| `None` | 無限制 — 允許所有請求 |
| `InternalOnly` | 封鎖外部 IP（拒絕所有未指定項目） |
| `ExternalOnlyV1` | 封鎖 IMDS + WireServer + 特殊範圍（v1 封鎖清單） |
| `ExternalOnlyLatest` | 等同 V1 — 最新建議封鎖清單的別名 |

## 模組

| 模組 | 用途 |
|--------|---------|
| [`error`](https://docs.rs/antissrf/latest/antissrf/error/) | 錯誤類型（`AntiSSRFError`） |
| [`cidr`](https://docs.rs/antissrf/latest/antissrf/cidr/) | CIDR 區塊解析與 IP 包含檢查 |
| [`ip_address_ranges`](https://docs.rs/antissrf/latest/antissrf/ip_address_ranges/) | 預定義特殊 IP 範圍（IMDS、WireServer、本機迴路等） |
| [`domains`](https://docs.rs/antissrf/latest/antissrf/domains/) | Azure 服務網域清單（Key Vault、Storage） |
| [`uri_validator`](https://docs.rs/antissrf/latest/antissrf/uri_validator/) | URL 與網域驗證工具 |
| [`policy`](https://docs.rs/antissrf/latest/antissrf/policy/) | 策略設定與執行階段強制執行 |
| [`network`](https://docs.rs/antissrf/latest/antissrf/network/) | reqwest 整合（解析器 + 中介軟體 + 用戶端建構器） |

## 執行測試

```bash
# 核心測試（無網路依賴）
cargo test --lib

# 啟用 reqwest 整合（預設功能）
cargo test --features reqwest-integration

# 所有測試並顯示輸出
cargo test --features reqwest-integration -- --nocapture

# 文件測試
cargo test --doc
```

## 安全設計

- **評估順序**：允許清單 → `deny_all_unspecified_ips` → 拒絕清單。允許清單中的 IP 一律放行，即使同時出現在拒絕清單中。
- **IPv6 正規化**：所有 IPv4 位址在 CIDR 檢查前對應為 `::ffff:<ipv4>`。IPv4 `/24` 對應為 IPv6-mapped `/120`（前置碼長度加 96）。
- **不區分大小寫的標頭**：標頭名稱不區分大小寫比對；標頭值區分大小寫。
- **編輯鎖定**：策略首次用於驗證後即變為不可變，防止執行階段竄改。
- **重新導向重新驗證**：重新導向鏈的每一跳都會針對相同策略重新驗證，防止開放重新導向繞過。

## 授權條款

MIT — 詳見 [LICENSE](LICENSE)。

## 參考資料

- [Microsoft AntiSSRF 文件](https://microsoft.github.io/AntiSSRF/)
- [OWASP SSRF 預防速查表](https://cheatsheetseries.owasp.org/cheatsheets/Server_Side_Request_Forgery_Prevention_Cheat_Sheet.html)
- [CWE-918：伺服器端請求偽造](https://cwe.mitre.org/data/definitions/918.html)
