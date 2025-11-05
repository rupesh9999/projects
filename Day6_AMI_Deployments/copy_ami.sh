#!/bin/bash

# Script to copy AMI to target region

set -e

# Source configuration
source ./variables.sh

if [ -z "$SOURCE_AMI_ID" ]; then
    echo "Error: SOURCE_AMI_ID is not set. Please run launch_and_prepare_instance.sh first."
    exit 1
fi

echo "=== Copying AMI $SOURCE_AMI_ID from $SOURCE_REGION to $TARGET_REGION ==="

# Copy AMI to target region
COPIED_AMI_ID=$(aws ec2 copy-image \
    --source-image-id "$SOURCE_AMI_ID" \
    --source-region "$SOURCE_REGION" \
    --region "$TARGET_REGION" \
    --name "$COPIED_AMI_NAME" \
    --description "Copied Custom AMI for cross-region deployment" \
    --query 'ImageId' \
    --output text)

echo "AMI copy initiated. New AMI ID in target region: $COPIED_AMI_ID"

# Wait for AMI to be available in target region
echo "Waiting for copied AMI to be available..."
aws ec2 wait image-available --image-ids "$COPIED_AMI_ID" --region "$TARGET_REGION"

echo "AMI successfully copied to target region!"

# Update variables file
sed -i "s/COPIED_AMI_ID=\"\"/COPIED_AMI_ID=\"$COPIED_AMI_ID\"/" variables.sh

echo "Updated variables.sh with copied AMI ID"