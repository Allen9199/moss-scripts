#!/bin/bash
# Daily AI News - TTS Version (Podcast API 临时不可用)
# Runs at 8 AM daily

export LISTENHUB_API_KEY="lh_sk_69a4397aafa0e15d75dacced_5929f93b25f4e895f3c0b0cee650f9b572bdaccf7cf7cec7"

SCRIPTS="/root/.openclaw/workspace/skills/listenhub-ai/scripts"
LOG_FILE="/root/.openclaw/workspace/cron/daily-content.log"
WEBHOOK_URL="https://open.feishu.cn/open-apis/bot/v2/hook/92dc5584-5511-4875-a5a0-071c7c944b4e"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

send_feishu() {
    local message="$1"
    curl -s -X POST "$WEBHOOK_URL" \
        -H "Content-Type: application/json" \
        -d "{\"msg_type\": \"text\", \"content\": {\"text\": \"$message\"}}"
}

log "=== Starting daily content generation ==="

# News content (shorter for TTS)
NEWS="今日AI十大动态。1，OpenClaw发布重大更新，支持外部Secrets管理和ACPThread-bound agents。2，NVIDIA第四季度营收681亿美元，创历史新高，数据中心业务贡献623亿美元。3，华为在MWC2026发布AI原生智能运维方案。4，微软发布2026年AI七大趋势，AI将参与科学发现。5，UC发布AI专家关注的11件事。6，Fortune报道AI恐慌导致市场暴跌，白领面临失业风险。7，纽约时报称AI竞争激烈，Anthropic和DeepSeek崛起。8，CNBC称AI级别升级，缺乏安全护栏。9，Citadel Securities发布2026全球情报危机报告。10，联合国创建新的AI科学咨询小组。"

# Create TTS (fallback since podcast API is down)
log "Step 1: Creating TTS..."
RESULT=$($SCRIPTS/create-tts.sh --type text --content "$NEWS" --language zh --mode direct --speakers suzhe-45bbbe54 2>&1)
EPISODE_ID=$(echo "$RESULT" | grep -o '"episodeId":"[^"]*"' | cut -d'"' -f4)

if [ -z "$EPISODE_ID" ]; then
    log "Error: Failed to create TTS. Result: $RESULT"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：无法创建TTS任务
时间：$(date '+%Y-%m-%d %H:%M:%S')
详情：$RESULT

请检查脚本配置！"
    send_feishu "$MESSAGE"
    exit 1
fi

log "TTS created: $EPISODE_ID"

# Wait for TTS
$SCRIPTS/check-status.sh --episode "$EPISODE_ID" --type flow-speech --wait --timeout 300 >> "$LOG_FILE" 2>&1
CHECK_STATUS=$?

# Get audio URL
STATUS_RESPONSE=$(curl -s "https://api.marswave.ai/openapi/v1/flow-speech/episodes/${EPISODE_ID}" \
    -H "Authorization: Bearer ${LISTENHUB_API_KEY}")
PROCESS_STATUS=$(echo "$STATUS_RESPONSE" | jq -r '.data.processStatus // "unknown"')
AUDIO_URL=$(echo "$STATUS_RESPONSE" | jq -r '.data.audioUrl // empty')
FAIL_CODE=$(echo "$STATUS_RESPONSE" | jq -r '.data.failCode // empty')

if [ "$PROCESS_STATUS" != "success" ] || [ -z "$AUDIO_URL" ]; then
    log "Error: TTS generation failed. Status: $PROCESS_STATUS, FailCode: $FAIL_CODE"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：TTS生成失败
时间：$(date '+%Y-%m-%d %H:%M:%S')
状态：$PROCESS_STATUS
错误码：$FAIL_CODE

请检查ListenHub服务状态！"
    send_feishu "$MESSAGE"
    exit 1
fi

log "TTS ready: $AUDIO_URL"

# Send success message to Feishu
log "Step 2: Sending to Feishu..."

MESSAGE="📻 每日AI资讯播客（$(date '+%m月%d日')）

🎧 语音播报：$AUDIO_URL

📝 摘要：

1️⃣ OpenClaw更新：增强Secrets管理和ACP/Thread-bound agents支持

2️⃣ NVIDIA财报：Q4营收681亿美元创历史新高，数据中心贡献623亿美元

3️⃣ 华为MWC：发布AI原生智能运维方案

4️⃣ 微软趋势：发布2026七大趋势，AI将参与科学发现

5️⃣ UC专家关注：列出11项AI关键发展

6️⃣ 市场恐慌：AI失业担忧导致股市暴跌

7️⃣ 竞争格局：Anthropic和DeepSeek崛起

8️⃣ 安全护栏：AI级别升级，缺乏安全护栏

9️⃣ 全球情报：Citadel发布2026 AI情报危机报告

🔟 联合国治理：创建AI科学咨询小组

---
💡 提示：使用TTS语音生成"

send_feishu "$MESSAGE"
log "=== Done ==="
