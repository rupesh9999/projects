#!/bin/bash

# Script to handle volume snapshots and migration

set -e

# Source configuration
source ./variables.sh

if [ -z "$SOURCE_INSTANCE_ID" ]; then
    echo "Error: SOURCE_INSTANCE_ID is not set. Please run launch_and_prepare_instance.sh first."
    exit 1
fi

if [ -z "$TARGET_INSTANCE_ID" ]; then
    echo "Error: TARGET_INSTANCE_ID is not set. Please run launch_from_ami.sh first."
    exit 1
fi

# Check if source instance is terminated
SOURCE_INSTANCE_STATE=$(aws ec2 describe-instances \
    --instance-ids "$SOURCE_INSTANCE_ID" \
    --region "$SOURCE_REGION" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text)

if [ "$SOURCE_INSTANCE_STATE" = "terminated" ]; then
    echo "Error: Source instance $SOURCE_INSTANCE_ID is terminated. Cannot create snapshot from terminated instance."
    echo "The root volume may have been deleted on termination."
    exit 1
fi

echo "=== Creating volume snapshot in source region ==="

# Get the root volume ID of the source instance
SOURCE_VOLUME_ID=$(aws ec2 describe-instances \
    --instance-ids "$SOURCE_INSTANCE_ID" \
    --region "$SOURCE_REGION" \
    --query 'Reservations[0].Instances[0].BlockDeviceMappings[0].Ebs.VolumeId' \
    --output text)

echo "Source volume ID: $SOURCE_VOLUME_ID"

# Create snapshot of the source volume
SNAPSHOT_ID=$(aws ec2 create-snapshot \
    --volume-id "$SOURCE_VOLUME_ID" \
    --description "$SNAPSHOT_DESCRIPTION" \
    --region "$SOURCE_REGION" \
    --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=AMI-Challenge-Snapshot},{Key=Project,Value=AMI-Challenge}]" \
    --query 'SnapshotId' \
    --output text)

echo "Created snapshot: $SNAPSHOT_ID"

# Wait for snapshot to be completed
echo "Waiting for snapshot to be completed..."
aws ec2 wait snapshot-completed --snapshot-ids "$SNAPSHOT_ID" --region "$SOURCE_REGION"

echo "Snapshot completed!"

echo "=== Copying snapshot to target region ==="

# Copy snapshot to target region
COPIED_SNAPSHOT_ID=$(aws ec2 copy-snapshot \
    --source-region "$SOURCE_REGION" \
    --source-snapshot-id "$SNAPSHOT_ID" \
    --destination-region "$TARGET_REGION" \
    --description "Copied snapshot for AMI Challenge" \
    --query 'SnapshotId' \
    --output text)

echo "Snapshot copy initiated. New snapshot ID in target region: $COPIED_SNAPSHOT_ID"

# Wait for copied snapshot to be completed
echo "Waiting for copied snapshot to be completed..."
aws ec2 wait snapshot-completed --snapshot-ids "$COPIED_SNAPSHOT_ID" --region "$TARGET_REGION"

echo "Snapshot successfully copied to target region!"

echo "=== Creating volume from copied snapshot ==="

# Create volume from the copied snapshot
NEW_VOLUME_ID=$(aws ec2 create-volume \
    --snapshot-id "$COPIED_SNAPSHOT_ID" \
    --availability-zone "${TARGET_REGION}a" \
    --volume-type gp2 \
    --size "$VOLUME_SIZE" \
    --region "$TARGET_REGION" \
    --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=AMI-Challenge-Volume},{Key=Project,Value=AMI-Challenge}]" \
    --query 'VolumeId' \
    --output text)

echo "Created volume: $NEW_VOLUME_ID"

# Wait for volume to be available
echo "Waiting for volume to be available..."
aws ec2 wait volume-available --volume-ids "$NEW_VOLUME_ID" --region "$TARGET_REGION"

echo "Volume is now available!"

echo "=== Attaching volume to target instance ==="

# Attach the volume to the target instance
aws ec2 attach-volume \
    --volume-id "$NEW_VOLUME_ID" \
    --instance-id "$TARGET_INSTANCE_ID" \
    --device /dev/sdf \
    --region "$TARGET_REGION"

echo "Volume attached to instance $TARGET_INSTANCE_ID at /dev/sdf"

# Update variables file
sed -i "s/COPIED_SNAPSHOT_ID=\"\"/COPIED_SNAPSHOT_ID=\"$COPIED_SNAPSHOT_ID\"/" variables.sh
sed -i "s/NEW_VOLUME_ID=\"\"/NEW_VOLUME_ID=\"$NEW_VOLUME_ID\"/" variables.sh

echo "Snapshot operations completed successfully!"
echo "Volume $NEW_VOLUME_ID is attached to instance $TARGET_INSTANCE_ID"