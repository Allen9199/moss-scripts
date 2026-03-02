#!/bin/bash
# Send message to Feishu webhook

WEBHOOK_URL="https://open.feishu.cn/open-apis/bot/v2/hook/92dc5584-5511-4875-a5a0-071c7c944b4e"
MESSAGE="$1"

curl -s -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -d "{\"msg_type\": \"text\", \"content\": {\"text\": \"$MESSAGE\"}}"
