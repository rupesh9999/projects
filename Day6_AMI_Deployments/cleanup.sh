#!/bin/bash

# Cleanup script to remove resources created during the AMI Challenge

set -e

# Source configuration
source ./variables.sh

echo "=== Cleaning up resources ==="

# Terminate target instance
if [ -n "$TARGET_INSTANCE_ID" ]; then
    echo "Terminating target instance: $TARGET_INSTANCE_ID"
    aws ec2 terminate-instances --instance-ids "$TARGET_INSTANCE_ID" --region "$TARGET_REGION"
    aws ec2 wait instance-terminated --instance-ids "$TARGET_INSTANCE_ID" --region "$TARGET_REGION"
    echo "Target instance terminated"
fi

# Delete volumes
if [ -n "$NEW_VOLUME_ID" ]; then
    echo "Deleting volume: $NEW_VOLUME_ID"
    aws ec2 delete-volume --volume-id "$NEW_VOLUME_ID" --region "$TARGET_REGION"
    echo "Volume deleted"
fi

# Delete snapshots
if [ -n "$COPIED_SNAPSHOT_ID" ]; then
    echo "Deleting copied snapshot: $COPIED_SNAPSHOT_ID"
    aws ec2 delete-snapshot --snapshot-id "$COPIED_SNAPSHOT_ID" --region "$TARGET_REGION"
    echo "Copied snapshot deleted"
fi

# Delete AMIs
if [ -n "$COPIED_AMI_ID" ]; then
    echo "Deregistering copied AMI: $COPIED_AMI_ID"
    aws ec2 deregister-image --image-id "$COPIED_AMI_ID" --region "$TARGET_REGION"
    echo "Copied AMI deregistered"
fi

if [ -n "$SOURCE_AMI_ID" ]; then
    echo "Deregistering source AMI: $SOURCE_AMI_ID"
    aws ec2 deregister-image --image-id "$SOURCE_AMI_ID" --region "$SOURCE_REGION"
    echo "Source AMI deregistered"
fi

# Delete security groups
if [ -n "$SECURITY_GROUP_NAME" ]; then
    # Get security group IDs
    SOURCE_SG_ID=$(aws ec2 describe-security-groups \
        --group-names "$SECURITY_GROUP_NAME" \
        --region "$SOURCE_REGION" \
        --query 'SecurityGroups[0].GroupId' \
        --output text 2>/dev/null || echo "")

    TARGET_SG_ID=$(aws ec2 describe-security-groups \
        --group-names "${SECURITY_GROUP_NAME}-target" \
        --region "$TARGET_REGION" \
        --query 'SecurityGroups[0].GroupId' \
        --output text 2>/dev/null || echo "")

    if [ -n "$SOURCE_SG_ID" ]; then
        echo "Deleting source security group: $SOURCE_SG_ID"
        aws ec2 delete-security-group --group-id "$SOURCE_SG_ID" --region "$SOURCE_REGION"
        echo "Source security group deleted"
    fi

    if [ -n "$TARGET_SG_ID" ]; then
        echo "Deleting target security group: $TARGET_SG_ID"
        aws ec2 delete-security-group --group-id "$TARGET_SG_ID" --region "$TARGET_REGION"
        echo "Target security group deleted"
    fi
fi

echo "Cleanup completed!"
echo "Note: Some resources may take time to be fully deleted. Check AWS console if needed."