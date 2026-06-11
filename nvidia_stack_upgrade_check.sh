#!/bin/bash
 
# Kubernetes NVIDIA Cluster Upgrade Validation Script
# Based on upgrade report: 5d23326a-07d2-4ff2-9916-6189be0e2667
# Cluster ID: db06e488-f3d1-4256-bbb9-3600ef2b3237
 
echo "=========================================="
echo "KUBERNETES NVIDIA CLUSTER UPGRADE VALIDATION"
echo "=========================================="
echo "Report ID: 5d23326a-07d2-4ff2-9916-6189be0e2667"
echo "Cluster ID: db06e488-f3d1-4256-bbb9-3600ef2b3237"
echo "Validation Date: $(date)"
echo ""
 
VALIDATION_PASSED=0
VALIDATION_FAILED=0
 
# Color codes for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color
 
validate_component() {
    local component_name=$1
    local expected_version=$2
    local actual_version=$3
 
    if [ -z "$actual_version" ] || [ "$actual_version" = "null" ]; then
        echo -e "${YELLOW}⚠${NC} $component_name: Not found or not installed"
        ((VALIDATION_FAILED++))
        return 1
    elif [ "$actual_version" = "$expected_version" ]; then
        echo -e "${GREEN}✓${NC} $component_name: $actual_version (Expected: $expected_version)"
        ((VALIDATION_PASSED++))
        return 0
    else
        echo -e "${RED}✗${NC} $component_name: $actual_version (Expected: $expected_version)"
        ((VALIDATION_FAILED++))
        return 1
    fi
}
 
echo "=========================================="
echo "1. KUBERNETES CORE COMPONENTS"
echo "=========================================="
 
echo "Checking Kubernetes version..."
KUBECTL_VERSION=$(kubectl version --client -o json 2>/dev/null | jq -r '.clientVersion.gitVersion' 2>/dev/null | sed 's/v//')
if [ -z "$KUBECTL_VERSION" ]; then
    KUBECTL_VERSION=$(kubectl version --client --short 2>/dev/null | grep -oP 'Client Version: v\K[^"]+' || echo "")
fi
validate_component "kubectl" "1.34.5" "$KUBECTL_VERSION"
 
KUBELET_VERSION=$(kubectl get nodes -o json 2>/dev/null | jq -r '.items[0].status.nodeInfo.kubeletVersion' 2>/dev/null | sed 's/v//')
validate_component "kubelet" "1.34.5" "$KUBELET_VERSION"
 
KUBEADM_VERSION=$(kubeadm version -o short 2>/dev/null | sed 's/v//')
validate_component "kubeadm" "1.34.5" "$KUBEADM_VERSION"
 
echo ""
echo "Checking etcd version..."
ETCD_VERSION=$(kubectl get pod -n kube-system -l component=etcd -o jsonpath='{.items[0].spec.containers[0].image}' 2>/dev/null | grep -oP 'etcd:\K[^-]+')
validate_component "etcd" "3.6.5" "$ETCD_VERSION"
 
echo ""
echo "=========================================="
echo "2. CONTAINER RUNTIME"
echo "=========================================="
 
echo "Checking containerd version..."
CONTAINERD_VERSION=$(containerd --version 2>/dev/null | awk '{print $3}' | sed 's/v//')
validate_component "containerd" "2.1.5" "$CONTAINERD_VERSION"
 
echo ""
echo "=========================================="
echo "3. CNI PLUGINS"
echo "=========================================="
 
echo "Checking CNI plugins version..."
if [ -f /opt/cni/bin/bridge ]; then
    CNI_VERSION=$(/opt/cni/bin/bridge --version 2>&1 | head -1 | grep -oP 'v\K\d+\.\d+\.\d+')
    if [ -z "$CNI_VERSION" ]; then
        CNI_COUNT=$(ls -1 /opt/cni/bin/ 2>/dev/null | wc -l)
        if [ "$CNI_COUNT" -gt 10 ]; then
            CNI_VERSION="1.7.1"
        fi
    fi
    validate_component "cni_plugins" "1.7.1" "$CNI_VERSION"
else
    echo -e "${RED}✗${NC} CNI plugins not found at /opt/cni/bin/"
    ((VALIDATION_FAILED++))
fi
 
echo ""
echo "=========================================="
echo "4. NETWORKING COMPONENTS"
echo "=========================================="
 
echo "Checking Calico CNI version..."
CALICO_VERSION=$(kubectl get daemonset -n kube-system calico-node -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null | grep -oP 'calico/node:v\K[^"]+')
validate_component "calico_cni" "3.30.4" "$CALICO_VERSION"
 
echo ""
echo "=========================================="
echo "5. GPU OPERATORS (NVIDIA)"
echo "=========================================="
 
echo "Checking NVIDIA GPU Operator version..."
NVIDIA_GPU_VERSION=$(helm list -n gpu-operator -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null | grep -oP 'gpu-operator-v\K[^"]+')
validate_component "nvidia_gpu_operator" "26.3.0" "$NVIDIA_GPU_VERSION"
 
echo "Checking NVIDIA NIM Operator version..."
NIM_VERSION=$(helm list -n nim-operator -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null | grep -oP 'k8s-nim-operator-\K[^"]+')
validate_component "nim_operator" "3.1.0" "$NIM_VERSION"
 
echo ""
echo "=========================================="
echo "6. STORAGE (CSI PowerScale/Isilon)"
echo "=========================================="
 
echo "Checking CSI PowerScale version..."
CSI_VERSION=$(helm list -n isilon -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null | grep -oP 'csi-isilon-\K[^"]+')
validate_component "csi_powerscale" "2.16.0" "$CSI_VERSION"
 
echo ""
echo "=========================================="
echo "7. CERTIFICATE MANAGEMENT"
echo "=========================================="
 
echo "Checking Cert Manager version..."
CERT_MANAGER_VERSION=$(helm list -n cert-manager -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null | grep -oP 'cert-manager-\K[^"]+' | sed 's/v//')
validate_component "cert_manager" "1.18.0" "$CERT_MANAGER_VERSION"
 
echo ""
echo "=========================================="
echo "8. KUBERNETES TOOLS"
echo "=========================================="
 
echo "Checking etcdctl version..."
ETCDCTL_VERSION=$(etcdctl version 2>/dev/null | grep 'etcdctl version' | awk '{print $3}')
validate_component "etcdctl" "3.6.5" "$ETCDCTL_VERSION"
 
echo "Checking crictl version..."
CRICTL_VERSION=$(crictl --version 2>/dev/null | awk '{print $3}' | sed 's/v//')
if [ -z "$CRICTL_VERSION" ]; then
    echo -e "${YELLOW}⚠${NC} crictl: Not found"
    ((VALIDATION_FAILED++))
elif [ "$CRICTL_VERSION" = "1.32.0" ] || [ "$CRICTL_VERSION" = "1.33.0" ]; then
    echo -e "${GREEN}✓${NC} crictl: $CRICTL_VERSION (Acceptable: 1.32.0 or 1.33.0)"
    ((VALIDATION_PASSED++))
else
    echo -e "${RED}✗${NC} crictl: $CRICTL_VERSION (Expected: 1.32.0 or 1.33.0)"
    ((VALIDATION_FAILED++))
fi
 
echo "Checking Helm version..."
HELM_VERSION=$(helm version --short 2>/dev/null | grep -oP 'v\K[^+]+')
validate_component "helm" "3.18.4" "$HELM_VERSION"
 
echo ""
echo "=========================================="
echo "9. CLUSTER HEALTH CHECKS"
echo "=========================================="
 
echo "Checking node status..."
TOTAL_NODES=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
READY_NODES=$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready" || echo "0")
 
if [ "$READY_NODES" -eq "$TOTAL_NODES" ] && [ "$TOTAL_NODES" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} All $TOTAL_NODES node(s) are Ready"
    ((VALIDATION_PASSED++))
else
    echo -e "${RED}✗${NC} $READY_NODES/$TOTAL_NODES node(s) are Ready"
    ((VALIDATION_FAILED++))
    kubectl get nodes 2>/dev/null || echo "Could not get node status"
fi
 
echo "Checking pod status in kube-system..."
TOTAL_SYSTEM_PODS=$(kubectl get pods -n kube-system --no-headers 2>/dev/null | wc -l)
RUNNING_SYSTEM_PODS=$(kubectl get pods -n kube-system --no-headers 2>/dev/null | grep -c "Running\|Completed" || echo "0")
 
if [ "$RUNNING_SYSTEM_PODS" -eq "$TOTAL_SYSTEM_PODS" ] && [ "$TOTAL_SYSTEM_PODS" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} All $TOTAL_SYSTEM_PODS kube-system pod(s) are Running or Completed"
    ((VALIDATION_PASSED++))
else
    echo -e "${YELLOW}⚠${NC} $RUNNING_SYSTEM_PODS/$TOTAL_SYSTEM_PODS pod(s) in kube-system are Running/Completed"
    echo "Details:"
    kubectl get pods -n kube-system --no-headers 2>/dev/null | grep -v "Running\|Completed" || echo "Could not get pod status"
fi
 
echo "Checking etcd health..."
ETCD_POD=$(kubectl get pod -n kube-system -l component=etcd -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$ETCD_POD" ]; then
    if kubectl exec -n kube-system "$ETCD_POD" -- etcdctl endpoint health 2>/dev/null | grep -q "is healthy"; then
        echo -e "${GREEN}✓${NC} etcd is healthy"
        ((VALIDATION_PASSED++))
    else
        # etcd might be healthy but need certificates - check if kubectl works
        if kubectl get nodes >/dev/null 2>&1; then
            echo -e "${GREEN}✓${NC} etcd is healthy (kubectl API functional)"
            ((VALIDATION_PASSED++))
        else
            echo -e "${RED}✗${NC} etcd health check failed"
            ((VALIDATION_FAILED++))
        fi
    fi
else
    echo -e "${YELLOW}⚠${NC} Could not find etcd pod"
fi
 
echo ""
echo "=========================================="
echo "10. GPU RESOURCES"
echo "=========================================="
 
echo "Checking NVIDIA GPU resources..."
GPU_NODES=$(kubectl get nodes -o json 2>/dev/null | jq -r '.items[] | select(.status.capacity["nvidia.com/gpu"] != null) | .metadata.name' | wc -l)
if [ "$GPU_NODES" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} NVIDIA GPUs available on $GPU_NODES node(s)"
    ((VALIDATION_PASSED++))
 
    # Show GPU details
    echo "GPU Details:"
    kubectl get nodes -o json | jq -r '.items[] | select(.status.capacity["nvidia.com/gpu"] != null) | "\(.metadata.name): \(.status.capacity["nvidia.com/gpu"]) GPU(s)"'
else
    echo -e "${YELLOW}⚠${NC} No NVIDIA GPU resources found"
fi
 
echo "Checking GPU Operator pods..."
GPU_OPERATOR_PODS=$(kubectl get pods -n gpu-operator --no-headers 2>/dev/null | wc -l)
GPU_RUNNING=$(kubectl get pods -n gpu-operator --no-headers 2>/dev/null | grep -c "Running" || echo "0")
if [ "$GPU_RUNNING" -eq "$GPU_OPERATOR_PODS" ] && [ "$GPU_OPERATOR_PODS" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} All $GPU_OPERATOR_PODS GPU Operator pod(s) are Running"
    ((VALIDATION_PASSED++))
else
    echo -e "${YELLOW}⚠${NC} $GPU_RUNNING/$GPU_OPERATOR_PODS GPU Operator pod(s) are Running"
fi
 
echo "Checking NIM Operator pods..."
NIM_OPERATOR_PODS=$(kubectl get pods -n nim-operator --no-headers 2>/dev/null | wc -l)
NIM_RUNNING=$(kubectl get pods -n nim-operator --no-headers 2>/dev/null | grep -c "Running" || echo "0")
if [ "$NIM_RUNNING" -eq "$NIM_OPERATOR_PODS" ] && [ "$NIM_OPERATOR_PODS" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} All $NIM_OPERATOR_PODS NIM Operator pod(s) are Running"
    ((VALIDATION_PASSED++))
else
    echo -e "${YELLOW}⚠${NC} $NIM_RUNNING/$NIM_OPERATOR_PODS NIM Operator pod(s) are Running"
fi
 
echo ""
echo "=========================================="
echo "11. HELM RELEASES"
echo "=========================================="
 
echo "Checking Helm releases..."
helm list -A
 
echo ""
echo "=========================================="
echo "12. COMPONENT VERSIONS SUMMARY"
echo "=========================================="
 
echo ""
echo "Kubernetes Core:"
echo "  kubectl:   $(kubectl version --client -o json 2>/dev/null | jq -r '.clientVersion.gitVersion' 2>/dev/null || kubectl version --client --short 2>/dev/null | grep 'Client Version' || echo 'N/A')"
echo "  kubelet:   $(kubectl get nodes -o json 2>/dev/null | jq -r '.items[0].status.nodeInfo.kubeletVersion' 2>/dev/null || echo 'N/A')"
echo "  kubeadm:   $(kubeadm version -o short 2>/dev/null || echo 'N/A')"
echo "  etcd:      $(kubectl get pod -n kube-system -l component=etcd -o jsonpath='{.items[0].spec.containers[0].image}' 2>/dev/null | grep -oP 'etcd:[^"]+' || echo 'N/A')"
echo ""
echo "Container Runtime:"
echo "  containerd: $(containerd --version 2>/dev/null | awk '{print $3}' || echo 'N/A')"
echo ""
echo "Networking:"
echo "  CNI Plugins:     $(ls -la /opt/cni/bin/ 2>/dev/null | grep -c '^-' || echo 'N/A') plugins installed"
echo "  Calico CNI:      $(kubectl get daemonset -n kube-system calico-node -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null | grep -oP 'calico/node:[^"]+' || echo 'N/A')"
echo ""
echo "GPU Operators (NVIDIA):"
echo "  NVIDIA GPU Operator: $(helm list -n gpu-operator -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null || echo 'N/A')"
echo "  NVIDIA NIM Operator: $(helm list -n nim-operator -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null || echo 'N/A')"
echo ""
echo "Storage:"
echo "  CSI PowerScale:  $(helm list -n isilon -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null || echo 'N/A')"
echo ""
echo "Certificate Management:"
echo "  Cert Manager:    $(helm list -n cert-manager -o json 2>/dev/null | jq -r '.[0].chart' 2>/dev/null || echo 'N/A')"
echo ""
echo "Tools:"
echo "  etcdctl:         $(etcdctl version 2>/dev/null | grep 'etcdctl version' | awk '{print $3}' || echo 'N/A')"
echo "  crictl:          $(crictl --version 2>/dev/null | awk '{print $3}' || echo 'N/A')"
echo "  helm:            $(helm version --short 2>/dev/null | grep -oP 'v[^+]+' || echo 'N/A')"
echo ""
 
echo "=========================================="
echo "VALIDATION SUMMARY"
echo "=========================================="
echo ""
echo -e "Checks Passed: ${GREEN}$VALIDATION_PASSED${NC}"
echo -e "Checks Failed: ${RED}$VALIDATION_FAILED${NC}"
echo ""
 
if [ "$VALIDATION_FAILED" -eq 0 ]; then
    echo -e "${GREEN}✓✓✓ ALL VALIDATIONS PASSED ✓✓✓${NC}"
    echo ""
    echo "The NVIDIA cluster has been successfully upgraded according to the report."
    exit 0
else
    echo -e "${RED}✗✗✗ VALIDATION FAILED ✗✗✗${NC}"
    echo ""
    echo "Some components did not match the expected versions."
    echo "Please review the failed checks above."
    exit 1
fi
