#!/bin/bash
# Kiem chung Weighted, Latency, Geolocation bang cach hoi thang name server cua Route 53.
# Chay: TUAN=tuan4 bash scripts/kiem-thu-policy.sh   -> log trong docs/bang-chung/tuan4/ (mac dinh tuan2)
set -eu
source scripts/common.sh

{ echo "# $(now) | name server $NS | weighted.$ZONE, 100 truy van, trong so 70 (us-east-1) / 30 (us-west-2)"
  for i in $(seq 100); do dig +short @"$NS" "weighted.$ZONE" | region; done | sort | uniq -c
  echo; echo "# Mot truy van day du:"; dig @"$NS" "weighted.$ZONE"
} | tee "$OUT/weighted.log"

# +subnet gia lap nguoi dung o dia chi do (EDNS Client Subnet); IP da doi chieu voi ip-ranges.json cua AWS va RDAP
IPS="3.80.0.0:AWS-us-east-1 35.160.0.0:AWS-us-west-2 203.162.4.0:Viet-Nam 88.198.0.0:Duc"
for name in latency geo; do
  { echo "# $(now) | name server $NS | $name.$ZONE"
    printf '%-13s %-15s %s\n' "IP-gia-lap" "Vi-tri" "Route53-tra-ve"
    for x in $IPS; do
      ip=${x%%:*}
      printf '%-13s %-15s %s\n' "$ip" "${x#*:}" "$(dig +short +subnet="$ip"/24 @"$NS" "$name.$ZONE" | region)"
    done
    echo; echo "# Mot truy van day du (IP Viet Nam):"; dig +subnet=203.162.4.0/24 @"$NS" "$name.$ZONE"
  } | tee "$OUT/$name.log"
done
