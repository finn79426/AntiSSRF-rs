#!/usr/bin/env bash
# sync-to-microsoft.sh
# 一鍵將 AntiSSRF-rs 的內容同步到 finn79426/AntiSSRF fork 的 feature/rust branch
# 用於開 PR 到 microsoft/AntiSSRF
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FORK_REMOTE="fork"
FEATURE_BRANCH="feature/rust"

echo "=== AntiSSRF-rs → Microsoft/AntiSSRF sync ==="
echo "Source: $REPO_ROOT"
echo "Target remote: $FORK_REMOTE ($FEATURE_BRANCH)"
echo ""

cd "$REPO_ROOT"

# 確認 fork remote 存在
if ! git remote | grep -q "^fork$"; then
    echo "ERROR: 'fork' remote not found."
    echo "Run: git remote add fork https://github.com/finn79426/AntiSSRF.git"
    exit 1
fi

# 確保本地 main 是最新的
git checkout main
git status

# 建立 orphan branch（不繼承歷史，因為 target 是 monorepo 的 rust/ 子目錄）
if git show-ref --verify --quiet "refs/heads/$FEATURE_BRANCH"; then
    echo "Deleting existing local $FEATURE_BRANCH..."
    git branch -D "$FEATURE_BRANCH"
fi

git checkout --orphan "$FEATURE_BRANCH"

# 建立目錄結構
mkdir -p rust/src rust/tests rust/scripts

# 複製 Rust 原始碼到 rust/ 子目錄
cp Cargo.toml Cargo.lock rust/
cp -r src/* rust/src/
cp -r tests/* rust/tests/

# 複製 scripts 到根目錄 scripts/
cp scripts/build-domains-rust.sh scripts/
cp scripts/build-ip-ranges-rust.sh scripts/

# 可選：寫一個簡短的 rust/README.md
cat > rust/README.md << 'EOF'
# AntiSSRF — Rust Implementation

Rust port of [Microsoft AntiSSRF](https://github.com/microsoft/AntiSSRF).

- **Full repository & docs:** [finn79426/AntiSSRF-rs](https://github.com/finn79426/AntiSSRF-rs)
- **crates.io:** `cargo add antissrf`
- **docs.rs:** https://docs.rs/antissrf

This directory is maintained as a subtree sync from the standalone Rust repository.
EOF

# 只 stage 需要的檔案
git add rust/
git add scripts/build-domains-rust.sh scripts/build-ip-ranges-rust.sh

# 提交
git commit -m "feat(rust): add Rust implementation of AntiSSRF

Includes:
- Core SSRF prevention policy engine (CIDR, IP ranges, headers, schemes)
- reqwest middleware integration with redirect re-validation
- Comprehensive rustdoc and bilingual README
- Integration tests for bypass scenarios
- Build scripts to regenerate constants from upstream config/"

echo ""
echo "=== Sync complete ==="
echo "Local branch: $FEATURE_BRANCH"
echo ""
echo "To push and open PR:"
echo "  git push -u fork $FEATURE_BRANCH"
echo "  # Then open PR at: https://github.com/microsoft/AntiSSRF/compare"
echo ""
