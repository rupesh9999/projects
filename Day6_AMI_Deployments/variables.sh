#!/bin/bash

# Configuration variables for AMI Deployment Challenge

# AWS Regions
SOURCE_REGION="us-east-2"
TARGET_REGION="us-west-2"

# Instance Configuration
INSTANCE_TYPE="t3.micro"
KEY_NAME="my-keypair"  # Replace with your actual key pair name
SECURITY_GROUP_NAME="ami-challenge-sg"
AMI_NAME="Custom-WebServer-AMI-$(date +%Y%m%d-%H%M%S)"
COPIED_AMI_NAME="Custom-WebServer-AMI-Copied-$(date +%Y%m%d-%H%M%S)"

# AMI IDs (will be set by scripts)
SOURCE_AMI_ID="ami-05c04457bf7f9aab6"
COPIED_AMI_ID="ami-0f60b76ff2a9b9457"

# Instance IDs (will be set by scripts)
SOURCE_INSTANCE_ID="i-0062e0055257ae717"
TARGET_INSTANCE_ID="i-0d1d92179b897b4e1"

# Volume and Snapshot Configuration
VOLUME_SIZE="10"  # GB
SNAPSHOT_DESCRIPTION="AMI Challenge Volume Snapshot"
COPIED_SNAPSHOT_ID=""
NEW_VOLUME_ID=""

# Ubuntu 24.04 LTS AMI ID (update if needed)
BASE_AMI_ID="ami-0f5fcdfbd140e4ab7"  # Ubuntu 24.04 in us-east-2

# Tags
TAGS="Key=Project,Value=AMI-Challenge Key=Environment,Value=Test"