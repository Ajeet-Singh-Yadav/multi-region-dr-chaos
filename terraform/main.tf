terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  alias  = "mumbai"
  region = "ap-south-1"
}

provider "aws" {
  alias  = "singapore"
  region = "ap-southeast-1"
}

data "aws_ami" "ubuntu_mumbai" {
  provider    = aws.mumbai
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

data "aws_ami" "ubuntu_singapore" {
  provider    = aws.singapore
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

resource "aws_security_group" "phoenix_sg_mumbai" {
  provider    = aws.mumbai
  name        = "phoenix-sg-mumbai"
  description = "Allow HTTP and SSH"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "phoenix_sg_singapore" {
  provider    = aws.singapore
  name        = "phoenix-sg-singapore"
  description = "Allow HTTP and SSH"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "phoenix_primary_mumbai" {
  provider               = aws.mumbai
  ami                    = data.aws_ami.ubuntu_mumbai.id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.phoenix_sg_mumbai.id]

  user_data = <<-EOT
    #!/bin/bash
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    sysctl -w vm.swappiness=10
    echo 'vm.swappiness=10' >> /etc/sysctl.conf

    curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--disable traefik --disable metrics-server --disable local-storage --write-kubeconfig-mode 644" sh -
    echo 'export KUBECONFIG=/etc/rancher/k3s/k3s.yaml' >> /home/ubuntu/.bashrc
    sleep 15

    cat <<'EOF' > /var/lib/rancher/k3s/server/manifests/phoenix.yaml
    apiVersion: v1
    kind: ConfigMap
    metadata:
      name: phoenix-html
    data:
      index.html: |
        <!DOCTYPE html>
        <html>
        <head><title>Project Phoenix</title></head>
        <body style="font-family: Arial; text-align: center; margin-top: 80px;">
          <h1>Project Phoenix: Multi-Region Disaster Recovery</h1>
          <p>Active Cloud Node: <strong style="color: green;">MUMBAI (ap-south-1) - PRIMARY REGION</strong></p>
        </body>
        </html>
    ---
    apiVersion: apps/v1
    kind: Deployment
    metadata:
      name: phoenix-web
    spec:
      replicas: 2
      selector:
        matchLabels:
          app: phoenix
      template:
        metadata:
          labels:
            app: phoenix
        spec:
          containers:
          - name: nginx
            image: nginx:alpine
            ports:
            - containerPort: 80
            volumeMounts:
            - name: html
              mountPath: /usr/share/nginx/html
          volumes:
          - name: html
            configMap:
              name: phoenix-html
    ---
    apiVersion: v1
    kind: Service
    metadata:
      name: phoenix-lb
    spec:
      type: LoadBalancer
      selector:
        app: phoenix
      ports:
      - port: 80
        targetPort: 80
    EOF
  EOT

  tags = {
    Name = "Phoenix-Primary-Mumbai"
  }
}

resource "aws_instance" "phoenix_secondary_singapore" {
  provider               = aws.singapore
  ami                    = data.aws_ami.ubuntu_singapore.id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.phoenix_sg_singapore.id]

  user_data = <<-EOT
    #!/bin/bash
    curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--disable traefik" sh -
    sleep 15
    cat <<'EOF' > /var/lib/rancher/k3s/server/manifests/phoenix.yaml
    apiVersion: v1
    kind: ConfigMap
    metadata:
      name: phoenix-html
    data:
      index.html: |
        <!DOCTYPE html>
        <html>
        <head><title>Project Phoenix</title></head>
        <body style="font-family: Arial; text-align: center; margin-top: 80px;">
          <h1>Project Phoenix: Multi-Region Disaster Recovery</h1>
          <p>Active Cloud Node: <strong style="color: #d97706;">SINGAPORE (ap-southeast-1) - SECONDARY FAILOVER</strong></p>
        </body>
        </html>
    ---
    apiVersion: apps/v1
    kind: Deployment
    metadata:
      name: phoenix-web
    spec:
      replicas: 2
      selector:
        matchLabels:
          app: phoenix
      template:
        metadata:
          labels:
            app: phoenix
        spec:
          containers:
          - name: nginx
            image: nginx:alpine
            ports:
            - containerPort: 80
            volumeMounts:
            - name: html
              mountPath: /usr/share/nginx/html
          volumes:
          - name: html
            configMap:
              name: phoenix-html
    ---
    apiVersion: v1
    kind: Service
    metadata:
      name: phoenix-lb
    spec:
      type: LoadBalancer
      selector:
        app: phoenix
      ports:
      - port: 80
        targetPort: 80
    EOF
  EOT

  tags = {
    Name = "Phoenix-Secondary-Singapore"
  }
}

output "mumbai_primary_ip" {
  value = aws_instance.phoenix_primary_mumbai.public_ip
}

output "singapore_secondary_ip" {
  value = aws_instance.phoenix_secondary_singapore.public_ip
}