#!/usr/bin/env bash
# ==============================================================================
# Modern Streaming & AI Region Unlock Check Script (Pure Bash + curl)
# 覆盖：基础 IP / Google 定位(送中) / 5 大 AI / 全球流媒体 / 港台日流媒体
# 特性：零外部依赖、支持 IPv4/IPv6、支持指定网卡 (-I) 与代理 (-x)、结果带地区码
# ==============================================================================

set -u

VERSION="2026.12.01"

# 终端颜色
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
BOLD='\033[1m'
RESET='\033[0m'

UA_WIN="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
UA_ANDROID="Mozilla/5.0 (Linux; Android 12; SM-G991U) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/101.0.4951.41 Mobile Safari/537.36"

# 默认参数
IP_VER="-4"
IFACE=""
PROXY=""
GROUP="all"
TIMEOUT=8

usage() {
    cat <<EOF
用法: bash check.sh [选项]

选项:
  -4                使用 IPv4 检测 (默认)
  -6                使用 IPv6 检测
  -I <interface>    指定出口网卡 (例如: -I eth1)
  -x <proxy>        指定代理 (例如: -x socks5h://127.0.0.1:7890)
  -s <group>        指定检测分组: all | ai | global | asia (默认: all)
  -t <seconds>      单次请求超时秒数 (默认: 8)
  -h                显示帮助
EOF
}

while getopts "46I:x:s:t:h" opt; do
    case "$opt" in
        4) IP_VER="-4" ;;
        6) IP_VER="-6" ;;
        I) IFACE="$OPTARG" ;;
        x) PROXY="$OPTARG" ;;
        s) GROUP="$OPTARG" ;;
        t) TIMEOUT="$OPTARG" ;;
        h) usage; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done

# 组装公共 curl 参数
CURL_BASE=(curl -sS "$IP_VER" --max-time "$TIMEOUT" --connect-timeout 5)
[[ -n "$IFACE" ]] && CURL_BASE+=(--interface "$IFACE")
[[ -n "$PROXY" ]] && CURL_BASE+=(-x "$PROXY")

# 统一打印格式（按显示宽度对齐中英文标签）
print_item() {
    local name="$1"
    local color="$2"
    local result="$3"
    local disp_len pad
    disp_len=$(awk -v s="$name" 'BEGIN{
        n=0; l=length(s);
        for(i=1;i<=l;i++){
            c=substr(s,i,1);
            n += (c ~ /[\x00-\x7f]/) ? 1 : 2;
        }
        print n
    }')
    pad=$((24 - disp_len))
    [[ $pad -lt 1 ]] && pad=1
    printf " %s:%*s${color}%s${RESET}\n" "$name" "$pad" "" "$result"
}

print_section() {
    echo -e "\n${BOLD}${CYAN}================ $1 ================${RESET}"
}

# ISO 3字母 -> 2字母转换（供 Gemini / Antigravity 使用）
iso3_to_2() {
    case "${1^^}" in
        USA) echo "US" ;; GBR) echo "GB" ;; JPN) echo "JP" ;; SGP) echo "SG" ;;
        HKG) echo "HK" ;; TWN) echo "TW" ;; MAC) echo "MO" ;; CHN) echo "CN" ;;
        KOR) echo "KR" ;; DEU) echo "DE" ;; FRA) echo "FR" ;; NLD) echo "NL" ;;
        CAN) echo "CA" ;; AUS) echo "AU" ;; NZL) echo "NZ" ;; RUS) echo "RU" ;;
        IND) echo "IN" ;; IDN) echo "ID" ;; MYS) echo "MY" ;; THA) echo "TH" ;;
        VNM) echo "VN" ;; PHL) echo "PH" ;; BRA) echo "BR" ;; ARG) echo "AR" ;;
        MEX) echo "MX" ;; ITA) echo "IT" ;; ESP) echo "ES" ;; CHE) echo "CH" ;;
        SWE) echo "SE" ;; NOR) echo "NO" ;; FIN) echo "FI" ;; DNK) echo "DK" ;;
        POL) echo "PL" ;; TUR) echo "TR" ;; UKR) echo "UA" ;; BLR) echo "BY" ;;
        IRN) echo "IR" ;; PRK) echo "KP" ;; SYR) echo "SY" ;; CUB) echo "CU" ;;
        VEN) echo "VE" ;; ARE) echo "AE" ;; SAU) echo "SA" ;; ISR) echo "IL" ;;
        ZAF) echo "ZA" ;; IRL) echo "IE" ;; AUT) echo "AT" ;; BEL) echo "BE" ;;
        CZE) echo "CZ" ;; ROU) echo "RO" ;; HUN) echo "HU" ;; PRT) echo "PT" ;;
        *) echo "${1^^}" ;;
    esac
}

# Google 条款国家名 -> 2字母
google_name_to_2() {
    local n
    n=$(echo "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    case "$n" in
        "china") echo "CN" ;; "hong kong") echo "HK" ;; "taiwan") echo "TW" ;;
        "macao"|"macau") echo "MO" ;; "japan") echo "JP" ;; "singapore") echo "SG" ;;
        "united states") echo "US" ;; "south korea"|"korea") echo "KR" ;;
        "united kingdom") echo "GB" ;; "germany") echo "DE" ;; "france") echo "FR" ;;
        "netherlands") echo "NL" ;; "canada") echo "CA" ;; "australia") echo "AU" ;;
        "russia") echo "RU" ;; "india") echo "IN" ;; "malaysia") echo "MY" ;;
        "thailand") echo "TH" ;; "vietnam") echo "VN" ;; "philippines") echo "PH" ;;
        "indonesia") echo "ID" ;; "brazil") echo "BR" ;; "turkey"|"türkiye") echo "TR" ;;
        "italy") echo "IT" ;; "spain") echo "ES" ;; "switzerland") echo "CH" ;;
        "sweden") echo "SE" ;; "norway") echo "NO" ;; "finland") echo "FI" ;;
        "poland") echo "PL" ;; "ukraine") echo "UA" ;; "ireland") echo "IE" ;;
        *) echo "$1" ;;
    esac
}

# ==================== 1. 基础信息与 Google 定位 ====================
check_base_info() {
    print_section "基础网络信息 (${IP_VER#-})"
    local ip_json ip country city isp asn
    ip_json=$("${CURL_BASE[@]}" "http://ip-api.com/json/?lang=zh-CN" 2>/dev/null || true)
    if [[ -n "$ip_json" ]] && grep -q '"status":"success"' <<<"$ip_json"; then
        ip=$(sed -n 's/.*"query":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        country=$(sed -n 's/.*"country":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        city=$(sed -n 's/.*"city":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        isp=$(sed -n 's/.*"isp":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        asn=$(sed -n 's/.*"as":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        print_item "出口 IP" "$BLUE" "${ip:-未知}"
        print_item "归属位置" "$BLUE" "${country} ${city}"
        print_item "运营商 / ASN" "$BLUE" "${isp} (${asn})"
    else
        ip=$("${CURL_BASE[@]}" "https://api64.ipify.org" 2>/dev/null || true)
        print_item "出口 IP" "$BLUE" "${ip:-获取失败}"
    fi

    # Google 官方真实地理位置（含送中检测）
    local g_body g_country g_code
    g_body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" \
        "https://policies.google.com/terms?hl=en" 2>/dev/null || true)
    g_country=$(grep -oE 'Country version:</a>[^<]+' <<<"$g_body" | head -n1 | sed 's/Country version:<\/a>//;s/^[[:space:]]*//;s/[[:space:]]*$//')
    if [[ -n "$g_country" ]]; then
        g_code=$(google_name_to_2 "$g_country")
        if [[ "$g_code" == "CN" ]]; then
            print_item "Google 真实定位" "$YELLOW" "CN (已送中 / $g_country)"
        else
            print_item "Google 真实定位" "$GREEN" "$g_code ($g_country)"
        fi
    else
        print_item "Google 真实定位" "$GRAY" "获取失败"
    fi
}

# ==================== 2. AI 服务解锁检测 ====================
check_openai() {
    local r1 r2 trace loc
    r1=$("${CURL_BASE[@]}" -L -A "$UA_WIN" \
        -H "authority: api.openai.com" \
        -H "authorization: Bearer null" \
        -H "content-type: application/json" \
        -H "origin: https://platform.openai.com" \
        -H "referer: https://platform.openai.com/" \
        "https://api.openai.com/compliance/cookie_requirements" 2>/dev/null || true)
    r2=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://ios.chat.openai.com/" 2>/dev/null || true)
    if [[ -z "$r1" && -z "$r2" ]]; then
        print_item "ChatGPT / OpenAI" "$GRAY" "连接失败"
        return
    fi
    trace=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://chat.openai.com/cdn-cgi/trace" 2>/dev/null || true)
    loc=$(grep -oE '^loc=[A-Z]{2}' <<<"$trace" | cut -d= -f2 | head -n1)
    local b1=0 b2=0
    grep -qi "unsupported_country" <<<"$r1" && b1=1
    grep -qi "VPN" <<<"$r2" && b2=1
    if [[ $b1 -eq 0 && $b2 -eq 0 ]]; then
        print_item "ChatGPT / OpenAI" "$GREEN" "完整解锁${loc:+ (Region: $loc)}"
    elif [[ $b1 -eq 0 && $b2 -eq 1 ]]; then
        print_item "ChatGPT / OpenAI" "$YELLOW" "仅网页解锁${loc:+ (Region: $loc)}"
    elif [[ $b1 -eq 1 && $b2 -eq 0 ]]; then
        print_item "ChatGPT / OpenAI" "$YELLOW" "仅 APP 解锁${loc:+ (Region: $loc)}"
    else
        print_item "ChatGPT / OpenAI" "$RED" "不支持${loc:+ (Region: $loc)}"
    fi
}

check_claude() {
    local resp code body trace loc
    resp=$("${CURL_BASE[@]}" -A "$UA_ANDROID" -w "\n__CODE__:%{http_code}" "https://claude.ai/login" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "Claude" "$GRAY" "连接失败"
        return
    fi
    if [[ "$code" -ge 300 && "$code" -lt 400 ]]; then
        print_item "Claude" "$RED" "不支持 (HTTP $code)"
        return
    fi
    loc=$(grep -oE '\\"ipCountry\\":\\"[A-Z]{2}\\"' <<<"$body" | head -n1 | grep -oE '[A-Z]{2}' || true)
    if [[ -z "$loc" ]]; then
        trace=$("${CURL_BASE[@]}" -A "$UA_ANDROID" "https://claude.ai/cdn-cgi/trace" 2>/dev/null || true)
        loc=$(grep -oE '^loc=[A-Z]{2}' <<<"$trace" | cut -d= -f2 | head -n1)
    fi
    if [[ "$loc" =~ ^(CN|HK|MO|RU|BY|IR|KP|SY|CU)$ ]]; then
        print_item "Claude" "$RED" "不支持 (Region: $loc)"
    elif [[ "$code" == "200" || "$code" == "403" ]]; then
        print_item "Claude" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    else
        print_item "Claude" "$YELLOW" "未知 (HTTP $code)"
    fi
}

check_gemini() {
    local resp code body c3 c2
    resp=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -w "\n__CODE__:%{http_code}" "https://gemini.google.com/" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "Google Gemini" "$GRAY" "连接失败"
        return
    fi
    if [[ "$code" == "429" ]]; then
        print_item "Google Gemini" "$YELLOW" "限流 (HTTP 429)"
        return
    fi
    if [[ "$code" == "403" || "$code" == "451" ]]; then
        print_item "Google Gemini" "$RED" "受限 (HTTP $code)"
        return
    fi
    c3=$(grep -oE ',[[:space:]]*2,[[:space:]]*1,[[:space:]]*200,[[:space:]]*"[A-Z]{3}"' <<<"$body" | head -n1 | grep -oE '[A-Z]{3}' || true)
    if [[ -z "$c3" ]]; then
        print_item "Google Gemini" "$YELLOW" "待确认 (地区未知)"
        return
    fi
    c2=$(iso3_to_2 "$c3")
    if [[ "$c2" =~ ^(CN|HK|MO|RU|BY|IR|KP|SY|CU)$ ]]; then
        print_item "Google Gemini" "$RED" "受限 (Region: $c2)"
    else
        print_item "Google Gemini" "$GREEN" "可达 (Region: $c2)"
    fi
}

check_antigravity() {
    local api_code g_body c3 c2
    api_code=$("${CURL_BASE[@]}" -X POST -H "Content-Type: application/json" -A "$UA_WIN" \
        -d '{}' -o /dev/null -w "%{http_code}" \
        "https://cloudcode-pa.googleapis.com/v1internal:loadCodeAssist" 2>/dev/null || echo "000")
    if [[ "$api_code" == "000" ]]; then
        print_item "Google Antigravity" "$GRAY" "API 连接失败"
        return
    elif [[ "$api_code" == "429" ]]; then
        print_item "Google Antigravity" "$YELLOW" "限流 (HTTP 429)"
        return
    elif [[ "$api_code" == "403" || "$api_code" == "451" ]]; then
        print_item "Google Antigravity" "$RED" "受限 (API HTTP $api_code)"
        return
    fi
    g_body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://gemini.google.com/" 2>/dev/null || true)
    c3=$(grep -oE ',[[:space:]]*2,[[:space:]]*1,[[:space:]]*200,[[:space:]]*"[A-Z]{3}"' <<<"$g_body" | head -n1 | grep -oE '[A-Z]{3}' || true)
    if [[ -z "$c3" ]]; then
        print_item "Google Antigravity" "$YELLOW" "API 可达 (地区未知)"
        return
    fi
    c2=$(iso3_to_2 "$c3")
    if [[ "$c2" =~ ^(CN|HK|MO|RU|BY|IR|KP|SY|CU|VE)$ ]]; then
        print_item "Google Antigravity" "$RED" "受限 (Region: $c2)"
    else
        print_item "Google Antigravity" "$GREEN" "可达 (Region: $c2)"
    fi
}

check_copilot() {
    local resp code body loc
    resp=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -w "\n__CODE__:%{http_code}" "https://copilot.microsoft.com/c/api/user" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "Microsoft Copilot" "$GRAY" "连接失败"
        return
    fi
    loc=$(grep -oE '"regionCode":"[A-Za-z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    if [[ "$code" == "200" ]] && ! grep -qi "DOCTYPE" <<<"$body"; then
        print_item "Microsoft Copilot" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    else
        print_item "Microsoft Copilot" "$RED" "失败${loc:+ (Region: $loc)}"
    fi
}

# ==================== 3. 全球流媒体解锁检测 ====================
check_netflix() {
    local b1 b2 r1=0 r2=0 loc
    b1=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" "https://www.netflix.com/title/81280792" 2>/dev/null || true)
    b2=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" "https://www.netflix.com/title/70143836" 2>/dev/null || true)
    if [[ -z "$b1" && -z "$b2" ]]; then
        print_item "Netflix" "$GRAY" "连接失败"
        return
    fi
    grep -q "Oh no!" <<<"$b1" && r1=1
    grep -q "Oh no!" <<<"$b2" && r2=1
    loc=$(grep -oE '"requestCountry":\{[^}]*"id":"[a-zA-Z]{2}"' <<<"$b1$b2" | head -n1 | grep -oE '"id":"[a-zA-Z]{2}"' | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    if [[ -z "$loc" ]]; then
        loc=$(grep -oE 'data-country="[a-zA-Z]{2}"' <<<"$b1$b2" | head -n1 | cut -d'"' -f2 | tr '[:lower:]' '[:upper:]')
    fi
    if [[ $r1 -eq 1 && $r2 -eq 1 ]]; then
        print_item "Netflix" "$YELLOW" "仅自制剧${loc:+ (Region: $loc)}"
    elif [[ $r1 -eq 0 || $r2 -eq 0 ]]; then
        print_item "Netflix" "$GREEN" "完整解锁${loc:+ (Region: $loc)}"
    else
        print_item "Netflix" "$RED" "不支持"
    fi
}

check_youtube() {
    local body loc
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" \
        -H "Cookie: CONSENT=YES+cb.20220301-11-p0.en+FX+700" \
        "https://www.youtube.com/premium" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        print_item "YouTube Premium" "$GRAY" "连接失败"
        return
    fi
    if grep -q "www.google.cn" <<<"$body"; then
        print_item "YouTube Premium" "$YELLOW" "送中 (Region: CN)"
        return
    fi
    if grep -q "Premium is not available in your country" <<<"$body"; then
        print_item "YouTube Premium" "$RED" "不支持"
        return
    fi
    loc=$(grep -oE '"countryCode":"[A-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$loc" ]]; then
        print_item "YouTube Premium" "$GREEN" "解锁 (Region: $loc)"
    elif grep -q "YouTube and YouTube Music ad-free" <<<"$body"; then
        print_item "YouTube Premium" "$GREEN" "解锁 (Region: US)"
    else
        print_item "YouTube Premium" "$YELLOW" "未知"
    fi
}

check_disney() {
    local d_resp assertion t_resp refresh g_resp loc in_sup
    d_resp=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" \
        -H "authorization: Bearer ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/json; charset=UTF-8" \
        -d '{"deviceFamily":"browser","applicationRuntime":"chrome","deviceProfile":"windows","attributes":{}}' \
        "https://disney.api.edge.bamgrid.com/devices" 2>/dev/null || true)
    if [[ -z "$d_resp" ]]; then
        print_item "Disney+" "$GRAY" "连接失败"
        return
    fi
    if grep -qi "403 ERROR" <<<"$d_resp"; then
        print_item "Disney+" "$RED" "不支持 (IP 被阻止)"
        return
    fi
    assertion=$(grep -oE '"assertion":"[^"]+"' <<<"$d_resp" | head -n1 | cut -d'"' -f4)
    if [[ -z "$assertion" ]]; then
        print_item "Disney+" "$RED" "不支持 (无 assertion)"
        return
    fi
    t_resp=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" \
        -H "authorization: Bearer ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/x-www-form-urlencoded" \
        -d "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Atoken-exchange&latitude=0&longitude=0&platform=browser&subject_token=${assertion}&subject_token_type=urn%3Abamtech%3Aparams%3Aoauth%3Atoken-type%3Adevice" \
        "https://disney.api.edge.bamgrid.com/token" 2>/dev/null || true)
    if grep -qi "forbidden-location" <<<"$t_resp"; then
        print_item "Disney+" "$RED" "不支持 (区域受限)"
        return
    fi
    refresh=$(grep -oE '"refresh_token":"[^"]+"' <<<"$t_resp" | head -n1 | cut -d'"' -f4)
    if [[ -z "$refresh" ]]; then
        print_item "Disney+" "$RED" "不支持 (无 token)"
        return
    fi
    g_resp=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" \
        -H "Authorization: ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/json" \
        -d "{\"query\":\"mutation refreshToken(\$input: RefreshTokenInput!) {refreshToken(refreshToken: \$input) {activeSession {sessionId}}}\",\"variables\":{\"input\":{\"refreshToken\":\"${refresh}\"}}}" \
        "https://disney.api.edge.bamgrid.com/graph/v1/device/graphql" 2>/dev/null || true)
    loc=$(grep -oE '"countryCode":"[A-Za-z]{2}"' <<<"$g_resp" | head -n1 | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    in_sup=$(grep -oE '"inSupportedLocation":(true|false)' <<<"$g_resp" | head -n1 | cut -d: -f2)
    if [[ "$in_sup" == "true" ]]; then
        print_item "Disney+" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    elif [[ "$in_sup" == "false" ]]; then
        print_item "Disney+" "$YELLOW" "即将支持${loc:+ (Region: $loc)}"
    else
        print_item "Disney+" "$RED" "不支持"
    fi
}

check_hbomax() {
    local hdrs body code loc final_url
    local tmp_h tmp_b
    tmp_h=$(mktemp)
    tmp_b=$(mktemp)
    code=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" \
        -D "$tmp_h" -o "$tmp_b" -w "%{http_code}|%{url_effective}" "https://www.hbomax.com/" 2>/dev/null || echo "000|")
    final_url="${code#*|}"
    code="${code%%|*}"
    hdrs=$(cat "$tmp_h" 2>/dev/null || true)
    body=$(cat "$tmp_b" 2>/dev/null || true)
    rm -f "$tmp_h" "$tmp_b"

    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "HBO Max" "$GRAY" "连接失败"
        return
    fi
    if [[ "$code" == "403" ]] || grep -qi "/geo-availability" <<<"$final_url"; then
        print_item "HBO Max" "$RED" "不支持"
        return
    fi
    loc=$(grep -i "set-cookie:" <<<"$hdrs" | grep -oE 'countryCode=[A-Za-z]{2}' | tail -n1 | cut -d= -f2 | tr '[:lower:]' '[:upper:]')
    if [[ -n "$loc" && "$code" == "200" ]]; then
        if grep -qi "\"${loc,,}\"" <<<"$(grep -oE 'id="__DOTCOM_GEO__"[^>]*>[^<]+' <<<"$body")"; then
            print_item "HBO Max" "$GREEN" "解锁 (Region: $loc)"
        else
            print_item "HBO Max" "$RED" "不支持 (Region: $loc)"
        fi
    else
        print_item "HBO Max" "$YELLOW" "未知 (HTTP $code)"
    fi
}

check_primevideo() {
    local resp code body loc
    resp=$("${CURL_BASE[@]}" -L --retry 1 -A "$UA_WIN" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" \
        -w "\n__CODE__:%{http_code}" "https://www.primevideo.com" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "Amazon Prime Video" "$GRAY" "连接失败"
        return
    fi
    if grep -q "isServiceRestricted" <<<"$body"; then
        print_item "Amazon Prime Video" "$RED" "不支持"
        return
    fi
    loc=$(grep -oE '"currentTerritory":"[A-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$loc" ]]; then
        print_item "Amazon Prime Video" "$GREEN" "解锁 (Region: $loc)"
    else
        print_item "Amazon Prime Video" "$YELLOW" "未知 (HTTP $code)"
    fi
}

check_tiktok() {
    local body loc
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en" "https://www.tiktok.com" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        print_item "TikTok" "$GRAY" "连接失败"
        return
    fi
    loc=$(grep -oE '"region":"[^"]+"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$loc" ]]; then
        print_item "TikTok" "$GREEN" "解锁 (Region: $loc)"
    else
        print_item "TikTok" "$RED" "不支持"
    fi
}

check_dazn() {
    local body allowed loc
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" -H "Content-Type: application/json" \
        -d '{"LandingPageKey":"generic","languages":"en-US,en","Platform":"web","PlatformAttributes":{},"Manufacturer":"","PromoCode":"","Version":"2"}' \
        "https://startup.core.indazn.com/misl/v5/Startup" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        print_item "DAZN" "$GRAY" "连接失败"
        return
    fi
    allowed=$(grep -oE '"isAllowed":(true|false)' <<<"$body" | head -n1 | cut -d: -f2)
    loc=$(grep -oE '"GeolocatedCountry":"[a-zA-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    if [[ "$allowed" == "true" ]]; then
        print_item "DAZN" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    else
        print_item "DAZN" "$RED" "不支持${loc:+ (Region: $loc)}"
    fi
}

# ==================== 4. 港台日地区流媒体 ====================
check_bilibili() {
    local r_hk r_tw hk=0 tw=0
    r_hk=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://api.bilibili.com/pgc/player/web/playurl?avid=473502608&cid=845838026&qn=0&type=&otype=json&ep_id=678506&fourk=1&fnver=0&fnval=16&module=bangumi" 2>/dev/null || true)
    r_tw=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://api.bilibili.com/pgc/player/web/playurl?avid=50762638&cid=100279344&qn=0&type=&otype=json&ep_id=268176&fourk=1&fnver=0&fnval=16&module=bangumi" 2>/dev/null || true)
    grep -q '"code":0' <<<"$r_hk" && hk=1
    grep -q '"code":0' <<<"$r_tw" && tw=1
    if [[ $hk -eq 1 && $tw -eq 1 ]]; then
        print_item "Bilibili 港澳台" "$GREEN" "解锁 (台港澳)"
    elif [[ $hk -eq 1 ]]; then
        print_item "Bilibili 港澳台" "$GREEN" "解锁 (仅港澳)"
    elif [[ $tw -eq 1 ]]; then
        print_item "Bilibili 港澳台" "$GREEN" "解锁 (仅台湾)"
    else
        print_item "Bilibili 港澳台" "$RED" "不支持"
    fi
}

check_bahamut() {
    local tmp_c dev_body dev_id tok_body sn page_body geo
    tmp_c=$(mktemp)
    dev_body=$("${CURL_BASE[@]}" -c "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/ajax/getdeviceid.php" 2>/dev/null || true)
    dev_id=$(grep -oE '"deviceid":"[^"]+"' <<<"$dev_body" | cut -d'"' -f4)
    if [[ -z "$dev_id" ]]; then
        rm -f "$tmp_c"
        print_item "巴哈姆特动画疯" "$RED" "失败 (设备ID)"
        return
    fi
    tok_body=$("${CURL_BASE[@]}" -b "$tmp_c" -c "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/ajax/token.php?adID=89422&sn=37783&device=${dev_id}" 2>/dev/null || true)
    sn=$(grep -oE '"animeSn":[0-9]+' <<<"$tok_body" | head -n1)
    if [[ -z "$sn" ]]; then
        rm -f "$tmp_c"
        print_item "巴哈姆特动画疯" "$RED" "不支持"
        return
    fi
    page_body=$("${CURL_BASE[@]}" -b "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/" 2>/dev/null || true)
    rm -f "$tmp_c"
    geo=$(grep -oE 'data-geo="[A-Za-z]{2}"' <<<"$page_body" | head -n1 | cut -d'"' -f2 | tr '[:lower:]' '[:upper:]')
    print_item "巴哈姆特动画疯" "$GREEN" "解锁${geo:+ (Region: $geo)}"
}

check_viu() {
    local final_url code
    code=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.viu.com" 2>/dev/null || echo "000|")
    final_url="${code#*|}"
    code="${code%%|*}"
    if [[ "$code" == "000" ]]; then
        print_item "Viu.com" "$GRAY" "连接失败"
    elif grep -qi "no-service" <<<"$final_url"; then
        print_item "Viu.com" "$RED" "不支持"
    elif [[ "$code" == "200" || "$code" == "302" ]]; then
        print_item "Viu.com" "$GREEN" "解锁"
    else
        print_item "Viu.com" "$YELLOW" "未知 (HTTP $code)"
    fi
}

check_abema() {
    local body loc
    body=$("${CURL_BASE[@]}" -A "$UA_ANDROID" "https://api.abema.io/v1/ip/check?device=android" 2>/dev/null || true)
    if [[ -z "$body" ]]; then
        print_item "Abema TV" "$GRAY" "连接失败"
        return
    fi
    loc=$(grep -oE '"isoCountryCode":"[A-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ "$loc" == "JP" ]]; then
        print_item "Abema TV" "$GREEN" "解锁 (Region: JP)"
    elif [[ -n "$loc" ]]; then
        print_item "Abema TV" "$YELLOW" "仅海外版 (Region: $loc)"
    else
        print_item "Abema TV" "$RED" "不支持"
    fi
}

# ==================== 主流程 ====================
echo -e "${BOLD}${BLUE}>>> 流媒体 & AI 地区解锁检测脚本 v${VERSION} <<<${RESET}"
[[ -n "$IFACE" ]] && echo -e "${GRAY}出口网卡: ${IFACE}${RESET}"
[[ -n "$PROXY" ]] && echo -e "${GRAY}使用代理: ${PROXY}${RESET}"

check_base_info

if [[ "$GROUP" == "all" || "$GROUP" == "ai" ]]; then
    print_section "AI 服务解锁"
    check_openai
    check_claude
    check_gemini
    check_antigravity
    check_copilot
fi

if [[ "$GROUP" == "all" || "$GROUP" == "global" ]]; then
    print_section "全球流媒体解锁"
    check_netflix
    check_youtube
    check_disney
    check_hbomax
    check_primevideo
    check_tiktok
    check_dazn
fi

if [[ "$GROUP" == "all" || "$GROUP" == "asia" ]]; then
    print_section "港台日流媒体解锁"
    check_bilibili
    check_bahamut
    check_viu
    check_abema
fi

echo ""
