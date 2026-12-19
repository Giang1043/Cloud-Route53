# Route 53 Routing Policies: Weighted, Latency, Failover, Geolocation

Cao Cự Giang - MSSV 22110132. Môi trường: AWS Learner Lab, `us-east-1` (chính) và `us-west-2` (dự phòng).

![Sơ đồ kiến trúc](docs/so-do-kien-truc.png)

## Cấu trúc

| Đường dẫn | Nội dung |
|---|---|
| `infra/region.yaml` | CloudFormation cho 1 region: VPC, 2 public subnet, 2 EC2 t3.micro (Apache), ALB |
| `infra/route53.yaml` | 2 health check và 9 bản ghi cho 4 policy: failover, weighted, latency, geo |
| `scripts/` | Kiểm chứng 4 policy bằng dig, ghi log vào `docs/bang-chung/tuan2/` |
| `docs/` | Sơ đồ kiến trúc và bằng chứng (`docs/bang-chung/`) |

## Chạy thử

Cần một tài khoản AWS (Learner Lab hoặc tài khoản thường) có quyền dùng EC2, ELB, CloudFormation và Route 53. Các lệnh chạy trong AWS CloudShell ở `us-east-1`. Template gắn sẵn `LabInstanceProfile` của Learner Lab cho EC2; tài khoản thường cần tạo instance profile cùng tên hoặc sửa dòng đó trong `infra/region.yaml`.

Tên miền không cần đăng ký thật. Script hỏi thẳng name server của hosted zone (`dig @name-server`), nên đặt tên gì cũng được.

**1. Lấy code, tạo hosted zone và key pair cho `us-west-2`**

```bash
export AWS_PAGER=""
git clone https://github.com/Giang1043/Cloud-Route53.git && cd Cloud-Route53
export ZONE=vidu-route53-lab.com      # tên miền tùy chọn
aws route53 create-hosted-zone --name $ZONE --caller-reference $(date +%s)
aws ec2 create-key-pair --region us-west-2 --key-name r53lab-usw2-key --query KeyMaterial --output text > ~/r53lab-usw2-key.pem
```

**2. Dựng 2 region và các bản ghi Route 53**

```bash
aws cloudformation deploy --region us-east-1 --stack-name r53lab-use1 --template-file infra/region.yaml \
  --parameter-overrides VpcPrefix=10.10 KeyName=vockey
aws cloudformation deploy --region us-west-2 --stack-name r53lab-usw2 --template-file infra/region.yaml \
  --parameter-overrides VpcPrefix=10.20 KeyName=r53lab-usw2-key

alb() { aws cloudformation describe-stacks --region $1 --stack-name $2 --query "Stacks[0].Outputs[?OutputKey=='AlbDns'].OutputValue" --output text; }
ZONE_ID=$(aws route53 list-hosted-zones-by-name --dns-name $ZONE --query 'HostedZones[0].Id' --output text)
aws cloudformation deploy --region us-east-1 --stack-name r53lab-dns --template-file infra/route53.yaml \
  --parameter-overrides ZoneName=$ZONE HostedZoneId=${ZONE_ID#/hostedzone/} AlbUse1=$(alb us-east-1 r53lab-use1) AlbUsw2=$(alb us-west-2 r53lab-usw2)
```

Ngoài Learner Lab thì `vockey` không có sẵn: tạo một key pair ở `us-east-1` rồi thay tên vào. Có thể mở 2 địa chỉ ALB (`alb us-east-1 r53lab-use1`) trên trình duyệt để thấy trang `Hello from <region>`.

**3. Kiểm chứng**

Chờ khoảng 2 phút cho health check chuyển sang Healthy, rồi chạy:

```bash
bash scripts/kiem-thu-policy.sh   # weighted 100 lần, latency và geo với 4 IP giả lập (dig +subnet)
bash scripts/failover.sh 1        # tắt EC2 ở us-east-1, đo số giây failover rồi failback
```

Log ghi vào `docs/bang-chung/tuan2/`. Weighted 70/30 qua 100 lần hỏi dao động khoảng 61-79 lần cho us-east-1. `failover.sh` chạy khoảng 5 phút, không nên dừng giữa chừng vì EC2 ở us-east-1 sẽ còn tắt.

**4. Xóa tài nguyên**

Xóa `r53lab-dns` trước để health check không còn kiểm tra ALB đã bị xóa.

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-dns
aws cloudformation wait stack-delete-complete --region us-east-1 --stack-name r53lab-dns
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-use1
aws cloudformation delete-stack --region us-west-2 --stack-name r53lab-usw2
aws route53 delete-hosted-zone --id $ZONE_ID
aws ec2 delete-key-pair --region us-west-2 --key-name r53lab-usw2-key
```

Hosted zone chỉ xóa được khi bản ghi của stack `r53lab-dns` đã xóa xong. Nếu còn chạy tiếp lần sau thì giữ lại hosted zone và key pair, bỏ 2 lệnh cuối.

## Kết quả (19/12/2026)

| Policy | Kết quả | Log |
|---|---|---|
| Weighted 70/30 | 69 lần us-east-1, 31 lần us-west-2 trên 100 lần hỏi | [weighted.log](docs/bang-chung/tuan2/weighted.log) |
| Latency | IP Việt Nam được trả us-west-2, IP Đức được trả us-east-1 | [latency.log](docs/bang-chung/tuan2/latency.log) |
| Geolocation | Việt Nam về us-west-2, US và Default về us-east-1 | [geo.log](docs/bang-chung/tuan2/geo.log) |
| Failover | Chuyển sang us-west-2 sau 96 giây, quay về us-east-1 sau 111 giây | [failover-1.log](docs/bang-chung/tuan2/failover-1.log) |

