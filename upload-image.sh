#!/bin/bash
# Upload image to litterbox.catbox.moe (temporary) or catbox.moe

IMAGE_PATH="$1"
if [ -z "$IMAGE_PATH" ]; then
    echo "Usage: $0 <image_path>"
    exit 1
fi

# Try permanent catbox first, fallback to litterbox
RESULT=$(curl -s --connect-timeout 10 --max-time 30 \
    -F "fileToUpload=@$IMAGE_PATH" \
    "https://catbox.moe/user/api.php" 2>/dev/null)

if echo "$RESULT" | grep -q "http"; then
    echo "$RESULT"
else
    # Fallback to litterbox (temporary, 1 hour)
    curl -s --connect-timeout 10 --max-time 30 \
        -F "fileToUpload=@$IMAGE_PATH" \
        -F "reqtype=fileupload" \
        -F "time=72h" \
        "https://litterbox.catbox.moe/resources/internals/api.php"
fi
