# Dung chung cho cac script. Chay tu thu muc goc cua repo trong CloudShell.
command -v dig >/dev/null || sudo dnf install -y -q bind-utils
ZONE=${ZONE:-router53-22110132.com}
ZONE_ID=$(aws route53 list-hosted-zones-by-name --dns-name "$ZONE" --query 'HostedZones[0].Id' --output text)
NS=$(aws route53 get-hosted-zone --id "$ZONE_ID" --query 'DelegationSet.NameServers[0]' --output text)
# Thu muc log theo tuan: TUAN=tuan4 bash scripts/failover.sh 1
OUT=docs/bang-chung/${TUAN:-tuan2}
mkdir -p "$OUT"
# Ten ALB co chua region, nen rut gon cau tra loi cua dig thanh ten region cho de doc
region() { grep -o 'us-east-1\|us-west-2' || echo "khong-tra-loi"; }
now() { date -u '+%F %T UTC'; }
