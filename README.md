# :rocket: Velero Kubernetes Disaster Recovery Backup

<p align="center">
  <img src="docs/images/architecture-white.jpg" width="100%" />
</p>

<div align="center">

[![Status](https://img.shields.io/badge/status-production--ready-brightgreen?style=for-the-badge&logo=git)]()
[![Domain](https://img.shields.io/badge/domain-Kubernetes--Disaster--Recovery-blueviolet?style=for-the-badge)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=for-the-badge&logo=github)](https://github.com/tayyabmasood911/velero-k8s-disaster-recovery-backup/pulls)
[![Security Hardened](https://img.shields.io/badge/security-hardened-red?style=for-the-badge&logo=shield)]()

</div>

---

## :memo: Executive Summary

**Velero Kubernetes Disaster Recovery Backup** provides declarative Velero manifests, Helm values, a least-privilege AWS IAM policy template, a sample stateful workload, and a restore verification script for backing up and restoring Kubernetes workloads on AWS S3 / EBS. Actual RPO and RTO depend on your cluster size, schedule frequency, and storage throughput.

Key operational outcomes:
- **Application-Consistent Backups:** Leverages pre/post exec quiesce hooks (`SELECT pg_backup_start()`) to ensure database transactions are cleanly flushed prior to snapshotting.
- **Ransomware & Disaster Resilience:** All backup objects are encrypted using AWS KMS envelope encryption and stored in S3 buckets configured with Object Lock.
- **Automated Retention Lifecycle:** Backups execute automatically on a daily schedule with a 30-day (`ttl: 720h`) retention lifecycle, eliminating storage drift.
- **Granular DR Drills & Migration:** Enables non-destructive recovery testing via dynamic namespace remapping (`production -> disaster-recovery-drill`).

---

## :building_construction: System Architecture

The following diagram illustrates the scheduled backup lifecycle and cross-namespace disaster recovery restoration:

```text
+---------------------------------------------------------------------------------------------------+
|               Velero Kubernetes Disaster Recovery & Backup Architecture Blueprint                 |
|                                                                                                   |
|   [Automated Daily Schedule (0 1 * * *)]                                                          |
|               |                                                                                   |
|               v                                                                                   |
|   [Velero Backup Controller]                                                                      |
|               |                                                                                   |
|               +-----------------------+-----------------------+                                   |
|               | Step 1: Quiesce Hook  | Step 2: Meta Tarball  | Step 3: PV Volume Snapshot        |
|               v                       v                       v                                   |
|   [PostgreSQL Database Pod]   [Kubernetes Resources]  [Cloud EBS / CSI Driver]                    |
|   (pg_backup_start)           (Deployments, Configs)  (VolumeSnapshotLocation)                    |
|               |                       |                       |                                   |
|               +-----------------------+-----------------------+                                   |
|                                       | (Stream Encrypted Artifacts)                              |
|                                       v                                                           |
|                       [AWS S3 BackupStorageLocation]                                              |
|                       (SSE-KMS Encryption • Prefix: cluster-backups • WORM Object Lock)           |
|                                       |                                                           |
|                                       | Disaster Recovery Event / Migration Drill                 |
|                                       v                                                           |
|                       [Velero Restore Engine]                                                     |
|                       (Namespace Mapping: production -> disaster-recovery-drill)                  |
|                                       |                                                           |
|                                       v                                                           |
|                       [Target Restored Cluster / Namespace]                                       |
|                       (RPO &lt; 1h • RTO &lt; 30m • Verified Cluster State)                       |
+---------------------------------------------------------------------------------------------------+
```

> High-resolution architectural vector diagram is available at [`docs/images/architecture.svg`](docs/images/architecture.svg).

---

## :sparkles: Key Enterprise Capabilities

- :calendar: **Declarative Cron Schedules:** Daily automated backups (`0 1 * * *`) with strict namespace inclusion and system namespace exclusions (`kube-system`).
- :anchor: **Application Quiesce Hooks:** Pre/post execution commands guarantee database consistency across PostgreSQL, MySQL, and stateful workloads.
- :floppy_disk: **Hybrid Volume Protection:** Seamlessly integrates CSI block volume snapshots and Kopia/Restic file-level deduplication for ephemeral storage.
- :shield: **KMS Envelope Encryption:** Backup storage manifests enforce server-side encryption via AWS Key Management Service (SSE-KMS).
- :arrows_counterclockwise: **Namespace Remapping:** Restore specific production namespaces into isolated staging namespaces for non-disruptive DR audits.
- :camera_flash: **Ad-Hoc Snapshots:** Ready-to-apply `backup-on-demand.yaml` manifest for instant pre-upgrade rollback checkpoints.

---

## :file_folder: Repository Directory Structure

```text
.
|-- .github/
|   `-- workflows/
|       `-- ci.yml                   # Automated validation CI pipeline
|-- config/
|   `-- production.env.example       # Baseline production environment variables
|-- docs/
|   `-- images/
|       |-- architecture-white.jpg   # High-resolution architectural overview
|       `-- architecture.svg         # Detailed vector topology blueprint
|-- examples/
|   `-- test-app.yaml                # Sample stateful app with PVC for backup/restore drills
|-- scripts/
|   `-- verify-restore.sh            # Live-cluster restore verification script
|-- tests/
|   `-- test_validation.py           # YAML, JSON, and cross-reference validation suite
|-- backup-on-demand.yaml            # Ad-hoc pre-upgrade snapshot manifest
|-- backup-storage-location.yaml     # S3 bucket configuration with AWS KMS encryption
|-- iam-policy.json                  # Least-privilege AWS IAM policy template for Velero
|-- restore-sample.yaml              # Granular DR restore with namespace remapping
|-- schedule.yaml                    # Automated daily schedule with database quiesce hooks
|-- velero-helm-values.yaml          # Helm values for vmware-tanzu/velero (AWS plugin + IRSA)
|-- volume-snapshot-location.yaml    # Cloud provider CSI volume snapshot location
|-- .gitattributes                   # GitHub Linguist language overrides
|-- LICENSE                          # MIT License
|-- Makefile                         # Automation lifecycle targets
|-- README.md                        # Enterprise architectural documentation
`-- SECURITY.md                      # Vulnerability reporting policy
```

---

## :clipboard: Prerequisites

Ensure your operational environment satisfies the following baseline requirements:

| Component | Minimum Version | Description |
| :--- | :--- | :--- |
| **Kubernetes** | `>= 1.28.0` | EKS, GKE, AKS, or on-premise cluster with CSI snapshotter enabled |
| **Velero CLI** | `>= 1.13.0` | Command-line client for managing backup and restore operations |
| **Velero Server** | `>= 1.13.0` | Installed in `velero` namespace with provider plugins (AWS / GCP / Azure) |
| **Object Storage**| N/A | S3 bucket configured with SSE-KMS and optional Object Lock |
| **kubectl** | `>= 1.28.0` | Standard Kubernetes command-line interface |

---

## :zap: Quick Start & Deployment Guide

### 1. Install Velero Server with AWS Plugin
If Velero is not yet initialized in your target cluster:

```bash
velero install \
    --provider aws \
    --plugins velero/velero-plugin-for-aws:v1.9.0 \
    --bucket company-velero-backups-production \
    --backup-location-config region=us-east-1,serverSideEncryption="aws:kms",kmsKeyId="arn:aws:kms:us-east-1:123456789012:key/your-kms-key-id" \
    --snapshot-location-config region=us-east-1 \
    --use-volume-snapshots=true \
    --use-node-agent \
    --no-secret
```

### 2. Configure Backup and Snapshot Storage Locations
Apply the declarative storage locations with KMS encryption:

```bash
kubectl apply -f backup-storage-location.yaml
kubectl apply -f volume-snapshot-location.yaml
```

### 3. Deploy Daily Automated Backup Schedule
Deploy the automated backup schedule with pre/post application quiesce hooks:

```bash
kubectl apply -f schedule.yaml
```

### 4. Create an On-Demand Backup (e.g., Pre-Upgrade)
Take an immediate point-in-time snapshot of production workloads:

```bash
kubectl apply -f backup-on-demand.yaml
```

### 5. Execute Disaster Recovery Drill
You can test backup and restore end-to-end with the included stateful sample app (`examples/test-app.yaml`):

```bash
# Deploy the sample stateful app (writes /data/backup-marker.txt to a PVC)
kubectl apply -f examples/test-app.yaml

# Take a backup of the test namespace
velero backup create test-app-backup --include-namespaces velero-test --wait

# Restore into a separate namespace and verify data survived
velero restore create test-app-restore \
    --from-backup test-app-backup \
    --namespace-mappings velero-test:disaster-recovery-drill \
    --wait
bash scripts/verify-restore.sh disaster-recovery-drill stateful-demo /data/backup-marker.txt
```

---

## :gear: Configuration Reference

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `schedule` | cron | `0 1 * * *` | Daily backup execution trigger (01:00 UTC) |
| `ttl` (Schedule) | duration | `720h0m0s` | Retention lifespan for scheduled backups (30 days) |
| `ttl` (On-Demand) | duration | `168h0m0s` | Retention lifespan for ad-hoc snapshots (7 days) |
| `serverSideEncryption` | string | `aws:kms` | S3 server-side encryption algorithm |
| `defaultVolumesToFsBackup` | boolean | `true` | Enables file-level fallback backup via Kopia/Restic |
| `existingResourcePolicy` | string | `Update` | Overwrites drifted configurations on restore |

---

## :lock: Security, Compliance & Governance

1. **End-to-End Encryption:** All metadata tarballs and disk snapshots are encrypted in transit and at rest via AWS KMS.
2. **Immutability & Ransomware Defense:** S3 Object Lock prevents premature deletion or overwriting of backup archives.
3. **Audited Disaster Drills:** Automated remapping facilitates monthly disaster recovery exercises satisfying ISO 27001 & SOC 2 controls.
4. **Least-Privilege AWS IAM:** Velero server pods assume narrow IAM roles restricted strictly to designated S3 prefixes and EBS snapshot APIs.

---

## :bust_in_silhouette: Author & Maintainer

**Tayyab Masood**  
Cloud Solutions Architect & Senior DevOps Engineer  
- :globe_with_meridians: **GitHub:** [@tayyabmasood911](https://github.com/tayyabmasood911)  
- :email: **Email:** tayyabmasood911@gmail.com  
- :scroll: **Certification:** AWS Certified Solutions Architect - Associate  

---

## :page_facing_up: License

This project is licensed under the **MIT License** - see the [LICENSE](LICENSE) file for details.
