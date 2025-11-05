# Day 6: AMI Deployments Challenge

This project demonstrates creating a custom AMI with security hardening and deploying it across AWS regions, along with snapshot and volume management for efficient resource migration.

## Prerequisites

- AWS CLI configured with appropriate permissions
- jq installed for JSON parsing
- Basic knowledge of AWS services (EC2, AMIs, Snapshots, Volumes)

### Required IAM Permissions

Your AWS user/role needs the following permissions:

```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Action": [
                "ec2:RunInstances",
                "ec2:TerminateInstances",
                "ec2:DescribeInstances",
                "ec2:CreateImage",
                "ec2:DescribeImages",
                "ec2:DeregisterImage",
                "ec2:CopyImage",
                "ec2:CreateSecurityGroup",
                "ec2:DeleteSecurityGroup",
                "ec2:AuthorizeSecurityGroupIngress",
                "ec2:DescribeSecurityGroups",
                "ec2:CreateSnapshot",
                "ec2:DescribeSnapshots",
                "ec2:DeleteSnapshot",
                "ec2:CopySnapshot",
                "ec2:CreateVolume",
                "ec2:DeleteVolume",
                "ec2:DescribeVolumes",
                "ec2:AttachVolume",
                "ec2:DetachVolume"
            ],
            "Resource": "*"
        }
    ]
}
```

## Tasks Overview

### 1. Create a Custom AMI
- Launch an EC2 instance in the source region
- Install software packages (Apache web server, monitoring tools)
- Apply security hardening following CIS Benchmarks
- Create a custom AMI from the configured instance

### 2. Copy the Custom AMI to Another Region
- Use AWS CLI to copy the AMI to a target region

### 3. Launch a New Instance from the Custom AMI
- Launch an EC2 instance using the copied AMI in the target region

### 4. Prepare a Volume Snapshot
- Create a snapshot of an existing volume in the source region
- Copy the snapshot to the target region

### 5. Create and Attach a Volume from the Copied Snapshot
- Create a volume using the copied snapshot in the target region
- Attach this volume to the newly launched instance

## Files

- `variables.sh`: Configuration variables (regions, instance types, etc.)
- `launch_and_prepare_instance.sh`: Script to launch instance, install software, harden security, and create AMI
- `copy_ami.sh`: Script to copy AMI to target region
- `launch_from_ami.sh`: Script to launch instance from copied AMI
- `snapshot_operations.sh`: Script to handle snapshot creation, copying, volume creation, and attachment
- `cleanup.sh`: Script to clean up all created resources

## Usage

1. **Configure variables**: Edit `variables.sh` to set your desired regions, instance types, key pair name, and other parameters
2. **Create custom AMI**: Run `./launch_and_prepare_instance.sh` to create the custom AMI with software and security hardening
3. **Copy AMI**: Run `./copy_ami.sh` to copy the AMI to the target region
4. **Launch from AMI**: Run `./launch_from_ami.sh` to launch an instance from the copied AMI
5. **Handle snapshots**: Run `./snapshot_operations.sh` to create volume snapshots, copy them, and attach volumes
6. **Cleanup**: Run `./cleanup.sh` to remove all created resources when done

## Prerequisites Checklist

- [ ] AWS CLI installed and configured with appropriate IAM permissions
- [ ] SSH key pair created and available (update `KEY_NAME` in `variables.sh`)
- [ ] jq installed (`sudo apt-get install jq` on Ubuntu/Debian)
- [ ] Sufficient AWS limits for EC2 instances, AMIs, snapshots, and volumes

## Security Considerations

This script applies basic security hardening measures. For production use, consider:
- Using AWS Config and AWS Inspector for continuous compliance
- Implementing proper IAM roles and policies
- Regular security patching and updates
- Network security groups and VPC configurations

## Cost Considerations

- EC2 instances incur charges while running
- AMI storage has associated costs
- Cross-region data transfer fees apply
- EBS snapshots and volumes have storage costs

Remember to clean up resources after testing to avoid unnecessary charges.