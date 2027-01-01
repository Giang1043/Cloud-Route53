#!/bin/bash
# Do so giay failover va failback: tat 2 EC2 cua us-east-1, cho failover.ZONE chuyen sang us-west-2, roi bat lai.
# Chay: TUAN=tuan4 bash scripts/failover.sh 1   (so lan do) -> docs/bang-chung/tuan4/failover-1.log (mac dinh tuan2)
set -eu
source scripts/common.sh
RUN=${1:-1}
IDS=$(aws ec2 describe-instances --region us-east-1 --output text --query 'Reservations[].Instances[].InstanceId' \
  --filters Name=tag:aws:cloudformation:stack-name,Values=r53lab-use1 Name=instance-state-name,Values=running)
[ -n "$IDS" ] || { echo "Khong thay EC2 dang chay cua stack r53lab-use1"; exit 1; }
# Doc chu ky va nguong loi that cua health check us-east-1 de ghi vao log
HC_ID=$(aws cloudformation describe-stacks --region us-east-1 --stack-name r53lab-dns --output text \
  --query "Stacks[0].Outputs[?OutputKey=='HcUse1Id'].OutputValue")
read -r HC_INT HC_FT <<<"$(aws route53 get-health-check --health-check-id "$HC_ID" --output text \
  --query 'HealthCheck.HealthCheckConfig.[RequestInterval,FailureThreshold]')"

# Hoi dig moi 5 giay toi khi failover.ZONE tra ve region $1; SECS = so giay da cho
wait_for() {
  local t0 r; t0=$(date +%s)
  while :; do
    r=$(dig +short @"$NS" "failover.$ZONE" | region)
    echo "$(date -u +%T) failover.$ZONE -> $r"
    [ "$r" = "$1" ] && break
    (( $(date +%s) - t0 < 900 )) || { echo "Qua 15 phut chua chuyen, dung lai"; exit 1; }
    sleep 5
  done
  SECS=$(( $(date +%s) - t0 ))
}

{ echo "# Lan $RUN | $(now) | name server $NS | health check $HC_INT giay x $HC_FT lan | TTL 60"
  wait_for us-east-1
  echo "$(date -u +%T) TAT EC2 us-east-1: $IDS"
  aws ec2 stop-instances --region us-east-1 --instance-ids $IDS >/dev/null
  wait_for us-west-2; FO=$SECS
  echo "$(date -u +%T) BAT LAI EC2 us-east-1"
  aws ec2 start-instances --region us-east-1 --instance-ids $IDS >/dev/null
  wait_for us-east-1
  echo "KET QUA lan $RUN: failover $FO giay, failback $SECS giay (tinh tu luc gui lenh tat/bat)"
} | tee "$OUT/failover-$RUN.log"
