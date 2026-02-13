terraform {

  required_providers {

    aws = {

      source  = "hashicorp/aws"

      version = "~> 5.0"

    }

  }

}



provider "aws" {

  region = "ap-south-1"

}



# -------------------------------

# CloudWatch Log Group

# -------------------------------

resource "aws_cloudwatch_log_group" "project17" {

  name              = "/ec2/project17/logs"

  retention_in_days = 7

}



# -------------------------------

# IAM Role for CloudWatch Agent

# -------------------------------

resource "aws_iam_role" "cw_role" {

  name = "project17-cloudwatch-role"



  assume_role_policy = jsonencode({

    Version = "2012-10-17",

    Statement = [{

      Effect = "Allow",

      Action = "sts:AssumeRole",

      Principal = {

        Service = "ec2.amazonaws.com"

      }

    }]

  })

}



resource "aws_iam_role_policy_attachment" "cw_attach" {

  role       = aws_iam_role.cw_role.name

  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"

}



resource "aws_iam_instance_profile" "cw_profile" {

  name = "project17-instance-profile"

  role = aws_iam_role.cw_role.name

}



# -------------------------------

# Security Group (SSH Enabled)

# -------------------------------

resource "aws_security_group" "ssh_sg" {

  name        = "project17-ssh-sg"

  description = "Allow SSH access"



  ingress {

    from_port   = 22

    to_port     = 22

    protocol    = "tcp"

    cidr_blocks = ["0.0.0.0/0"] # Lab only

  }



  egress {

    from_port   = 0

    to_port     = 0

    protocol    = "-1"

    cidr_blocks = ["0.0.0.0/0"]

  }

}



# -------------------------------

# Ubuntu EC2 + CloudWatch Agent Setup

# -------------------------------

resource "aws_instance" "project17_ec2" {



  ami           = "ami-053b12d3152c0cc71" # Ubuntu 22.04 Mumbai

  instance_type = "t3.micro"


  vpc_security_group_ids = [aws_security_group.ssh_sg.id]



  iam_instance_profile = aws_iam_instance_profile.cw_profile.name



  tags = {

    Name = "Project17-LogForwarding"

  }
user_data = <<EOF

#!/bin/bash

set -e



# Update packages

apt update -y

apt install -y wget unzip



# -------------------------------

# Install CloudWatch Agent (Ubuntu)

# -------------------------------

wget https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb

sudo dpkg -i amazon-cloudwatch-agent.deb



# -------------------------------

# Create Agent Config File

# -------------------------------

sudo tee /opt/aws/amazon-cloudwatch-agent/bin/config.json > /dev/null <<CONFIG

{

  "agent": {

    "region": "ap-south-1"

  },

  "logs": {

    "logs_collected": {

      "files": {

        "collect_list": [

          {

            "file_path": "/var/log/syslog",

            "log_group_name": "/ec2/project17/logs",

            "log_stream_name": "{instance_id}-syslog"

          }

        ]

      }

    }

  }

}

CONFIG



# -------------------------------

# Start CloudWatch Agent

# -------------------------------

sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \

  -a fetch-config \

  -m ec2 \

  -c file:/opt/aws/amazon-cloudwatch-agent/bin/config.json \

  -s



# -------------------------------

# Send Test Log Entry

# -------------------------------

logger "Project17 Terraform Log Forwarding Successful!"

EOF

}
