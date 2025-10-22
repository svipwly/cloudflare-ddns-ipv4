#!/bin/sh

CF_API_TOKEN=""
CF_ZONE_ID=""
CF_RECORD_NAME=""
CF_RECORD_TYPE="A"

# 国内可用公网IP接口（请替换为实际的链接）
IPV4_API="https://ddns.oray.com/checkip"

# 获取当前公网 IPv4
get_ipv4() {
    curl -s -A "Mozilla/5.0" --max-time 10 "${IPV4_API}" | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -n1
}

# 获取 DNS 记录信息
get_record() {
    curl -s -X GET "https://api.cloudflare.com/client/v4/zones/${CF_ZONE_ID}/dns_records?type=${CF_RECORD_TYPE}&name=${CF_RECORD_NAME}" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" \
    -H "Content-Type: application/json"
}

# 更新 DNS 记录（修复语法错误）
update_record() {
    local ip=$1
    local record_id=$2
    curl -s -X PUT "https://api.cloudflare.com/client/v4/zones/${CF_ZONE_ID}/dns_records/${record_id}" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" \
    -H "Content-Type: application/json" \
    --data "{\"type\":\"${CF_RECORD_TYPE}\",\"name\":\"${CF_RECORD_NAME}\",\"content\":\"${ip}\",\"ttl\":120,\"proxied\":false}"
}

# 创建 DNS 记录
create_record() {
    local ip=$1
    curl -s -X POST "https://api.cloudflare.com/client/v4/zones/${CF_ZONE_ID}/dns_records" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" \
    -H "Content-Type: application/json" \
    --data "{\"type\":\"${CF_RECORD_TYPE}\",\"name\":\"${CF_RECORD_NAME}\",\"content\":\"${ip}\",\"ttl\":120,\"proxied\":false}"
}

main() {
    NEWIP=$(get_ipv4)

    if [ -z "$NEWIP" ]; then
        echo "❌ 获取公网 IP 失败"
        exit 1
    fi

    RECORD_INFO=$(get_record)
    RECORD_ID=$(echo "$RECORD_INFO" | grep -o '"id":"[^"]*"' | head -n1 | cut -d':' -f2 | tr -d '"')
    OLDIP=$(echo "$RECORD_INFO" | grep -o '"content":"[^"]*"' | head -n1 | cut -d':' -f2 | tr -d '"')

    if [ -z "$RECORD_ID" ]; then
        echo "⚠️ 未找到记录，正在创建..."
        create_record "$NEWIP" >/dev/null
        echo "$(date): created A record ($CF_RECORD_NAME -> $NEWIP)"
    elif [ "$NEWIP" != "$OLDIP" ]; then
        echo "🔄 检测到 IP 变化：$OLDIP -> $NEWIP"
        update_record "$NEWIP" "$RECORD_ID" >/dev/null
        echo "$(date): updated A record to $NEWIP"
    else
        echo "$(date): ✅ 无需更新 ($NEWIP)"
    fi
}

# 执行主函数
main
