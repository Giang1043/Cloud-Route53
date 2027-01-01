# Route 53 Routing Policies: Weighted, Latency, Failover, Geolocation

Cao Cự Giang - MSSV 22110132. Môi trường: AWS Learner Lab, `us-east-1` (chính) và `us-west-2` (dự phòng).

![Sơ đồ kiến trúc](docs/so-do-kien-truc.png)

## Cấu trúc

| Đường dẫn | Nội dung |
|---|---|
| `infra/region.yaml` | CloudFormation cho 1 region: VPC, 2 public subnet, 2 EC2 t3.micro (Apache), ALB |
| `infra/route53.yaml` | 2 health check và 9 bản ghi cho 4 policy: failover, weighted, latency, geo. Có thêm SNS topic và CloudWatch alarm gửi email khi truyền tham số `AlertEmail` |
| `scripts/` | Kiểm chứng 4 policy bằng dig, ghi log vào `docs/bang-chung/<TUAN>/` (mặc định `tuan2`) |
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
  --parameter-overrides ZoneName=$ZONE HostedZoneId=${ZONE_ID#/hostedzone/} AlbUse1=$(alb us-east-1 r53lab-use1) AlbUsw2=$(alb us-west-2 r53lab-usw2) \
    HcInterval=10 AlertEmail=email-cua-ban@example.com
```

`route53.yaml` có 2 tham số tùy chọn:

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `HcInterval` | 30 | Chu kỳ health check, chọn 10 hoặc 30 giây. Chu kỳ 10 giây failover nhanh hơn nhưng AWS tính phí cao hơn. Health check không đổi được chu kỳ sau khi tạo, nên đổi giá trị này thì CloudFormation tạo health check mới. |
| `AlertEmail` | trống | Có email thì stack tạo thêm SNS topic `r53lab-canh-bao` và alarm `r53lab-hc-use1`. Alarm gửi email khi health check us-east-1 lỗi (ALARM) và khi khỏe lại (OK). Để trống thì bỏ qua 2 tài nguyên này. |

Nếu có `AlertEmail`, AWS gửi thư "Subscription Confirmation" tới email đó. Phải bấm Confirm subscription thì mới nhận được cảnh báo. Alarm chỉ đặt ở `us-east-1` vì metric `HealthCheckStatus` của Route 53 chỉ có ở region này. Kiểm tra trạng thái alarm:

```bash
aws cloudwatch describe-alarms --region us-east-1 --alarm-names r53lab-hc-use1 --query 'MetricAlarms[0].StateValue' --output text
```

Ngoài Learner Lab thì `vockey` không có sẵn: tạo một key pair ở `us-east-1` rồi thay tên vào. Có thể mở 2 địa chỉ ALB (`alb us-east-1 r53lab-use1`) trên trình duyệt để thấy trang `Hello from <region>`.

**3. Kiểm chứng**

Chờ khoảng 2 phút cho health check chuyển sang Healthy (và alarm về `OK` nếu có email), rồi chạy:

```bash
TUAN=thu-nghiem bash scripts/kiem-thu-policy.sh  # weighted 100 lần, latency và geo với 4 IP giả lập (dig +subnet)
TUAN=thu-nghiem bash scripts/failover.sh 1       # tắt EC2 ở us-east-1, đo số giây failover rồi failback
```

Biến `TUAN` chọn thư mục log trong `docs/bang-chung/`, bỏ trống thì ghi vào `tuan2`. Đặt tên khác `tuan2`-`tuan4` để không ghi đè log có sẵn trong repo. Dòng đầu log failover in chu kỳ và ngưỡng đọc từ health check thật trên AWS. Weighted 70/30 qua 100 lần hỏi dao động khoảng 61-79 lần cho us-east-1. `failover.sh` chạy 2-5 phút tùy chu kỳ, không nên dừng giữa chừng vì EC2 ở us-east-1 sẽ còn tắt. Nếu có email, mỗi lần chạy sẽ nhận 1 thư ALARM và 1 thư OK, thư đến chậm hơn lúc DNS đổi 1-2 phút vì metric tính theo từng phút. Nên chờ alarm về `OK` rồi mới chạy lần tiếp theo.

**4. Xóa tài nguyên**

Xóa `r53lab-dns` trước để health check không còn kiểm tra ALB đã bị xóa. Stack này xóa luôn SNS topic và alarm.

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-dns
aws cloudformation wait stack-delete-complete --region us-east-1 --stack-name r53lab-dns
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-use1
aws cloudformation delete-stack --region us-west-2 --stack-name r53lab-usw2
aws route53 delete-hosted-zone --id $ZONE_ID
aws ec2 delete-key-pair --region us-west-2 --key-name r53lab-usw2-key
rm -f ~/r53lab-usw2-key.pem
```

Hosted zone chỉ xóa được khi bản ghi của stack `r53lab-dns` đã xóa xong. Nếu còn chạy tiếp lần sau thì giữ lại hosted zone và key pair, bỏ 3 lệnh cuối.

> **Lưu ý (01/01/2027):** sau mỗi phiên chạy, 3 stack (EC2, ALB, VPC, health check, bản ghi, SNS, alarm) đều đã xóa, ảnh kiểm tra ở [25-don-dep-sach.png](docs/bang-chung/tuan4/25-don-dep-sach.png). Bước dọn dẹp cuối cùng để xóa toàn bộ tài nguyên, gồm hosted zone `router53-22110132.com` và key pair `r53lab-usw2-key`, **chưa thực hiện**. Hai tài nguyên này được giữ lại để chạy lại hoặc demo khi cần, và sẽ xóa khi đồ án hoàn thành toàn bộ.

## Kết quả

Chạy lần cuối ngày 01/01/2027 với health check 10 giây, log và ảnh trong [docs/bang-chung/tuan4](docs/bang-chung/tuan4).

| Policy | Kết quả | Log |
|---|---|---|
| Weighted 70/30 | 68 lần us-east-1, 32 lần us-west-2 trên 100 lần hỏi | [weighted.log](docs/bang-chung/tuan4/weighted.log) |
| Latency | IP Virginia và Đức được trả us-east-1, IP Oregon và Việt Nam được trả us-west-2 | [latency.log](docs/bang-chung/tuan4/latency.log) |
| Geolocation | Việt Nam về us-west-2, US và Default về us-east-1 | [geo.log](docs/bang-chung/tuan4/geo.log) |
| Failover | 3 lần đều chuyển sang us-west-2 sau 50 giây, quay về us-east-1 sau 71-76 giây | [failover-1.log](docs/bang-chung/tuan4/failover-1.log) |
| Cảnh báo email | Mỗi lần đo nhận 1 thư ALARM và 1 thư OK | [alarm-history.log](docs/bang-chung/tuan4/alarm-history.log) |

So sánh chu kỳ health check (trung bình 3 lần, tính từ lúc gửi lệnh tắt hoặc bật EC2):

| Chu kỳ | Failover | Failback | Log |
|---|---|---|---|
| 30 giây (26/12/2026) | 99 giây | 118 giây | [tuan3](docs/bang-chung/tuan3) |
| 10 giây (01/01/2027) | 50 giây | 74 giây | [tuan4](docs/bang-chung/tuan4) |
