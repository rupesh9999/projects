#!/bin/bash

# Script to launch EC2 instance, install software, apply security hardening, and create AMI

set -e

# Parse arguments for refresh mode
REFRESH_MODE=false
while [[ $# -gt 0 ]]; do
  case $1 in
    --refresh)
      REFRESH_MODE=true
      shift
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done



# Source configuration
source ./variables.sh

echo "=== Launching EC2 instance in $SOURCE_REGION ==="

# Create security group (idempotent: reuse existing if already present)
if SG_ID=$(aws ec2 create-security-group \
        --group-name "$SECURITY_GROUP_NAME" \
        --description "Security group for AMI Challenge" \
        --region "$SOURCE_REGION" \
        --query 'GroupId' \
        --output text 2>/dev/null); then
    echo "Created security group: $SG_ID"
else
    echo "Security group '$SECURITY_GROUP_NAME' already exists, retrieving GroupId..."
    SG_ID=$(aws ec2 describe-security-groups \
        --filters "Name=group-name,Values=$SECURITY_GROUP_NAME" \
        --region "$SOURCE_REGION" \
        --query 'SecurityGroups[0].GroupId' \
        --output text)
    echo "Using existing security group: $SG_ID"
fi

# Add rules to security group (allow SSH and HTTP)
aws ec2 authorize-security-group-ingress \
    --group-id "$SG_ID" \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0 \
    --region "$SOURCE_REGION" || echo "SSH ingress rule may already exist for $SG_ID"

aws ec2 authorize-security-group-ingress \
    --group-id "$SG_ID" \
    --protocol tcp \
    --port 80 \
    --cidr 0.0.0.0/0 \
    --region "$SOURCE_REGION" || echo "HTTP ingress rule may already exist for $SG_ID"

# Launch EC2 instance
INSTANCE_ID=$(aws ec2 run-instances \
    --image-id "$BASE_AMI_ID" \
    --count 1 \
    --instance-type "$INSTANCE_TYPE" \
    --key-name "$KEY_NAME" \
    --security-group-ids "$SG_ID" \
    --region "$SOURCE_REGION" \
    --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=AMI-Challenge-Source},{Key=Project,Value=AMI-Challenge}]" \
    --query 'Instances[0].InstanceId' \
    --output text)

echo "Launched instance: $INSTANCE_ID"

# Wait for instance to be running
echo "Waiting for instance to be in running state..."
aws ec2 wait instance-running --instance-ids "$INSTANCE_ID" --region "$SOURCE_REGION"

# Get instance public IP
PUBLIC_IP=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --region "$SOURCE_REGION" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

echo "Instance public IP: $PUBLIC_IP"

# Wait a bit more for SSH to be available
sleep 30

echo "=== Installing software and applying security hardening ==="

# Create user data script for software installation and hardening
USER_DATA=$(cat << 'EOF'
#!/bin/bash
set -e

# Update system
apt-get update -y
apt-get upgrade -y

# Install Apache web server
apt-get install -y apache2

# Install monitoring tools
apt-get install -y htop iotop sysstat

# Enable and start services
systemctl enable apache2
systemctl start apache2

# Create a simple web page
echo "<html><body><h1>Custom AMI Web Server</h1><p>Created for AMI Challenge</p></body></html>" > /var/www/html/index.html

# Security Hardening following CIS Benchmarks

# 1. Disable root login via SSH
sed -i 's/#PermitRootLogin yes/PermitRootLogin no/' /etc/ssh/sshd_config

# 2. Use only protocol 2 for SSH
echo "Protocol 2" >> /etc/ssh/sshd_config

# 3. Set SSH MaxAuthTries to 3
echo "MaxAuthTries 3" >> /etc/ssh/sshd_config

# 4. Disable empty passwords
sed -i 's/#PermitEmptyPasswords no/PermitEmptyPasswords no/' /etc/ssh/sshd_config

# 5. Install and configure fail2ban for SSH protection
apt-get install -y fail2ban
systemctl enable fail2ban
systemctl start fail2ban

# 6. Disable unnecessary services
systemctl disable bluetooth.service || true
systemctl disable cups.service || true

# 7. Configure firewall (UFW)
apt-get install -y ufw
ufw --force enable
ufw allow ssh
ufw allow 'Apache Full'

# 8. Set up automatic security updates
apt-get install -y unattended-upgrades
dpkg-reconfigure -f noninteractive unattended-upgrades

# 9. Remove unnecessary packages
apt-get autoremove -y
apt-get autoclean -y

# 10. Set proper permissions
chmod 644 /etc/passwd
chmod 644 /etc/group
chmod 600 /etc/shadow
chmod 600 /etc/gshadow

# Restart SSH service (Ubuntu uses 'ssh', but try both for portability)
systemctl restart ssh || systemctl restart sshd || true

echo "Software installation and security hardening completed!"
EOF
)

# Run the user data script via SSH (since we can't modify user data after launch)
# First, copy the script to the instance
echo "$USER_DATA" | ssh -o StrictHostKeyChecking=no -i ~/.ssh/"$KEY_NAME".pem ubuntu@"$PUBLIC_IP" 'cat > /tmp/setup.sh'

# Execute the script
ssh -o StrictHostKeyChecking=no -i ~/.ssh/"$KEY_NAME".pem ubuntu@"$PUBLIC_IP" 'chmod +x /tmp/setup.sh && sudo /tmp/setup.sh'

echo "=== Creating AMI from configured instance ==="

# Create AMI
AMI_ID=$(aws ec2 create-image \
    --instance-id "$INSTANCE_ID" \
    --name "$AMI_NAME" \
    --description "Custom AMI with web server and security hardening" \
    --region "$SOURCE_REGION" \
    --query 'ImageId' \
    --output text)

echo "Created AMI: $AMI_ID"

# Wait for AMI to be available
echo "Waiting for AMI to be available..."
aws ec2 wait image-available --image-ids "$AMI_ID" --region "$SOURCE_REGION"

echo "AMI creation completed!"

# Update variables file with AMI ID
sed -i "s/SOURCE_AMI_ID=\"\"/SOURCE_AMI_ID=\"$AMI_ID\"/" variables.sh
sed -i "s/SOURCE_INSTANCE_ID=\"\"/SOURCE_INSTANCE_ID=\"$INSTANCE_ID\"/" variables.sh

echo "=== Cleanup: Terminating source instance ==="
aws ec2 terminate-instances --instance-ids "$INSTANCE_ID" --region "$SOURCE_REGION"

echo "Source instance terminated. AMI ID: $AMI_ID"