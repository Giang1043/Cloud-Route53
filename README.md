# Route 53 Routing Policies: Weighted, Latency, Failover, Geolocation

Cao Cự Giang - MSSV 22110132. Môi trường: AWS Learner Lab, `us-east-1` (chính) và `us-west-2` (dự phòng).

![Sơ đồ kiến trúc](docs/so-do-kien-truc.png)

## Cấu trúc

| Đường dẫn | Nội dung |
|---|---|
| `infra/region.yaml` | CloudFormation cho 1 region: VPC, 2 public subnet, 2 EC2 t3.micro (Apache), ALB |
| `infra/route53.yaml` | 2 health check và 4 bộ bản ghi: failover, weighted, latency, geo |
| `scripts/` | Kiểm chứng 4 policy bằng dig, ghi log vào `docs/bang-chung/tuan2/` |
| `docs/` | Sơ đồ kiến trúc và bằng chứng (`docs/bang-chung/`) |

## Triển khai

Key pair `r53lab-usw2-key` phải được tạo trước ở `us-west-2`.

```bash
aws cloudformation deploy --region us-east-1 --stack-name r53lab-use1 \
  --template-file infra/region.yaml \
  --parameter-overrides VpcPrefix=10.10 KeyName=vockey \
  --tags Project=Route53Lab Owner=22110132

aws cloudformation deploy --region us-west-2 --stack-name r53lab-usw2 \
  --template-file infra/region.yaml \
  --parameter-overrides VpcPrefix=10.20 KeyName=r53lab-usw2-key \
  --tags Project=Route53Lab Owner=22110132
```

## Route 53 và kiểm chứng (chạy trong CloudShell, sau khi 2 stack region đã xong)

```bash
alb() { aws cloudformation describe-stacks --region $1 --stack-name $2 --query "Stacks[0].Outputs[?OutputKey=='AlbDns'].OutputValue" --output text; }
ZONE_ID=$(aws route53 list-hosted-zones-by-name --dns-name router53-22110132.com --query 'HostedZones[0].Id' --output text)
aws cloudformation deploy --region us-east-1 --stack-name r53lab-dns \
  --template-file infra/route53.yaml \
  --parameter-overrides HostedZoneId=${ZONE_ID#/hostedzone/} AlbUse1=$(alb us-east-1 r53lab-use1) AlbUsw2=$(alb us-west-2 r53lab-usw2) \
  --tags Project=Route53Lab Owner=22110132

bash scripts/kiem-thu-policy.sh   # weighted, latency, geo
bash scripts/failover.sh 1        # đo số giây failover và failback
```

## Dọn dẹp

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-dns
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-use1
aws cloudformation delete-stack --region us-west-2 --stack-name r53lab-usw2
```

