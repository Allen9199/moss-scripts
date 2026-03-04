#!/bin/bash
# Daily AI News - 鲁棒性优化版
# Runs at 8 AM daily

set -euo pipefail

# ========== 配置 ==========
export LISTENHUB_API_KEY="lh_sk_69a4397aafa0e15d75dacced_5929f93b25f4e895f3c0b0cee650f9b572bdaccf7cf7cec7"

SCRIPTS="/root/.openclaw/workspace/skills/listenhub-ai/scripts"
LOG_FILE="/root/.openclaw/workspace/cron/daily-content.log"
WEBHOOK_URL="https://open.feishu.cn/open-apis/bot/v2/hook/92dc5584-5511-4875-a5a0-071c7c944b4e"

# 重试配置
MAX_RETRIES=3
RETRY_DELAY=5

# ========== 函数 ==========
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR: $1" | tee -a "$LOG_FILE"
}

# 带重试的飞书发送
send_feishu() {
    local message="$1"
    local attempt=1
    
    while [ $attempt -le $MAX_RETRIES ]; do
        log "发送飞书消息 (尝试 $attempt/$MAX_RETRIES)..."
        
        local response
        response=$(curl -s -X POST "$WEBHOOK_URL" \
            -H "Content-Type: application/json" \
            -d "{\"msg_type\": \"text\", \"content\": {\"text\": \"$message\"}}" \
            --connect-timeout 10 \
            --max-time 30 \
            2>&1) || true
            
        local code
        code=$(echo "$response" | jq -r '.code // -1')
        
        if [ "$code" = "0" ]; then
            log "飞书消息发送成功"
            return 0
        else
            log_error "飞书返回错误: $response"
            if [ $attempt -lt $MAX_RETRIES ]; then
                log "等待 ${RETRY_DELAY}s 后重试..."
                sleep $RETRY_DELAY
            fi
        fi
        
        attempt=$((attempt + 1))
    done
    
    log_error "飞书消息发送失败，已重试 $MAX_RETRIES 次"
    return 1
}

# 检查命令是否存在
check_command() {
    if ! command -v "$1" &> /dev/null; then
        log_error "命令 $1 不存在"
        return 1
    fi
    return 0
}

# ========== 主流程 ==========
log "=== 开始每日AI资讯播客生成 ==="

# 前置检查
check_command curl || exit 1
check_command jq || exit 1
[ -d "$SCRIPTS" ] || { log_error "脚本目录不存在: $SCRIPTS"; exit 1; }

# News content
NEWS="今日AI十大动态。1，OpenClaw发布重大更新，支持外部Secrets管理和ACPThread-bound agents。2，NVIDIA第四季度营收681亿美元，创历史新高，数据中心业务贡献623亿美元。3，华为在MWC2026发布AI原生智能运维方案。4，微软发布2026年AI七大趋势，AI将参与科学发现。5，UC发布AI专家关注的11件事。6，Fortune报道AI恐慌导致市场暴跌，白领面临失业风险。7，纽约时报称AI竞争激烈，Anthropic和DeepSeek崛起。8，CNBC称AI级别升级，缺乏安全护栏。9，Citadel Securities发布2026全球情报危机报告。10，联合国创建新的AI科学咨询小组。"

# Step 1: 创建TTS
log "Step 1: 创建TTS..."

RESULT=$($SCRIPTS/create-tts.sh --type text --content "$NEWS" --language zh --mode direct --speakers suzhe-45bbbe54 2>&1) || {
    log_error "TTS创建脚本执行失败: $RESULT"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：无法创建TTS任务
时间：$(date '+%Y-%m-%d %H:%M:%S')
详情：脚本执行失败

请检查脚本配置！"
    send_feishu "$MESSAGE" || true
    exit 1
}

EPISODE_ID=$(echo "$RESULT" | grep -o '"episodeId":"[^"]*"' | cut -d'"' -f4)

if [ -z "$EPISODE_ID" ]; then
    log_error "无法解析TTS任务ID: $RESULT"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：无法创建TTS任务
时间：$(date '+%Y-%m-%d %H:%M:%S')
详情：无法解析Episode ID

返回：$RESULT"
    send_feishu "$MESSAGE" || true
    exit 1
fi

log "TTS任务创建成功: $EPISODE_ID"

# Step 2: 等待TTS生成
log "Step 2: 等待TTS生成 (超时5分钟)..."

if ! $SCRIPTS/check-status.sh --episode "$EPISODE_ID" --type flow-speech --wait --timeout 300 >> "$LOG_FILE" 2>&1; then
    log_error "TTS状态检查失败"
fi

# Step 3: 获取音频URL
log "Step 3: 获取音频URL..."

STATUS_RESPONSE=$(curl -s --connect-timeout 10 --max-time 30 \
    "https://api.marswave.ai/openapi/v1/flow-speech/episodes/${EPISODE_ID}" \
    -H "Authorization: Bearer ${LISTENHUB_API_KEY}") || {
    log_error "获取TTS状态请求失败"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：无法获取TTS状态
时间：$(date '+%Y-%m-%d %H:%M:%S')
详情：API请求失败

请检查网络或API服务！"
    send_feishu "$MESSAGE" || true
    exit 1
}

PROCESS_STATUS=$(echo "$STATUS_RESPONSE" | jq -r '.data.processStatus // "unknown"')
AUDIO_URL=$(echo "$STATUS_RESPONSE" | jq -r '.data.audioUrl // empty')
FAIL_CODE=$(echo "$STATUS_RESPONSE" | jq -r '.data.failCode // empty')

log "TTS状态: $PROCESS_STATUS, 音频: $AUDIO_URL"

if [ "$PROCESS_STATUS" != "success" ] || [ -z "$AUDIO_URL" ]; then
    log_error "TTS生成失败 - 状态: $PROCESS_STATUS, 错误码: $FAIL_CODE"
    MESSAGE="📻 每日AI资讯播客 - 生成失败

❌ 错误：TTS生成失败
时间：$(date '+%Y-%m-%d %H:%M:%S')
状态：$PROCESS_STATUS
错误码：$FAIL_CODE

请检查ListenHub服务状态！"
    send_feishu "$MESSAGE" || true
    exit 1
fi

log "TTS生成成功: $AUDIO_URL"

# Step 4: 发送飞书消息
log "Step 4: 发送飞书消息..."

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

if send_feishu "$MESSAGE"; then
    log "=== 每日AI资讯播客完成 ==="
else
    log_error "发送失败但脚本继续执行"
    exit 1
fi
