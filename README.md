# Route 53 Routing Policies: Weighted, Latency, Failover, Geolocation

Cao Cự Giang - MSSV 22110132. Môi trường: AWS Learner Lab, `us-east-1` (chính) và `us-west-2` (dự phòng).

![Sơ đồ kiến trúc](docs/so-do-kien-truc.png)

## Cấu trúc

| Đường dẫn | Nội dung |
|---|---|
| `infra/region.yaml` | CloudFormation cho 1 region: VPC, 2 public subnet, 2 EC2 t3.micro (Apache), ALB |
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

## Dọn dẹp

```bash
aws cloudformation delete-stack --region us-east-1 --stack-name r53lab-use1
aws cloudformation delete-stack --region us-west-2 --stack-name r53lab-usw2
```

## Phần có hỗ trợ của AI

Claude (Anthropic) hỗ trợ viết `infra/region.yaml` và README này. Sơ đồ kiến trúc do sinh viên tự vẽ.
