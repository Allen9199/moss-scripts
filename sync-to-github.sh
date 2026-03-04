#!/bin/bash
# Sync scripts to GitHub - runs daily at 1 AM
# 需要设置环境变量: GITHUB_TOKEN

SCRIPT_DIR="/root/.openclaw/workspace/github/moss-scripts"
SOURCE_DIR="/root/.openclaw/workspace/cron"
LOG_FILE="/root/.openclaw/workspace/cron/sync-github.log"
WEBHOOK_URL="https://open.feishu.cn/open-apis/bot/v2/hook/92dc5584-5511-4875-a5a0-071c7c944b4e"

# 从环境变量获取 GitHub Token
GIT_TOKEN="${GITHUB_TOKEN:-}"

if [ -z "$GIT_TOKEN" ]; then
    echo "Error: GITHUB_TOKEN environment variable not set"
    exit 1
fi

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

send_feishu() {
    local message="$1"
    curl -s -X POST "$WEBHOOK_URL" \
        -H "Content-Type: application/json" \
        -d "{\"msg_type\": \"text\", \"content\": {\"text\": \"$message\"}}"
}

log "=== Starting GitHub sync ==="

# Copy latest scripts (exclude logs)
cp "$SOURCE_DIR/daily-content.sh" "$SCRIPT_DIR/" 2>&1 || log "Warning: daily-content.sh not found"
cp "$SOURCE_DIR/send-to-feishu.sh" "$SCRIPT_DIR/" 2>&1 || log "Warning: send-to-feishu.sh not found"
cp "$SOURCE_DIR/upload-image.sh" "$SCRIPT_DIR/" 2>&1 || log "Warning: upload-image.sh not found"

if [ -f "$SOURCE_DIR/content-factory.md" ]; then
    cp "$SOURCE_DIR/content-factory.md" "$SCRIPT_DIR/"
fi

cd "$SCRIPT_DIR"

# Check if there are changes
if git diff --quiet && git diff --cached --quiet; then
    log "No changes to sync"
    MESSAGE="🔄 GitHub同步 - 无需更新

📅 时间：$(date '+%Y-%m-%d %H:%M')
📁 仓库：Allen9199/moss-scripts
💡 脚本无变化，无需推送"
    send_feishu "$MESSAGE"
    exit 0
fi

# Add and commit
git add .
git commit -m "Sync: $(date '+%Y-%m-%d %H:%M')" 2>&1

# Set remote with token
git remote remove origin 2>/dev/null
git remote add origin "https://Allen9199:${GIT_TOKEN}@github.com/Allen9199/moss-scripts.git"

# Push
PUSH_RESULT=$(git push origin main 2>&1)

if [ $? -eq 0 ]; then
    log "=== Sync complete ==="
    MESSAGE="✅ GitHub同步成功

📅 时间：$(date '+%Y-%m-%d %H:%M')
📁 仓库：Allen9199/moss-scripts
🔗 https://github.com/Allen9199/moss-scripts"
    send_feishu "$MESSAGE"
else
    log "Error: $PUSH_RESULT"
    MESSAGE="❌ GitHub同步失败

📅 时间：$(date '+%Y-%m-%d %H:%M')
📁 仓库：Allen9199/moss-scripts
❌ 错误：$PUSH_RESULT

请检查Token或网络连接！"
    send_feishu "$MESSAGE"
    exit 1
fi
