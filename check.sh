#!/usr/bin/env bash
# ==============================================================================
# Modern Region Restriction & AI Unlock Check Script (Pure Bash + curl)
# 覆盖：基础网络 / Google 真实定位 / AI 服务 / 全球流媒体 / 北美 / 港 / 台 / 日 / 欧 / 韩 / 东南亚与澳新
# 特性：零外部依赖、按地区交互选择、支持 IPv4/IPv6、支持指定网卡 (-I) 与代理 (-x)
# ==============================================================================

set -u

VERSION="2026.12.01-Full"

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

IP_VER="-4"
IFACE=""
PROXY=""
REGION_SEL=""
TIMEOUT=7

# 全局缓存（避免重复请求）
CACHED_IP_COUNTRY=""
CACHED_GOOGLE_CODE=""

usage() {
    cat <<EOF
用法: bash check.sh [选项]

选项:
  -4                使用 IPv4 检测 (默认)
  -6                使用 IPv6 检测
  -I <interface>    指定出口网卡 (例如: -I eth1)
  -x <proxy>        指定代理 (例如: -x socks5h://127.0.0.1:7890)
  -M <mode>         直接指定检测地区，跳过交互菜单:
                      0 / global  仅跨国平台 + AI 服务
                      1 / tw      台湾地区
                      2 / hk      香港地区
                      3 / jp      日本地区
                      4 / na      北美地区 (US / CA)
                      5 / eu      欧洲地区 (UK / DE / FR / IT)
                      6 / kr      韩国地区
                      7 / sea     东南亚 / 大洋洲 (SG / AU)
                      8 / ai      仅测 AI 服务
                      9 / all     全地区全量检测
  -t <seconds>      单次请求超时秒数 (默认: 7)
  -h                显示帮助
EOF
}

while getopts "46I:x:M:s:t:h" opt; do
    case "$opt" in
        4) IP_VER="-4" ;;
        6) IP_VER="-6" ;;
        I) IFACE="$OPTARG" ;;
        x) PROXY="$OPTARG" ;;
        M|s) REGION_SEL="$OPTARG" ;;
        t) TIMEOUT="$OPTARG" ;;
        h) usage; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done

CURL_BASE=(curl -sS "$IP_VER" --max-time "$TIMEOUT" --connect-timeout 5)
[[ -n "$IFACE" ]] && CURL_BASE+=(--interface "$IFACE")
[[ -n "$PROXY" ]] && CURL_BASE+=(-x "$PROXY")

# 兼容 mawk/gawk/BSD 的中英文视觉宽度对齐打印
print_item() {
    local name="$1"
    local color="$2"
    local result="$3"
    local bytes chars disp_len pad
    bytes=$(printf '%s' "$name" | LC_ALL=C wc -c | tr -d ' ')
    chars=$(printf '%s' "$name" | LC_ALL=C.UTF-8 wc -m 2>/dev/null | tr -d ' ')
    if [[ -z "$chars" || "$chars" -eq 0 ]]; then
        chars="$bytes"
    fi
    disp_len=$(( chars + (bytes - chars) / 2 ))
    pad=$(( 26 - disp_len ))
    [[ $pad -lt 1 ]] && pad=1
    printf " %s:%*s${color}%s${RESET}\n" "$name" "$pad" "" "$result"
}

print_section() {
    echo -e "\n${BOLD}${CYAN}================ $1 ================${RESET}"
}

http_code_of() {
    local url="$1"
    shift || true
    "${CURL_BASE[@]}" -L -A "$UA_WIN" "$@" -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000"
}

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
        *) echo "${1^^}" ;;
    esac
}

google_name_to_2() {
    local n
    n=$(echo "$1" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    case "$n" in
        "china") echo "CN" ;; "hong kong") echo "HK" ;; "taiwan") echo "TW" ;;
        "macao"|"macau") echo "MO" ;; "japan") echo "JP" ;; "singapore") echo "SG" ;;
        "united states") echo "US" ;; "south korea"|"korea") echo "KR" ;;
        "united kingdom") echo "GB" ;; "germany") echo "DE" ;; "france") echo "FR" ;;
        "netherlands") echo "NL" ;; "canada") echo "CA" ;; "australia") echo "AU" ;;
        "new zealand") echo "NZ" ;; "russia") echo "RU" ;; "india") echo "IN" ;;
        "malaysia") echo "MY" ;; "thailand") echo "TH" ;; "vietnam") echo "VN" ;;
        "philippines") echo "PH" ;; "indonesia") echo "ID" ;; "brazil") echo "BR" ;;
        "turkey"|"türkiye") echo "TR" ;; "italy") echo "IT" ;; "spain") echo "ES" ;;
        "switzerland") echo "CH" ;; "sweden") echo "SE" ;; "norway") echo "NO" ;;
        "finland") echo "FI" ;; "poland") echo "PL" ;; "ukraine") echo "UA" ;;
        "ireland") echo "IE" ;; *) echo "$1" ;;
    esac
}

# ==================== 1. 基础网络与 Google 真实定位 ====================
check_base_info() {
    print_section "基础网络信息 (IPv${IP_VER#-})"
    local ip_json ip country ccode city isp asn
    ip_json=$("${CURL_BASE[@]}" "http://ip-api.com/json/?lang=zh-CN" 2>/dev/null || true)
    if [[ -n "$ip_json" ]] && grep -q '"status":"success"' <<<"$ip_json"; then
        ip=$(sed -n 's/.*"query":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        country=$(sed -n 's/.*"country":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        ccode=$(sed -n 's/.*"countryCode":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        city=$(sed -n 's/.*"city":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        isp=$(sed -n 's/.*"isp":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        asn=$(sed -n 's/.*"as":"\([^"]*\)".*/\1/p' <<<"$ip_json")
        CACHED_IP_COUNTRY="$ccode"
        print_item "出口 IP" "$BLUE" "${ip:-未知}"
        print_item "归属位置" "$BLUE" "${country} ${city} (${ccode})"
        print_item "运营商 / ASN" "$BLUE" "${isp} (${asn})"
    else
        ip=$("${CURL_BASE[@]}" "https://api64.ipify.org" 2>/dev/null || true)
        print_item "出口 IP" "$BLUE" "${ip:-获取失败}"
    fi

    local g_body g_country g_code
    g_body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" \
        "https://policies.google.com/terms?hl=en" 2>/dev/null || true)
    g_country=$(grep -oE 'Country version:</a>[^<]+' <<<"$g_body" | head -n1 | sed 's/Country version:<\/a>//;s/^[[:space:]]*//;s/[[:space:]]*$//')
    if [[ -n "$g_country" ]]; then
        g_code=$(google_name_to_2 "$g_country")
        CACHED_GOOGLE_CODE="$g_code"
        if [[ "$g_code" == "CN" ]]; then
            print_item "Google 真实定位" "$YELLOW" "CN (已送中 / $g_country)"
        else
            print_item "Google 真实定位" "$GREEN" "$g_code ($g_country)"
        fi
    else
        print_item "Google 真实定位" "$GRAY" "获取失败"
    fi
}

# ==================== 2. AI 服务解锁 ====================
check_openai() {
    local r1 r2 trace loc b1=0 b2=0
    r1=$("${CURL_BASE[@]}" -L -A "$UA_WIN" \
        -H "authority: api.openai.com" -H "authorization: Bearer null" \
        -H "content-type: application/json" -H "origin: https://platform.openai.com" \
        -H "referer: https://platform.openai.com/" \
        "https://api.openai.com/compliance/cookie_requirements" 2>/dev/null || true)
    r2=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://ios.chat.openai.com/" 2>/dev/null || true)
    if [[ -z "$r1" && -z "$r2" ]]; then
        print_item "ChatGPT / OpenAI" "$GRAY" "连接失败"
        return
    fi
    trace=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://chat.openai.com/cdn-cgi/trace" 2>/dev/null || true)
    loc=$(grep -oE '^loc=[A-Z]{2}' <<<"$trace" | cut -d= -f2 | head -n1)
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
        print_item "Claude" "$GRAY" "连接失败"; return
    fi
    if [[ "$code" -ge 300 && "$code" -lt 400 ]]; then
        print_item "Claude" "$RED" "不支持 (HTTP $code)"; return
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
        print_item "Google Gemini" "$GRAY" "连接失败"; return
    fi
    if [[ "$code" == "429" ]]; then
        print_item "Google Gemini" "$YELLOW" "限流 (HTTP 429)"; return
    fi
    if [[ "$code" == "403" || "$code" == "451" ]]; then
        print_item "Google Gemini" "$RED" "受限 (HTTP $code)"; return
    fi
    c3=$(grep -oE ',[[:space:]]*2,[[:space:]]*1,[[:space:]]*200,[[:space:]]*"[A-Z]{3}"' <<<"$body" | head -n1 | grep -oE '[A-Z]{3}' || true)
    if [[ -n "$c3" ]]; then
        c2=$(iso3_to_2 "$c3")
    else
        c2="$CACHED_GOOGLE_CODE"
    fi
    if [[ -z "$c2" ]]; then
        print_item "Google Gemini" "$YELLOW" "待确认 (地区未知)"
    elif [[ "$c2" =~ ^(CN|HK|MO|RU|BY|IR|KP|SY|CU)$ ]]; then
        print_item "Google Gemini" "$RED" "受限 (Region: $c2)"
    else
        print_item "Google Gemini" "$GREEN" "可达 (Region: $c2)"
    fi
}

check_antigravity() {
    local api_code c2
    api_code=$("${CURL_BASE[@]}" -X POST -H "Content-Type: application/json" -A "$UA_WIN" \
        -d '{}' -o /dev/null -w "%{http_code}" \
        "https://cloudcode-pa.googleapis.com/v1internal:loadCodeAssist" 2>/dev/null || echo "000")
    if [[ "$api_code" == "000" ]]; then
        print_item "Google Antigravity" "$GRAY" "API 连接失败"; return
    elif [[ "$api_code" == "429" ]]; then
        print_item "Google Antigravity" "$YELLOW" "限流 (HTTP 429)"; return
    elif [[ "$api_code" == "403" || "$api_code" == "451" ]]; then
        print_item "Google Antigravity" "$RED" "受限 (API HTTP $api_code)"; return
    fi
    c2="$CACHED_GOOGLE_CODE"
    if [[ -z "$c2" ]]; then
        print_item "Google Antigravity" "$YELLOW" "API 可达 (地区未知)"
    elif [[ "$c2" =~ ^(CN|HK|MO|RU|BY|IR|KP|SY|CU|VE)$ ]]; then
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
        print_item "Microsoft Copilot" "$GRAY" "连接失败"; return
    fi
    loc=$(grep -oE '"regionCode":"[A-Za-z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    if [[ "$code" == "200" ]] && ! grep -qi "DOCTYPE" <<<"$body"; then
        print_item "Microsoft Copilot" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    else
        print_item "Microsoft Copilot" "$RED" "不支持${loc:+ (Region: $loc)}"
    fi
}

check_metaai() {
    local resp code body
    resp=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -w "\n__CODE__:%{http_code}" "https://www.meta.ai/" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "Meta AI" "$GRAY" "连接失败"; return
    fi
    if grep -qiE "AbraGeoBlockedErrorRoot|not available in your country|isn't available yet" <<<"$body"; then
        print_item "Meta AI" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then
        print_item "Meta AI" "$GREEN" "解锁"
    else
        print_item "Meta AI" "$YELLOW" "未知 (HTTP $code)"
    fi
}

check_perplexity() {
    local code
    code=$(http_code_of "https://www.perplexity.ai/")
    if [[ "$code" == "000" ]]; then
        print_item "Perplexity AI" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then
        print_item "Perplexity AI" "$GREEN" "解锁"
    elif [[ "$code" == "403" ]]; then
        print_item "Perplexity AI" "$YELLOW" "Cloudflare 质询 (403)"
    else
        print_item "Perplexity AI" "$RED" "失败 (HTTP $code)"
    fi
}

check_sora() {
    local resp code body
    resp=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -w "\n__CODE__:%{http_code}" "https://sora.chatgpt.com/" 2>/dev/null || true)
    code=$(tail -n1 <<<"$resp" | sed 's/__CODE__://')
    body=$(sed '$d' <<<"$resp")
    if [[ -z "$code" || "$code" == "000" ]]; then
        print_item "OpenAI Sora" "$GRAY" "连接失败"; return
    fi
    if grep -qi "unsupported_country\|not available in your country" <<<"$body"; then
        print_item "OpenAI Sora" "$RED" "不支持"
    elif [[ "$code" == "200" || "$code" == "307" || "$code" == "302" ]]; then
        print_item "OpenAI Sora" "$GREEN" "可达"
    elif [[ "$code" == "403" ]]; then
        print_item "OpenAI Sora" "$YELLOW" "受限/质询 (403)"
    else
        print_item "OpenAI Sora" "$RED" "不支持 (HTTP $code)"
    fi
}

run_ai() {
    print_section "AI 服务解锁 (AI Services)"
    check_openai
    check_claude
    check_gemini
    check_antigravity
    check_copilot
    check_metaai
    check_perplexity
    check_sora
}

# ==================== 3. 跨国全球流媒体 ====================
check_netflix() {
    local b1 b2 r1=0 r2=0 loc
    b1=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" "https://www.netflix.com/title/81280792" 2>/dev/null || true)
    b2=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" "https://www.netflix.com/title/70143836" 2>/dev/null || true)
    if [[ -z "$b1" && -z "$b2" ]]; then
        print_item "Netflix" "$GRAY" "连接失败"; return
    fi
    grep -q "Oh no!" <<<"$b1" && r1=1
    grep -q "Oh no!" <<<"$b2" && r2=1
    loc=$(grep -oE '"requestCountry":\{[^}]*"id":"[a-zA-Z]{2}"' <<<"$b1$b2" | head -n1 | grep -oE '"id":"[a-zA-Z]{2}"' | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    [[ -z "$loc" ]] && loc=$(grep -oE 'data-country="[a-zA-Z]{2}"' <<<"$b1$b2" | head -n1 | cut -d'"' -f2 | tr '[:lower:]' '[:upper:]')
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
        print_item "YouTube Premium" "$GRAY" "连接失败"; return
    fi
    if grep -q "www.google.cn" <<<"$body"; then
        print_item "YouTube Premium" "$YELLOW" "送中 (Region: CN)"; return
    fi
    if grep -q "Premium is not available in your country" <<<"$body"; then
        print_item "YouTube Premium" "$RED" "不支持"; return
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
    if [[ -z "$d_resp" ]]; then print_item "Disney+" "$GRAY" "连接失败"; return; fi
    if grep -qi "403 ERROR" <<<"$d_resp"; then print_item "Disney+" "$RED" "不支持 (IP 被阻止)"; return; fi
    assertion=$(grep -oE '"assertion":"[^"]+"' <<<"$d_resp" | head -n1 | cut -d'"' -f4)
    [[ -z "$assertion" ]] && { print_item "Disney+" "$RED" "不支持"; return; }
    t_resp=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" \
        -H "authorization: Bearer ZGlzbmV5JmJyb3dzZXImMS4wLjA.Cu56AgSfBTDag5NiRA81oLHkDZfu5L3CKadnefEAY84" \
        -H "content-type: application/x-www-form-urlencoded" \
        -d "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Atoken-exchange&latitude=0&longitude=0&platform=browser&subject_token=${assertion}&subject_token_type=urn%3Abamtech%3Aparams%3Aoauth%3Atoken-type%3Adevice" \
        "https://disney.api.edge.bamgrid.com/token" 2>/dev/null || true)
    if grep -qi "forbidden-location" <<<"$t_resp"; then print_item "Disney+" "$RED" "不支持 (区域受限)"; return; fi
    refresh=$(grep -oE '"refresh_token":"[^"]+"' <<<"$t_resp" | head -n1 | cut -d'"' -f4)
    [[ -z "$refresh" ]] && { print_item "Disney+" "$RED" "不支持"; return; }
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
    local hdrs body code loc final_url tmp_h tmp_b
    tmp_h=$(mktemp); tmp_b=$(mktemp)
    code=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -H "Accept-Language: en-US,en;q=0.9" \
        -D "$tmp_h" -o "$tmp_b" -w "%{http_code}|%{url_effective}" "https://www.hbomax.com/" 2>/dev/null || echo "000|")
    final_url="${code#*|}"
    code="${code%%|*}"
    hdrs=$(cat "$tmp_h" 2>/dev/null || true)
    body=$(cat "$tmp_b" 2>/dev/null || true)
    rm -f "$tmp_h" "$tmp_b"
    if [[ -z "$code" || "$code" == "000" ]]; then print_item "HBO Max" "$GRAY" "连接失败"; return; fi
    if [[ "$code" == "403" ]] || grep -qi "/geo-availability" <<<"$final_url"; then
        print_item "HBO Max" "$RED" "不支持"; return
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
    if [[ -z "$code" || "$code" == "000" ]]; then print_item "Amazon Prime Video" "$GRAY" "连接失败"; return; fi
    if grep -q "isServiceRestricted" <<<"$body"; then print_item "Amazon Prime Video" "$RED" "不支持"; return; fi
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
    if [[ -z "$body" ]]; then print_item "TikTok" "$GRAY" "连接失败"; return; fi
    loc=$(grep -oE '"region":"[^"]+"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$loc" ]]; then
        print_item "TikTok" "$GREEN" "解锁 (Region: $loc)"
    else
        print_item "TikTok" "$RED" "不支持"
    fi
}

check_spotify() {
    local body loc
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" \
        -d "birth_day=11&birth_month=11&birth_year=2000&collect_personal_info=undefined&creation_flow=&creation_point=https%3A%2F%2Fwww.spotify.com%2Fhk-en%2F&displayname=test&gender=male&iagree=1&key=a1e486e2729f46d6bb368d6b2bcda326&platform=www&referrer=&send-email=0&thirdpartyemail=0&identifier_token=AgE6TUh bases" \
        "https://spclient.wg.spotify.com/signup/public/v1/account" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Spotify Registration" "$GRAY" "连接失败"; return; fi
    loc=$(grep -oE '"country":"[A-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$loc" ]]; then
        print_item "Spotify Registration" "$GREEN" "解锁 (Region: $loc)"
    elif grep -q '"status":320' <<<"$body"; then
        print_item "Spotify Registration" "$RED" "不支持 (代理受限)"
    else
        print_item "Spotify Registration" "$YELLOW" "未知"
    fi
}

check_dazn() {
    local body allowed loc
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" -H "Content-Type: application/json" \
        -d '{"LandingPageKey":"generic","languages":"en-US,en","Platform":"web","PlatformAttributes":{},"Manufacturer":"","PromoCode":"","Version":"2"}' \
        "https://startup.core.indazn.com/misl/v5/Startup" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "DAZN" "$GRAY" "连接失败"; return; fi
    allowed=$(grep -oE '"isAllowed":(true|false)' <<<"$body" | head -n1 | cut -d: -f2)
    loc=$(grep -oE '"GeolocatedCountry":"[a-zA-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4 | tr '[:lower:]' '[:upper:]')
    if [[ "$allowed" == "true" ]]; then
        print_item "DAZN" "$GREEN" "解锁${loc:+ (Region: $loc)}"
    else
        print_item "DAZN" "$RED" "不支持${loc:+ (Region: $loc)}"
    fi
}

check_paramount() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.paramountplus.com/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "Paramount+" "$GRAY" "连接失败"
    elif grep -qi "/intl/" <<<"$final_url" || [[ "$code" == "403" ]]; then print_item "Paramount+" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "Paramount+" "$GREEN" "解锁"
    else print_item "Paramount+" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_crunchyroll() {
    local code
    code=$(http_code_of "https://www.crunchyroll.com/")
    if [[ "$code" == "000" ]]; then print_item "Crunchyroll" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Crunchyroll" "$GREEN" "解锁"
    elif [[ "$code" == "403" ]]; then print_item "Crunchyroll" "$RED" "不支持 (403)"
    else print_item "Crunchyroll" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_appletv() {
    local body loc
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://tv.apple.com/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Apple TV+" "$GRAY" "连接失败"; return; fi
    loc=$(grep -oE '"storefront":"[A-Za-z]{2}"|sf=[0-9]+' <<<"$body" | head -n1)
    if grep -qi "apple.com" <<<"$body"; then
        print_item "Apple TV+" "$GREEN" "解锁"
    else
        print_item "Apple TV+" "$RED" "不支持"
    fi
}

check_steam() {
    local body cur
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://store.steampowered.com/app/761830" 2>/dev/null || true)
    cur=$(grep -oE '"priceCurrency":"[A-Z]{3}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ -n "$cur" ]]; then
        print_item "Steam Currency" "$GREEN" "$cur"
    else
        print_item "Steam Currency" "$GRAY" "获取失败"
    fi
}

check_reddit() {
    local code
    code=$(http_code_of "https://www.reddit.com/")
    if [[ "$code" == "000" ]]; then print_item "Reddit" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Reddit" "$GREEN" "解锁"
    else print_item "Reddit" "$RED" "受限 (HTTP $code)"; fi
}

check_wikipedia() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://en.wikipedia.org/w/index.php?title=Wikipedia:Sandbox&action=edit" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Wikipedia Edit" "$GRAY" "连接失败"
    elif grep -qi "You are currently unable to edit\|IP address.*blocked" <<<"$body"; then print_item "Wikipedia Edit" "$RED" "禁止编辑 (IP 被封)"
    else print_item "Wikipedia Edit" "$GREEN" "允许编辑"; fi
}

run_global() {
    print_section "跨国流媒体与服务 (Global)"
    check_netflix
    check_youtube
    check_disney
    check_hbomax
    check_primevideo
    check_appletv
    check_tiktok
    check_spotify
    check_dazn
    check_paramount
    check_crunchyroll
    check_steam
    check_reddit
    check_wikipedia
}

# ==================== 4. 北美地区 (North America) ====================
check_hulu() {
    local code
    code=$(http_code_of "https://www.hulu.com/")
    if [[ "$code" == "000" ]]; then print_item "Hulu (US)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Hulu (US)" "$GREEN" "解锁"
    else print_item "Hulu (US)" "$RED" "不支持 (HTTP $code)"; fi
}

check_peacock() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.peacocktv.com/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "Peacock TV" "$GRAY" "连接失败"
    elif grep -qi "unavailable" <<<"$final_url" || [[ "$code" == "403" ]]; then print_item "Peacock TV" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "Peacock TV" "$GREEN" "解锁"
    else print_item "Peacock TV" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_espn() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://plus.espn.com/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "ESPN+" "$GRAY" "连接失败"
    elif grep -qi "not available in your" <<<"$body"; then print_item "ESPN+" "$RED" "不支持"
    else print_item "ESPN+" "$GREEN" "解锁"; fi
}

check_tubi() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://tubitv.com/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Tubi TV" "$GRAY" "连接失败"
    elif grep -qi "not available in your area\|GDPR" <<<"$body"; then print_item "Tubi TV" "$RED" "不支持"
    else print_item "Tubi TV" "$GREEN" "解锁"; fi
}

check_pluto() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://pluto.tv/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Pluto TV" "$GRAY" "连接失败"
    elif grep -qi "not available in your location" <<<"$body"; then print_item "Pluto TV" "$RED" "不支持"
    else print_item "Pluto TV" "$GREEN" "解锁"; fi
}

check_starz() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://www.starz.com/us/en/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Starz" "$GRAY" "连接失败"
    elif grep -qi "not available\|outside of the United States" <<<"$body"; then print_item "Starz" "$RED" "不支持"
    else print_item "Starz" "$GREEN" "解锁"; fi
}

check_amc() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.amcplus.com/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "AMC+" "$GRAY" "连接失败"
    elif [[ "$code" == "403" ]] || grep -qi "not-available" <<<"$final_url"; then print_item "AMC+" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "AMC+" "$GREEN" "解锁"
    else print_item "AMC+" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_discovery() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.discoveryplus.com/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "Discovery+" "$GRAY" "连接失败"
    elif [[ "$code" == "403" ]] || grep -qi "unavailable" <<<"$final_url"; then print_item "Discovery+" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "Discovery+" "$GREEN" "解锁"
    else print_item "Discovery+" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_fubo() {
    local code
    code=$(http_code_of "https://www.fubo.tv/welcome")
    if [[ "$code" == "000" ]]; then print_item "Fubo TV" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Fubo TV" "$GREEN" "解锁"
    else print_item "Fubo TV" "$RED" "不支持 (HTTP $code)"; fi
}

check_sling() {
    local code
    code=$(http_code_of "https://www.sling.com/")
    if [[ "$code" == "000" ]]; then print_item "Sling TV" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Sling TV" "$GREEN" "解锁"
    else print_item "Sling TV" "$RED" "不支持 (HTTP $code)"; fi
}

check_mgm() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://www.mgmplus.com/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "MGM+" "$GRAY" "连接失败"
    elif grep -qi "only available in the U.S\|not available" <<<"$body"; then print_item "MGM+" "$RED" "不支持"
    else print_item "MGM+" "$GREEN" "解锁"; fi
}

check_cbcgem() {
    local code
    code=$(http_code_of "https://services.radio-canada.ca/media/validation/v2/?appCode=medianet&connectionType=hd&deviceType=ipad&idMedia=1&multibitrate=true&output=json&tech=hls")
    if [[ "$code" == "000" ]]; then print_item "CBC Gem (CA)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "CBC Gem (CA)" "$GREEN" "解锁"
    else print_item "CBC Gem (CA)" "$RED" "不支持 (HTTP $code)"; fi
}

check_crave() {
    local code
    code=$(http_code_of "https://www.crave.ca/en")
    if [[ "$code" == "000" ]]; then print_item "Crave (CA)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Crave (CA)" "$GREEN" "解锁"
    else print_item "Crave (CA)" "$RED" "不支持 (HTTP $code)"; fi
}

run_na() {
    print_section "北美地区流媒体 (North America)"
    check_hulu
    check_peacock
    check_espn
    check_tubi
    check_pluto
    check_starz
    check_amc
    check_discovery
    check_fubo
    check_sling
    check_mgm
    check_cbcgem
    check_crave
}

# ==================== 5. 香港地区 (Hong Kong) ====================
check_bilibili() {
    local r_hk r_tw hk=0 tw=0
    r_hk=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://api.bilibili.com/pgc/player/web/playurl?avid=473502608&cid=845838026&qn=0&type=&otype=json&ep_id=678506&fourk=1&fnver=0&fnval=16&module=bangumi" 2>/dev/null || true)
    r_tw=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://api.bilibili.com/pgc/player/web/playurl?avid=50762638&cid=100279344&qn=0&type=&otype=json&ep_id=268176&fourk=1&fnver=0&fnval=16&module=bangumi" 2>/dev/null || true)
    grep -q '"code":0' <<<"$r_hk" && hk=1
    grep -q '"code":0' <<<"$r_tw" && tw=1
    if [[ $hk -eq 1 && $tw -eq 1 ]]; then print_item "Bilibili 港澳台" "$GREEN" "解锁 (台港澳)"
    elif [[ $hk -eq 1 ]]; then print_item "Bilibili 港澳台" "$GREEN" "解锁 (仅港澳)"
    elif [[ $tw -eq 1 ]]; then print_item "Bilibili 港澳台" "$GREEN" "解锁 (仅台湾)"
    else print_item "Bilibili 港澳台" "$RED" "不支持"; fi
}

check_viu() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.viu.com" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "Viu.com" "$GRAY" "连接失败"
    elif grep -qi "no-service" <<<"$final_url"; then print_item "Viu.com" "$RED" "不支持"
    elif [[ "$code" == "200" || "$code" == "302" ]]; then print_item "Viu.com" "$GREEN" "解锁"
    else print_item "Viu.com" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_mytvsuper() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://www.mytvsuper.com/api/auth/getSession/self/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "myTV SUPER" "$GRAY" "连接失败"
    elif grep -q '"region":1' <<<"$body"; then print_item "myTV SUPER" "$GREEN" "解锁 (HK)"
    else print_item "myTV SUPER" "$RED" "不支持"; fi
}

check_nowe() {
    local body
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" -H "Content-Type: application/json" \
        -d '{"contentId":"202203151579538","contentType":"Vod","pin":"","deviceName":"Browser","deviceId":"123456","deviceType":"WEB"}' \
        "https://webtvapi.nowe.com/16/1/getVodURL" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Now E" "$GRAY" "连接失败"
    elif grep -qi "GEO_CHECK_FAIL" <<<"$body"; then print_item "Now E" "$RED" "不支持"
    else print_item "Now E" "$GREEN" "解锁"; fi
}

check_hoytv() {
    local code
    code=$(http_code_of "https://hoytv-live-stream.hoy.tv/ch78/index-fhd.m3u8")
    if [[ "$code" == "000" ]]; then print_item "HOY TV" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "HOY TV" "$GREEN" "解锁"
    else print_item "HOY TV" "$RED" "不支持 (HTTP $code)"; fi
}

run_hk() {
    print_section "香港地区流媒体 (Hong Kong)"
    check_bilibili
    check_viu
    check_mytvsuper
    check_nowe
    check_hoytv
    check_bahamut
}

# ==================== 6. 台湾地区 (Taiwan) ====================
check_bahamut() {
    local tmp_c dev_body dev_id tok_body sn page_body geo
    tmp_c=$(mktemp)
    dev_body=$("${CURL_BASE[@]}" -c "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/ajax/getdeviceid.php" 2>/dev/null || true)
    dev_id=$(grep -oE '"deviceid":"[^"]+"' <<<"$dev_body" | cut -d'"' -f4)
    if [[ -z "$dev_id" ]]; then rm -f "$tmp_c"; print_item "巴哈姆特动画疯" "$RED" "不支持"; return; fi
    tok_body=$("${CURL_BASE[@]}" -b "$tmp_c" -c "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/ajax/token.php?adID=89422&sn=37783&device=${dev_id}" 2>/dev/null || true)
    sn=$(grep -oE '"animeSn":[0-9]+' <<<"$tok_body" | head -n1)
    if [[ -z "$sn" ]]; then rm -f "$tmp_c"; print_item "巴哈姆特动画疯" "$RED" "不支持"; return; fi
    page_body=$("${CURL_BASE[@]}" -b "$tmp_c" -A "$UA_WIN" "https://ani.gamer.com.tw/" 2>/dev/null || true)
    rm -f "$tmp_c"
    geo=$(grep -oE 'data-geo="[A-Za-z]{2}"' <<<"$page_body" | head -n1 | cut -d'"' -f2 | tr '[:lower:]' '[:upper:]')
    print_item "巴哈姆特动画疯" "$GREEN" "解锁${geo:+ (Region: $geo)}"
}

check_kktv() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://api.kktv.me/v3/ipcheck" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "KKTV" "$GRAY" "连接失败"
    elif grep -q '"is_allowed":true' <<<"$body"; then print_item "KKTV" "$GREEN" "解锁 (TW)"
    else print_item "KKTV" "$RED" "不支持"; fi
}

check_litv() {
    local body
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","id":1,"method":"AssetService.GetUrl","params":{"AssetId":"vod44868-010001M001_800K","MediaType":"vod"}}' \
        "https://www.litv.tv/vod/ajax/getUrl" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "LiTV" "$GRAY" "连接失败"
    elif grep -qi "outside\|not available\|error" <<<"$body" && ! grep -q "fullpath" <<<"$body"; then print_item "LiTV" "$RED" "不支持"
    elif grep -q "fullpath" <<<"$body"; then print_item "LiTV" "$GREEN" "解锁 (TW)"
    else print_item "LiTV" "$RED" "不支持"; fi
}

check_myvideo() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.myvideo.net.tw/login.do" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "MyVideo" "$GRAY" "连接失败"
    elif grep -qi "serviceArea" <<<"$final_url" || [[ "$code" == "403" ]]; then print_item "MyVideo" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "MyVideo" "$GREEN" "解锁 (TW)"
    else print_item "MyVideo" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_linetv() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://www.linetv.tw/api/part/11829/eps/1/part?chocomemberId=" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "LineTV.TW" "$GRAY" "连接失败"
    elif grep -q '"countryCode":228' <<<"$body"; then print_item "LineTV.TW" "$GREEN" "解锁 (TW)"
    else print_item "LineTV.TW" "$RED" "不支持"; fi
}

check_hamivideo() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://hamivideo.hinet.net/api/play.do?id=OTT_LIVE_0000001744&freeProduct=1" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Hami Video" "$GRAY" "连接失败"
    elif grep -q '"code":"06001-107"' <<<"$body"; then print_item "Hami Video" "$GREEN" "解锁 (TW)"
    else print_item "Hami Video" "$RED" "不支持"; fi
}

check_catchplay() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://sunapi.catchplay.com/geo" -H "authorization: Basic NTQ3MzM0NDgtYTU3Yi00MjU2LWE4MTEtMzdlYzNkNjJmM2E0Ok90QzRMcW0xaW5qV1l6V1k=" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "CatchPlay+" "$GRAY" "连接失败"
    elif grep -q '"code":"100016"' <<<"$body"; then print_item "CatchPlay+" "$RED" "不支持"
    elif grep -q '"isoCode"' <<<"$body"; then
        local iso; iso=$(grep -oE '"isoCode":"[A-Z]{2}"' <<<"$body" | cut -d'"' -f4)
        print_item "CatchPlay+" "$GREEN" "解锁 (Region: $iso)"
    else print_item "CatchPlay+" "$RED" "不支持"; fi
}

run_tw() {
    print_section "台湾地区流媒体 (Taiwan)"
    check_bahamut
    check_bilibili
    check_kktv
    check_litv
    check_myvideo
    check_linetv
    check_hamivideo
    check_catchplay
}

# ==================== 7. 日本地区 (Japan) ====================
check_abema() {
    local body loc
    body=$("${CURL_BASE[@]}" -A "$UA_ANDROID" "https://api.abema.io/v1/ip/check?device=android" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Abema TV" "$GRAY" "连接失败"; return; fi
    loc=$(grep -oE '"isoCountryCode":"[A-Z]{2}"' <<<"$body" | head -n1 | cut -d'"' -f4)
    if [[ "$loc" == "JP" ]]; then print_item "Abema TV" "$GREEN" "解锁 (JP)"
    elif [[ -n "$loc" ]]; then print_item "Abema TV" "$YELLOW" "仅海外版 (Region: $loc)"
    else print_item "Abema TV" "$RED" "不支持"; fi
}

check_dmm() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://www.dmm.com/top/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "DMM / FANZA" "$GRAY" "连接失败"
    elif grep -qi "not-available-in-your-region" <<<"$final_url" || [[ "$code" == "403" ]]; then print_item "DMM / FANZA" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "DMM / FANZA" "$GREEN" "解锁 (JP)"
    else print_item "DMM / FANZA" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_niconico() {
    local body
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://www.nicovideo.jp/watch/so40278367" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Niconico" "$GRAY" "连接失败"
    elif grep -qi "同じ地域から\|not available in your country" <<<"$body"; then print_item "Niconico" "$RED" "不支持"
    else print_item "Niconico" "$GREEN" "解锁"; fi
}

check_tver() {
    local body
    body=$("${CURL_BASE[@]}" -X POST -A "$UA_WIN" -d "device_type=pc" "https://platform-api.tver.jp/v2/api/platform_users/browser/create" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "TVer" "$GRAY" "连接失败"
    elif grep -q '"platform_uid"' <<<"$body"; then print_item "TVer" "$GREEN" "解锁 (JP)"
    else print_item "TVer" "$RED" "不支持"; fi
}

check_unext() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://cc.unext.jp/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "U-NEXT" "$GRAY" "连接失败"
    elif grep -qi "not available\|日本国内" <<<"$body"; then print_item "U-NEXT" "$RED" "不支持"
    else print_item "U-NEXT" "$GREEN" "解锁 (JP)"; fi
}

check_hulujp() {
    local info code final_url
    info=$("${CURL_BASE[@]}" -L -A "$UA_WIN" -o /dev/null -w "%{http_code}|%{url_effective}" "https://id.hulu.jp/" 2>/dev/null || echo "000|")
    code="${info%%|*}"; final_url="${info#*|}"
    if [[ "$code" == "000" ]]; then print_item "Hulu Japan" "$GRAY" "连接失败"
    elif grep -qi "restrict" <<<"$final_url" || [[ "$code" == "403" ]]; then print_item "Hulu Japan" "$RED" "不支持"
    elif [[ "$code" == "200" ]]; then print_item "Hulu Japan" "$GREEN" "解锁 (JP)"
    else print_item "Hulu Japan" "$YELLOW" "未知 (HTTP $code)"; fi
}

check_radiko() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://radiko.jp/area" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Radiko" "$GRAY" "连接失败"
    elif grep -q "OUT" <<<"$body"; then print_item "Radiko" "$RED" "不支持"
    elif grep -q "JP" <<<"$body"; then print_item "Radiko" "$GREEN" "解锁 (JP)"
    else print_item "Radiko" "$RED" "不支持"; fi
}

check_rakutentv_jp() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://tv.rakuten.co.jp/" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Rakuten TV JP" "$GRAY" "连接失败"
    elif grep -qi "error/403\|not available" <<<"$body"; then print_item "Rakuten TV JP" "$RED" "不支持"
    else print_item "Rakuten TV JP" "$GREEN" "解锁"; fi
}

run_jp() {
    print_section "日本地区流媒体 (Japan)"
    check_abema
    check_dmm
    check_niconico
    check_tver
    check_unext
    check_hulujp
    check_radiko
    check_rakutentv_jp
}

# ==================== 8. 欧洲地区 (Europe) ====================
check_bbc() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://open.live.bbc.co.uk/mediaselector/6/select/version/2.0/mediaset/pc/vpid/bbc_one_london/format/json/jsfunc/JS_callbacks0" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "BBC iPlayer (UK)" "$GRAY" "连接失败"
    elif grep -q "geolocation" <<<"$body"; then print_item "BBC iPlayer (UK)" "$RED" "不支持"
    elif grep -q "media" <<<"$body"; then print_item "BBC iPlayer (UK)" "$GREEN" "解锁 (UK)"
    else print_item "BBC iPlayer (UK)" "$RED" "不支持"; fi
}

check_itvx() {
    local code
    code=$(http_code_of "https://www.itv.com/")
    if [[ "$code" == "000" ]]; then print_item "ITVX (UK)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "ITVX (UK)" "$GREEN" "解锁 (UK)"
    else print_item "ITVX (UK)" "$RED" "不支持 (HTTP $code)"; fi
}

check_channel4() {
    local code
    code=$(http_code_of "https://www.channel4.com/")
    if [[ "$code" == "000" ]]; then print_item "Channel 4 (UK)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Channel 4 (UK)" "$GREEN" "解锁 (UK)"
    else print_item "Channel 4 (UK)" "$RED" "不支持 (HTTP $code)"; fi
}

check_joyn() {
    local code
    code=$(http_code_of "https://www.joyn.de/")
    if [[ "$code" == "000" ]]; then print_item "Joyn (DE)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Joyn (DE)" "$GREEN" "解锁 (DE)"
    else print_item "Joyn (DE)" "$RED" "不支持 (HTTP $code)"; fi
}

check_zdf() {
    local code
    code=$(http_code_of "https://www.zdf.de/")
    if [[ "$code" == "000" ]]; then print_item "ZDF (DE)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "ZDF (DE)" "$GREEN" "解锁 (DE)"
    else print_item "ZDF (DE)" "$RED" "不支持 (HTTP $code)"; fi
}

check_francetv() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://geoftv-a.akamaihd.net/ws/edgescape.json" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "France TV (FR)" "$GRAY" "连接失败"
    elif grep -q '"country_code":"FR"' <<<"$body"; then print_item "France TV (FR)" "$GREEN" "解锁 (FR)"
    else print_item "France TV (FR)" "$RED" "不支持"; fi
}

check_raiplay() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://mediapolisvod.rai.it/relinker/relinkerServlet.htm?cont=20135776&output=16" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "RaiPlay (IT)" "$GRAY" "连接失败"
    elif grep -qi "estero\|not available" <<<"$body"; then print_item "RaiPlay (IT)" "$RED" "不支持"
    else print_item "RaiPlay (IT)" "$GREEN" "解锁 (IT)"; fi
}

run_eu() {
    print_section "欧洲地区流媒体 (Europe)"
    check_bbc
    check_itvx
    check_channel4
    check_joyn
    check_zdf
    check_francetv
    check_raiplay
}

# ==================== 9. 韩国地区 (South Korea) ====================
check_wavve() {
    local body
    body=$("${CURL_BASE[@]}" -A "$UA_WIN" "https://apis.wavve.com/cf/supermultisections/GN51?uip=&apikey=E5F3E0D30947AA5440556471321BB6D9&credential=none&device=pc&drm=wm&partner=pooq&pooqzone=none&region=kor&targetage=all" 2>/dev/null || true)
    if [[ -z "$body" ]]; then print_item "Wavve (KR)" "$GRAY" "连接失败"
    elif grep -q '"resultcode":"200"' <<<"$body"; then print_item "Wavve (KR)" "$GREEN" "解锁 (KR)"
    else print_item "Wavve (KR)" "$RED" "不支持"; fi
}

check_tving() {
    local code
    code=$(http_code_of "https://api.tving.com/v2/media/stream/info?info=y&networkCode=CSND0900&osCode=CSOD0900&teleCode=CSCD0900&apiKey=1e7952d0917d6aab1f0293a063697610&mediaCode=E001427585")
    if [[ "$code" == "000" ]]; then print_item "Tving (KR)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Tving (KR)" "$GREEN" "解锁 (KR)"
    else print_item "Tving (KR)" "$RED" "不支持 (HTTP $code)"; fi
}

check_coupang() {
    local code
    code=$(http_code_of "https://www.coupangplay.com/")
    if [[ "$code" == "000" ]]; then print_item "Coupang Play (KR)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Coupang Play (KR)" "$GREEN" "解锁 (KR)"
    else print_item "Coupang Play (KR)" "$RED" "不支持 (HTTP $code)"; fi
}

check_soop() {
    local code
    code=$(http_code_of "https://www.sooplive.co.kr/")
    if [[ "$code" == "000" ]]; then print_item "SOOP / AfreecaTV" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "SOOP / AfreecaTV" "$GREEN" "解锁"
    else print_item "SOOP / AfreecaTV" "$RED" "不支持 (HTTP $code)"; fi
}

run_kr() {
    print_section "韩国地区流媒体 (South Korea)"
    check_wavve
    check_tving
    check_coupang
    check_soop
}

# ==================== 10. 东南亚与大洋洲 (SEA & Oceania) ====================
check_mewatch() {
    local code
    code=$(http_code_of "https://www.mewatch.sg/")
    if [[ "$code" == "000" ]]; then print_item "meWATCH (SG)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "meWATCH (SG)" "$GREEN" "解锁 (SG)"
    else print_item "meWATCH (SG)" "$RED" "不支持 (HTTP $code)"; fi
}

check_iqiyi() {
    local body loc
    body=$("${CURL_BASE[@]}" -L -A "$UA_WIN" "https://www.iq.com/" 2>/dev/null || true)
    loc=$(grep -oE 'mod=[a-z]{2}' <<<"$body" | head -n1 | cut -d= -f2 | tr '[:lower:]' '[:upper:]')
    if [[ -n "$loc" ]]; then print_item "iQIYI International" "$GREEN" "解锁 (Region: $loc)"
    elif [[ -n "$body" ]]; then print_item "iQIYI International" "$GREEN" "解锁"
    else print_item "iQIYI International" "$GRAY" "连接失败"; fi
}

check_stan() {
    local code
    code=$(http_code_of "https://www.stan.com.au/")
    if [[ "$code" == "000" ]]; then print_item "Stan (AU)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "Stan (AU)" "$GREEN" "解锁 (AU)"
    else print_item "Stan (AU)" "$RED" "不支持 (HTTP $code)"; fi
}

check_7plus() {
    local code
    code=$(http_code_of "https://7plus.com.au/")
    if [[ "$code" == "000" ]]; then print_item "7plus (AU)" "$GRAY" "连接失败"
    elif [[ "$code" == "200" ]]; then print_item "7plus (AU)" "$GREEN" "解锁 (AU)"
    else print_item "7plus (AU)" "$RED" "不支持 (HTTP $code)"; fi
}

run_sea() {
    print_section "东南亚与大洋洲流媒体 (SEA & Oceania)"
    check_mewatch
    check_iqiyi
    check_viu
    check_stan
    check_7plus
}

# ==================== 交互菜单与主流程 ====================
echo -e "${BOLD}${BLUE}>>> 现代流媒体 & AI 地区解锁检测脚本 v${VERSION} <<<${RESET}"
[[ -n "$IFACE" ]] && echo -e "${GRAY}出口网卡: ${IFACE}${RESET}"
[[ -n "$PROXY" ]] && echo -e "${GRAY}使用代理: ${PROXY}${RESET}"

check_base_info

if [[ -z "$REGION_SEL" ]]; then
    echo -e "\n${BOLD}请选择要检测的地区分组:${RESET}"
    echo -e "  ${CYAN}[0]${RESET} 仅测 跨国流媒体 + AI 服务 (Global + AI)"
    echo -e "  ${CYAN}[1]${RESET} 台湾地区 (Taiwan)"
    echo -e "  ${CYAN}[2]${RESET} 香港地区 (Hong Kong)"
    echo -e "  ${CYAN}[3]${RESET} 日本地区 (Japan)"
    echo -e "  ${CYAN}[4]${RESET} 北美地区 (North America)"
    echo -e "  ${CYAN}[5]${RESET} 欧洲地区 (Europe)"
    echo -e "  ${CYAN}[6]${RESET} 韩国地区 (South Korea)"
    echo -e "  ${CYAN}[7]${RESET} 东南亚 / 大洋洲 (SEA & Oceania)"
    echo -e "  ${CYAN}[8]${RESET} 仅测 AI 服务 (AI Only)"
    echo -e "  ${CYAN}[9]${RESET} 全部地区全量检测 (All Regions)"
    printf "\n请输入编号 [默认 0]: "
    if [[ -r /dev/tty ]]; then
        read -r REGION_SEL </dev/tty || REGION_SEL="0"
    else
        read -r REGION_SEL || REGION_SEL="0"
    fi
    [[ -z "$REGION_SEL" ]] && REGION_SEL="0"
fi

case "${REGION_SEL,,}" in
    0|global)
        run_ai; run_global ;;
    1|tw|taiwan)
        run_ai; run_global; run_tw ;;
    2|hk|hongkong)
        run_ai; run_global; run_hk ;;
    3|jp|japan)
        run_ai; run_global; run_jp ;;
    4|na|us|america)
        run_ai; run_global; run_na ;;
    5|eu|europe)
        run_ai; run_global; run_eu ;;
    6|kr|korea)
        run_ai; run_global; run_kr ;;
    7|sea|sg|au)
        run_ai; run_global; run_sea ;;
    8|ai)
        run_ai ;;
    9|all)
        run_ai; run_global; run_na; run_hk; run_tw; run_jp; run_eu; run_kr; run_sea ;;
    *)
        echo -e "${RED}无效选项: ${REGION_SEL}${RESET}"
        usage
        exit 1 ;;
esac

echo -e "\n${GREEN}检测完成！${RESET}\n"
