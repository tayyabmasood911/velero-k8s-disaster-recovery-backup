#!/usr/bin/env bash
# Verify a Velero restore drill in a target namespace.
# Requires a live Kubernetes cluster with kubectl configured and a completed Velero restore.
#
# Usage:
#   bash scripts/verify-restore.sh [SOURCE_NAMESPACE] [RESTORED_NAMESPACE] [DEPLOYMENT_NAME]
set -euo pipefail

RESTORED_NS="${1:-disaster-recovery-drill}"
DEPLOYMENT_NAME="${2:-stateful-demo}"
MARKER_PATH="${3:-/data/backup-marker.txt}"

echo "[1/4] Checking restored namespace exists: ${RESTORED_NS}"
kubectl get namespace "${RESTORED_NS}"

echo "[2/4] Checking PersistentVolumeClaims are Bound in ${RESTORED_NS}"
UNBOUND="$(kubectl get pvc -n "${RESTORED_NS}" --no-headers | awk '$2 != "Bound" {print $1}')"
if [ -n "${UNBOUND}" ]; then
  echo "[FAIL] Unbound PVCs detected: ${UNBOUND}" >&2
  exit 1
fi

echo "[3/4] Waiting for deployment/${DEPLOYMENT_NAME} rollout in ${RESTORED_NS}"
kubectl rollout status "deployment/${DEPLOYMENT_NAME}" -n "${RESTORED_NS}" --timeout=120s

echo "[4/4] Checking persisted marker file ${MARKER_PATH}"
kubectl exec -n "${RESTORED_NS}" "deployment/${DEPLOYMENT_NAME}" -- test -s "${MARKER_PATH}"
kubectl exec -n "${RESTORED_NS}" "deployment/${DEPLOYMENT_NAME}" -- cat "${MARKER_PATH}"

echo "[PASS] Restore verification succeeded for namespace '${RESTORED_NS}'."
