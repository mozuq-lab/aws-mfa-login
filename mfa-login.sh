#!/bin/bash
#
# MFA認証スクリプト
# 使用方法: source ./mfa-login.sh
#

# sourceコマンドで実行されているか確認
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "このスクリプトはsourceコマンドで実行してください。"
    echo ""
    echo "使用方法:"
    echo "  source ./mfa-login.sh"
    echo ""
    echo "理由: 環境変数を現在のシェルセッションに設定するため、sourceが必要です"
    exit 1
fi

# 注意: set -e は使用しない（source実行時にシェルが終了してしまうため）

# 設定
PROFILE="${AWS_PROFILE:-default}"
DURATION="${AWS_SESSION_DURATION:-3600}"

# 色付き出力
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}=== MFA認証を開始 ===${NC}"

# MFAデバイス名を入力
printf "MFAデバイスARNを入力してください（例: arn:aws:iam::123456789012:mfa/username）: "
read MFA_SERIAL < /dev/tty

if [[ -z "$MFA_SERIAL" ]]; then
    echo -e "${RED}エラー: MFAデバイスARNが入力されていません。${NC}"
    return 1
fi

# MFAコードを入力
printf "MFAコードを入力: "
read MFA_CODE < /dev/tty

if [ -z "$MFA_CODE" ]; then
    echo -e "${RED}エラー: MFAコードが入力されていません。${NC}"
    return 1
fi

echo "認証情報を取得中..."

# プロファイルからリージョンを取得（unset前に）
REGION=$(aws configure get region --profile "$PROFILE"  2>/dev/null || echo "ap-northeast-1")

# 一時認証情報を取得
CREDS=$(aws sts get-session-token \
    --profile "$PROFILE" \
    --serial-number "$MFA_SERIAL" \
    --token-code "$MFA_CODE" \
    --duration-seconds "$DURATION" \
    --output json 2>&1)

if [ $? -ne 0 ]; then
    echo -e "${RED}エラー: 一時認証情報の取得に失敗しました。${NC}"
    echo "$CREDS"
    return 1
fi

# JSONからクレデンシャルを抽出（jqを使わない方法）
# grepとsedを使用してJSONをパース
extract_json_value() {
  echo "$1" | grep -o "\"$2\": *\"[^\"]*\"" | sed "s/\"$2\": *\"//" | sed 's/"$//'
}

ACCESS_KEY_ID=$(extract_json_value "$CREDS" "AccessKeyId")
SECRET_ACCESS_KEY=$(extract_json_value "$CREDS" "SecretAccessKey")
SESSION_TOKEN=$(extract_json_value "$CREDS" "SessionToken")
EXPIRATION=$(extract_json_value "$CREDS" "Expiration")

# 環境変数に設定
export AWS_ACCESS_KEY_ID="$ACCESS_KEY_ID"
export AWS_SECRET_ACCESS_KEY="$SECRET_ACCESS_KEY"
export AWS_SESSION_TOKEN="$SESSION_TOKEN"
export AWS_DEFAULT_REGION="$REGION"

# プロファイル設定をクリア（一時認証情報を優先させるため）
unset AWS_PROFILE

echo ""
echo -e "${GREEN}認証成功!${NC}"
echo -e "リージョン: ${YELLOW}$REGION${NC}"
echo -e "有効期限: ${YELLOW}$EXPIRATION${NC}"
echo ""
