#!/bin/bash

# Script to launch EC2 instance from copied AMI in target region

set -e

# Source configuration
source ./variables.sh

if [ -z "$COPIED_AMI_ID" ]; then
    echo "Error: COPIED_AMI_ID is not set. Please run copy_ami.sh first."
    exit 1
fi

echo "=== Launching instance from copied AMI $COPIED_AMI_ID in $TARGET_REGION ==="

# Create security group in target region
TARGET_SG_ID=$(aws ec2 create-security-group \
    --group-name "${SECURITY_GROUP_NAME}-target" \
    --description "Security group for AMI Challenge in target region" \
    --region "$TARGET_REGION" \
    --query 'GroupId' \
    --output text)

echo "Created security group in target region: $TARGET_SG_ID"

# Add rules to security group
aws ec2 authorize-security-group-ingress \
    --group-id "$TARGET_SG_ID" \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0 \
    --region "$TARGET_REGION"

aws ec2 authorize-security-group-ingress \
    --group-id "$TARGET_SG_ID" \
    --protocol tcp \
    --port 80 \
    --cidr 0.0.0.0/0 \
    --region "$TARGET_REGION"

# Launch instance from copied AMI
TARGET_INSTANCE_ID=$(aws ec2 run-instances \
    --image-id "$COPIED_AMI_ID" \
    --count 1 \
    --instance-type "$INSTANCE_TYPE" \
    --key-name "$KEY_NAME" \
    --security-group-ids "$TARGET_SG_ID" \
    --region "$TARGET_REGION" \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=AMI-Challenge-Target},{Key=Project,Value=AMI-Challenge}]" \
    --query 'Instances[0].InstanceId' \
    --output text)

echo "Launched instance from copied AMI: $TARGET_INSTANCE_ID"

# Wait for instance to be running
echo "Waiting for instance to be in running state..."
aws ec2 wait instance-running --instance-ids "$TARGET_INSTANCE_ID" --region "$TARGET_REGION"

# Get instance details
TARGET_PUBLIC_IP=$(aws ec2 describe-instances \
    --instance-ids "$TARGET_INSTANCE_ID" \
    --region "$TARGET_REGION" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

echo "Target instance public IP: $TARGET_PUBLIC_IP"

# Update variables file
sed -i "s/TARGET_INSTANCE_ID=\"\"/TARGET_INSTANCE_ID=\"$TARGET_INSTANCE_ID\"/" variables.sh

echo "Instance launched successfully from copied AMI!"
echo "You can access the web server at: http://$TARGET_PUBLIC_IP"