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

# Ensure key pair exists in target region (create if needed)
if ! aws ec2 describe-key-pairs --key-names "$KEY_NAME" --region "$TARGET_REGION" >/dev/null 2>&1; then
    echo "Key pair '$KEY_NAME' not found in $TARGET_REGION, creating new key pair..."
    TARGET_KEY_NAME="${KEY_NAME}-target"
    aws ec2 create-key-pair \
        --key-name "$TARGET_KEY_NAME" \
        --region "$TARGET_REGION" \
        --query 'KeyPairId' \
        --output text >/dev/null
    echo "Created key pair '$TARGET_KEY_NAME' in $TARGET_REGION."
    echo "Note: You may need to download the private key from AWS console or use the same key material."
else
    TARGET_KEY_NAME="$KEY_NAME"
    echo "Using existing key pair '$TARGET_KEY_NAME' in $TARGET_REGION."
fi

# Create security group in target region (idempotent: reuse existing if already present)
if TARGET_SG_ID=$(aws ec2 create-security-group \
    --group-name "${SECURITY_GROUP_NAME}-target" \
    --description "Security group for AMI Challenge in target region" \
    --region "$TARGET_REGION" \
    --query 'GroupId' \
    --output text 2>/dev/null); then
  echo "Created security group in target region: $TARGET_SG_ID"
else
  echo "Security group '${SECURITY_GROUP_NAME}-target' already exists, retrieving GroupId..."
  TARGET_SG_ID=$(aws ec2 describe-security-groups \
    --filters "Name=group-name,Values=${SECURITY_GROUP_NAME}-target" \
    --region "$TARGET_REGION" \
    --query 'SecurityGroups[0].GroupId' \
    --output text)
  echo "Using existing security group: $TARGET_SG_ID"
fi

# Add rules to security group
aws ec2 authorize-security-group-ingress \
    --group-id "$TARGET_SG_ID" \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0 \
    --region "$TARGET_REGION" || echo "SSH ingress rule may already exist for $TARGET_SG_ID"

aws ec2 authorize-security-group-ingress \
    --group-id "$TARGET_SG_ID" \
    --protocol tcp \
    --port 80 \
    --cidr 0.0.0.0/0 \
    --region "$TARGET_REGION" || echo "HTTP ingress rule may already exist for $TARGET_SG_ID"

# Launch instance from copied AMI
TARGET_INSTANCE_ID=$(aws ec2 run-instances \
    --image-id "$COPIED_AMI_ID" \
    --count 1 \
    --instance-type "$INSTANCE_TYPE" \
    --key-name "$TARGET_KEY_NAME" \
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