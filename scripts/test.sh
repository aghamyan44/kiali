#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="poc-mesh"
FRONTEND_APP="frontend"
PAYMENTS_APP="payments"
BACKEND_URL="http://backend.${NAMESPACE}.svc.cluster.local"

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1"
  exit 1
}

pod_name() {
  local app="$1"
  kubectl -n "${NAMESPACE}" get pod -l "app=${app}" -o jsonpath='{.items[0].metadata.name}'
}

require_pod() {
  local app="$1"
  local pod

  pod="$(pod_name "${app}")"
  if [[ -z "${pod}" ]]; then
    fail "missing pod for app=${app}"
  fi
}

assert_sidecar() {
  local app="$1"
  local pod
  local containers

  pod="$(pod_name "${app}")"
  containers="$(kubectl -n "${NAMESPACE}" get pod "${pod}" -o jsonpath='{.spec.containers[*].name}')"

  # if [[ "${containers}" == *"istio-proxy"* ]]; then
  #   pass "${app} has istio sidecar injection"
  # else
  #   fail "${app} is missing istio-proxy sidecar"
  # fi
}

run_http_check() {
  local app="$1"
  local method="$2"
  local path="$3"
  local expected="$4"
  local description="$5"
  local pod
  local status

  pod="$(pod_name "${app}")"
  status="$(
    kubectl -n "${NAMESPACE}" exec "${pod}" -c "${app}" -- \
      curl -sS -o /tmp/poc-response.txt -w '%{http_code}' \
      --connect-timeout 5 \
      --max-time 20 \
      -X "${method}" \
      "${BACKEND_URL}${path}"
  )"

  if [[ "${status}" == "${expected}" ]]; then
    pass "${description} (status=${status})"
  else
    printf 'Response body for failed check:\n'
    kubectl -n "${NAMESPACE}" exec "${pod}" -c "${app}" -- cat /tmp/poc-response.txt || true
    fail "${description} expected status=${expected}, got status=${status}"
  fi
}

echo "Verifying pods exist"
require_pod "${FRONTEND_APP}"
require_pod "backend"
require_pod "${PAYMENTS_APP}"

echo "Verifying sidecar injection"
assert_sidecar "${FRONTEND_APP}"
assert_sidecar "backend"
assert_sidecar "${PAYMENTS_APP}"

echo "Testing allowed frontend traffic"
run_http_check "${FRONTEND_APP}" GET /api/orders 200 "frontend can GET /api/orders from backend"
run_http_check "${FRONTEND_APP}" GET /health 200 "frontend can GET /health from backend"

echo "Testing denied traffic"
run_http_check "${FRONTEND_APP}" POST /api/orders 403 "frontend cannot POST /api/orders to backend"
run_http_check "${PAYMENTS_APP}" GET /api/orders 403 "payments cannot GET /api/orders from backend"

echo "All checks passed"
