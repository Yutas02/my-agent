pip install -q -U ddgs
if command -v apt-get >/dev/null; then
  apt-get update -qq && apt-get install -y -qq zstd git jq w3m curl
elif command -v pkg >/dev/null; then
  pkg update -y && pkg install -y zstd git jq w3m curl python
fi

# 1. Ollamaインストール＆起動（24B Dense限界チューニング・10K記憶・高精度キャッシュ）
S="/"
curl -fsSL "https:${S}${S}ollama.com${S}install.sh" | sh
pkill ollama || true
sleep 2
OLLAMA_FLASH_ATTENTION=1 OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_CONTEXT_LENGTH=10240 ollama serve > ~/ollama.log 2>&1 &
sleep 5

# 2. Mistral Small 3 24B（検閲解除・Dense・ツールパーサー内蔵済み）をダウンロード
MODEL="huihui_ai${S}mistral-small-abliterated:24b"
ollama pull "$MODEL"

# 3. aichat & argc ビルド済みバイナリを秒速インストール
mkdir -p ~/.local/bin /tmp/bins
export PATH="$HOME/.local/bin:$PATH"

AICHAT_URL=$(curl -s "https:${S}${S}api.github.com${S}repos${S}sigoden${S}aichat${S}releases${S}latest" | jq -r '.assets[] | select(.name | test("x86_64-unknown-linux-musl.tar.gz")) | .browser_download_url')
curl -fsSL "$AICHAT_URL" | tar -xz -C /tmp/bins

ARGC_URL=$(curl -s "https:${S}${S}api.github.com${S}repos${S}sigoden${S}argc${S}releases${S}latest" | jq -r '.assets[] | select(.name | test("x86_64-unknown-linux-musl.tar.gz")) | .browser_download_url')
curl -fsSL "$ARGC_URL" | tar -xz -C /tmp/bins

find /tmp/bins -type f \( -name "aichat" -o -name "argc" \) -exec mv {} ~/.local/bin/ \;
chmod +x ~/.local/bin/aichat ~/.local/bin/argc
rm -rf /tmp/bins

# 4. 自律ツール実行用の公式ツールセット配置＆ビルド
mkdir -p ~/.config/aichat
rm -rf ~/.config/aichat/functions
git clone --depth 1 "https:${S}${S}github.com${S}sigoden${S}llm-functions.git" ~/.config/aichat/functions
(
  cd ~/.config/aichat/functions
  ls tools/ | grep -E '^(execute_command|fs_|fetch_url)' > tools.txt
  argc build
)

# 5. aichat 最終決定版設定（Mistral 24B ＋ 10K記憶 ＋ 自律実行）
cat << EOF > ~/.config/aichat/config.yaml
model: ollama:${MODEL}
temperature: 0.2
function_calling: true
use_tools: execute_command,fs_write,fs_cat,fs_ls,fs_mkdir,fetch_url_via_curl,fetch_url_via_jina
clients:
  - type: openai-compatible
    name: ollama
    api_base: http:${S}${S}127.0.0.1:11434${S}v1
    api_key: ollama
    models:
      - name: ${MODEL}
        max_input_tokens: 10240
        supports_function_calling: true
EOF

# 6. 無料Web検索コマンド（検索件数8件）
cat << 'EOF' > /usr/local/bin/websearch
#!/usr/bin/env python3
import sys
from ddgs import DDGS
for r in DDGS().text(" ".join(sys.argv[1:]), max_results=8):
    print(f"- {r['title']} ({r['href']}): {r['body']}")
EOF
chmod +x /usr/local/bin/websearch

# 7. エージェントモードで即起動！
aichat --role %functions%
