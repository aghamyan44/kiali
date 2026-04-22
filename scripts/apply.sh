#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
MANIFEST_DIR="${ROOT_DIR}/manifests"
NAMESPACE="poc-mesh"

echo "Applying namespace manifest"
kubectl apply -f "${MANIFEST_DIR}/00-namespace.yaml"

echo "Applying demo workloads and services"
kubectl apply -f "${MANIFEST_DIR}/10-apps.yaml"

echo "Waiting for deployments to become available"
kubectl -n "${NAMESPACE}" rollout status deployment/frontend --timeout=180s
kubectl -n "${NAMESPACE}" rollout status deployment/backend --timeout=180s
kubectl -n "${NAMESPACE}" rollout status deployment/payments --timeout=180s

echo "Applying mesh security policies"
kubectl apply -f "${MANIFEST_DIR}/20-mtls.yaml"
kubectl apply -f "${MANIFEST_DIR}/30-authz.yaml"

echo "POC resources applied successfully"
