pip install -q -U ddgs
apt-get update -qq && apt-get install -y -qq zstd git jq w3m curl

# 1. Ollamaインストール＆起動（T4 16GB最適化・コンテキスト 10116・高精度キャッシュ）
S="/"
curl -fsSL "https:${S}${S}ollama.com${S}install.sh" | sh
pkill ollama || true
sleep 2
OLLAMA_FLASH_ATTENTION=1 OLLAMA_KV_CACHE_TYPE=q8_0 OLLAMA_CONTEXT_LENGTH=10116 ollama serve > ~/ollama.log 2>&1 &
sleep 5

# 2. Mistral Small 3.2 24B（検閲解除・Vision画像認識・Function Calling統合版）をダウンロード
MODEL="huihui_ai${S}mistral-small3.2-abliterated:24b"
ollama pull "$MODEL"

# 3. aichat & argc ビルド済みバイナリを爆速インストール（URL崩れ防止 S="/" 使用）
mkdir -p ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"

AICHAT_URL=$(curl -s "https:${S}${S}api.github.com${S}repos${S}sigoden${S}aichat${S}releases${S}latest" | jq -r '.assets[] | select(.name | test("x86_64-unknown-linux-musl.tar.gz")) | .browser_download_url')
curl -fsSL "$AICHAT_URL" | tar -xz -C ~/.local/bin

ARGC_URL=$(curl -s "https:${S}${S}api.github.com${S}repos${S}sigoden${S}argc${S}releases${S}latest" | jq -r '.assets[] | select(.name | test("x86_64-unknown-linux-musl.tar.gz")) | .browser_download_url')
curl -fsSL "$ARGC_URL" | tar -xz -C ~/.local/bin
chmod +x ~/.local/bin/aichat ~/.local/bin/argc

# 4. 自律ツール実行用の公式ツールセット配置＆ビルド
mkdir -p ~/.config/aichat
rm -rf ~/.config/aichat/functions
git clone --depth 1 "https:${S}${S}github.com${S}sigoden${S}llm-functions.git" ~/.config/aichat/functions
(
  cd ~/.config/aichat/functions
  ls tools/ | grep -E '^(execute_command|fs_|fetch_url)' > tools.txt
  argc build
)

# 5. aichat 完全版設定（Mistral 3.2 24B ＋ 10116記憶 ＋ Vision画像認識 ＋ 自律実行）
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
        max_input_tokens: 10116
        supports_function_calling: true
        supports_vision: true
EOF

# 6. Web検索コマンド（検索件数8件）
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
