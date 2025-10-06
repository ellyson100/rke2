#!/bin/bash

# ==============================================================================
# Script de Instalação RKE2 e Rancher para Cluster RHEL 9 de N Nós
# ==============================================================================
#
# DESCRIÇÃO:
# Este script automatiza a configuração de um cluster Kubernetes RKE2 e instala
# o Rancher Management Server sobre ele. É adaptado para RHEL 9 e
# distribuições similares (ex: Rocky Linux, CentOS).
#
# LAYOUT DO CLUSTER DE EXEMPLO:
# - 2 Nós Server (Control Plane): rhel9-rancher1, rhel9-rancher2
# - 1 Nó Agent (Worker): rhel9-rancher3
#
# PRÉ-REQUISITOS:
# 1. Uma máquina admin/bastion para executar este script.
# 2. 3 nós de servidor recém-provisionados com SO suportado (ex: RHEL 9).
# 3. Acesso SSH sem senha (usando pares de chaves) da máquina admin para todos
#    os nós do cluster para o SSH_USER especificado.
# 4. O SSH_USER deve ter privilégios sudo em todos os nós do cluster.
# 5. Todos os nós devem ter hostnames únicos.
# 6. SELinux será desabilitado por este script.
# 7. Firewalld será desabilitado por este script.
#
# COMO USAR:
# 1. Preencha as variáveis de configuração na seção abaixo.
# 2. Torne o script executável: chmod +x install_rancher_cluster.sh
# 3. Execute o script: ./install_rancher_cluster.sh
#
# ==============================================================================
set -e 
set -o pipefail 

# --- CONFIGURAÇÃO - POR FAVOR EDITE ESTES VALORES ---

SSH_USER="rke2"

set -e # Sair imediatamente se um comando sair com status diferente de zero.
set -o pipefail # Retornar o status de saída do último comando no pipe que falhou

# --- CONFIGURAÇÃO - POR FAVOR EDITE ESTES VALORES ---

# Usuário para conexões SSH (deve ter privilégios sudo em todos os nós).
# Comum para imagens cloud RHEL/CentOS é 'ec2-user' ou 'cloud-user'.
SSH_USER="rke2"

# Array de endereços IP para os nós RKE2 Server (Control Plane).
# rhel9-rancher1 (192.168.15.79), rhel9-rancher2 (192.168.15.81)
# O primeiro IP desta lista será o seed inicial do cluster.
SERVER_NODES=("10.98.4.82" "10.98.4.83" "10.98.4.84")

# Array de endereços IP para os nós RKE2 Agent (Worker).
# rhel9-rancher3 (192.168.15.84)
AGENT_NODES=("10.98.4.85" "10.98.4.86" "10.98.4.87" "10.98.4.88" "10.98.4.89")

# Token seguro e aleatório para os nós se juntarem ao cluster.
# O script gera um se deixado vazio.
CLUSTER_TOKEN="siasrancher"

# Nome de Domínio Totalmente Qualificado (FQDN) para sua instância Rancher.
# Este registro DNS deve apontar para um load balancer ou ambos os nós server.
# Usando o hostname do primeiro servidor como placeholder.
RANCHER_HOSTNAME="rancherhom.caixavidaeprevidencia.intranet"
#rancherhom.caixavidaeprevidencia.intranet

# Especificar versão RKE2 para garantir que todos os nós sejam consistentes.
# Encontre versões aqui: https://github.com/rancher/rke2/releases
RKE2_VERSION="v1.33.4+rke2r1"

CERT_MANAGER_VERSION="v1.18.2" # Versão do Cert-Manager (compatível com Rancher 2.7.x+)

RKE2_DATA_DIR="/dados/rke2" # Diretório de dados RKE2 em cada nó (padrão: /var/lib/rancher/rke2)
KUBELET_LOG_DIR="/dados/kubelet" # Diretório raiz do Kubelet em cada nó (padrão: /var/lib/kubelet)

# Limite de loops para as esperas (40 loops * 15s = 10 minutos).
WAIT_LOOPS="40" # Aumente se necessário para clusters maiores ou hardware mais lento.
REPLICAS="2"    # Número de réplicas do Rancher (1-3 recomendado para produção).

# --- FIM DA CONFIGURAÇÃO ---

# --- LÓGICA DO SCRIPT ---

ssh_exec() {
    local node_ip=$1
    shift
    local cmd=$@
    echo "-----> [${node_ip}] Executando: ${cmd}"
    ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@${node_ip}" "sudo bash -c '${cmd}'"
}

# 1. VALIDAÇÃO INICIAL
echo "### Etapa 1: Validação Inicial ###"
FIRST_SERVER=${SERVER_NODES[0]}
ALL_NODES=("${SERVER_NODES[@]}" "${AGENT_NODES[@]}")
echo "Cluster será configurado com ${#SERVER_NODES[@]} servidores e ${#AGENT_NODES[@]} agentes."

# 2. PREPARAR NÓS, DESABILITAR SELINUX E FIREWALL e CRIAR DIRETÓRIOS 
echo -e "\n### Etapa 2: Preparando todos os nós ###"
for node in "${ALL_NODES[@]}"; do
    echo "--- Configurando ${node} ---"
    ssh_exec "${node}" "setenforce 0; sed -i 's/^SELINUX=enforcing$/SELINUX=disabled/' /etc/selinux/config; sed -i 's/^SELINUX=permissive$/SELINUX=disabled/' /etc/selinux/config"
    ssh_exec "${node}" "systemctl stop firewalld; systemctl disable firewalld; systemctl mask firewalld"
    ssh_exec "${node}" "mkdir -p ${RKE2_DATA_DIR}"
    ssh_exec "${node}" "mkdir -p ${KUBELET_LOG_DIR}"
done

# 3. INSTALAR RKE2 NOS NÓS SERVER (CONTROL PLANE)
echo -e "\n### Etapa 3: Instalando RKE2 nos Nós Server (Control Plane) ###"
# Instalar no primeiro nó server
echo "--- Instalando no nó server de seed: ${FIRST_SERVER} ---"
ssh_exec "${FIRST_SERVER}" "mkdir -p /etc/rancher/rke2/"
ssh "${SSH_USER}@${FIRST_SERVER}" "cat <<EOF | sudo tee /etc/rancher/rke2/config.yaml
token: ${CLUSTER_TOKEN}
tls-san:
  - ${RANCHER_HOSTNAME}
data-dir: ${RKE2_DATA_DIR}
kubelet-arg: \"root-dir=${KUBELET_LOG_DIR}\"
EOF"
ssh_exec "${FIRST_SERVER}" "curl -sfL https://get.rke2.io | INSTALL_RKE2_VERSION=${RKE2_VERSION} sh -"
sleep 5
ssh_exec "${FIRST_SERVER}" "systemctl enable rke2-server.service"
sleep 5
echo "Aguardando o serviço em ${FIRST_SERVER} ser habilitado pelo systemd..."
for i in {1..10}; do
    STATUS=$(ssh "${SSH_USER}@${FIRST_SERVER}" "sudo systemctl is-enabled rke2-server.service" 2>/dev/null || echo "failed")
    if [ "$STATUS" == "enabled" ]; then echo "Serviço habilitado com sucesso!"; break; fi
    sleep 1; if [ $i -eq 10 ]; then echo "ERRO: O serviço não foi habilitado a tempo."; exit 1; fi
done
ssh_exec "${FIRST_SERVER}" "systemctl start rke2-server.service"
echo "Comando para iniciar o nó server inicial enviado."

# Instalar nos outros nós server
for i in "${!SERVER_NODES[@]}"; do
    if [ $i -eq 0 ]; then continue; fi
    node=${SERVER_NODES[$i]} 
    echo "--- Instalando no nó server adicional: ${node} ---"
    ssh_exec "${node}" "mkdir -p /etc/rancher/rke2/"
    ssh "${SSH_USER}@${node}" "cat <<EOF | sudo tee /etc/rancher/rke2/config.yaml
server: https://${FIRST_SERVER}:9345
token: ${CLUSTER_TOKEN}
tls-san:
  - ${RANCHER_HOSTNAME}
data-dir: ${RKE2_DATA_DIR}
kubelet-arg: \"root-dir=${KUBELET_LOG_DIR}\"
EOF"
    ssh_exec "${node}" "curl -sfL https://get.rke2.io | INSTALL_RKE2_VERSION=${RKE2_VERSION} sh -"
    sleep 5
    ssh_exec "${node}" "systemctl enable rke2-server.service"
    sleep 5
    echo "Aguardando o serviço em ${node} ser habilitado pelo systemd..."
    for i in {1..10}; do
        STATUS=$(ssh "${SSH_USER}@${node}" "sudo systemctl is-enabled rke2-server.service" 2>/dev/null || echo "failed")
        if [ "$STATUS" == "enabled" ]; then echo "Serviço habilitado com sucesso!"; break; fi
        sleep 1; if [ $i -eq 10 ]; then echo "ERRO: O serviço não foi habilitado a tempo."; exit 1; fi
    done
    ssh_exec "${node}" "systemctl start rke2-server.service"
done

# 4. INSTALAR RKE2 NOS NÓS AGENT
echo -e "\n### Etapa 4: Instalando RKE2 nos Nós Agent ###"
for node in "${AGENT_NODES[@]}"; do
    echo "--- Instalando no nó agent: ${node} ---"
    ssh_exec "${node}" "mkdir -p /etc/rancher/rke2/"
    ssh "${SSH_USER}@${node}" "cat <<EOF | sudo tee /etc/rancher/rke2/config.yaml
server: https://${FIRST_SERVER}:9345
token: ${CLUSTER_TOKEN}
data-dir: ${RKE2_DATA_DIR}
kubelet-arg: \"root-dir=${KUBELET_LOG_DIR}\"
EOF"
    ssh_exec "${node}" "curl -sfL https://get.rke2.io | INSTALL_RKE2_TYPE=\"agent\" INSTALL_RKE2_VERSION=${RKE2_VERSION} sh -"
    sleep 5
    ssh_exec "${node}" "systemctl enable rke2-agent.service"
    sleep 5
    echo "Aguardando o serviço em ${node} ser habilitado pelo systemd..."
    for i in {1..10}; do
        STATUS=$(ssh "${SSH_USER}@${node}" "sudo systemctl is-enabled rke2-agent.service" 2>/dev/null || echo "failed")
        if [ "$STATUS" == "enabled" ]; then echo "Serviço habilitado com sucesso!"; break; fi
        sleep 1; if [ $i -eq 10 ]; then echo "ERRO: O serviço não foi habilitado a tempo."; exit 1; fi
    done
    ssh_exec "${node}" "systemctl start rke2-agent.service"
done

# 5. CONFIGURAR FERRAMENTAS DE CLIENTE (KUBECTL E HELM)
echo -e "\n### Etapa 5: Configurando Ferramentas de Cliente (kubectl e Helm) ###"
mkdir -p ~/.kube
ssh_exec "${FIRST_SERVER}" "cp /etc/rancher/rke2/rke2.yaml /tmp/rke2.yaml"
ssh_exec "${FIRST_SERVER}" "chown ${SSH_USER}:${SSH_USER} /tmp/rke2.yaml"
scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@${FIRST_SERVER}:/tmp/rke2.yaml" ~/.kube/config
sed -i "s/127.0.0.1/${FIRST_SERVER}/g" ~/.kube/config
export KUBECONFIG=~/.kube/config
echo "--- Arquivo kubeconfig copiado e configurado. ---"
if ! command -v kubectl &> /dev/null; then echo "kubectl não encontrado. Tentando instalar..."; if command -v dnf &> /dev/null; then sudo dnf install -y kubectl; elif command -v yum &> /dev/null; then sudo yum install -y kubectl; else echo "AVISO: Não foi possível determinar o gerenciador de pacotes."; fi; fi

if ! command -v helm &> /dev/null; then
    echo "--- Helm não encontrado. Instalando... ---"
    curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
    chmod 700 get_helm.sh
    ./get_helm.sh
    rm ./get_helm.sh
else
    echo "Helm já está instalado."
fi

# 6. AGUARDAR ESTABILIZAÇÃO DO CLUSTER
echo -e "\n### Etapa 6: Aguardando Estabilização do Cluster ###"
TOTAL_NODES=$((${#SERVER_NODES[@]} + ${#AGENT_NODES[@]}))
echo "--- Etapa 6.1: Aguardando todos os nós ficarem 'Ready' ---"
for i in $(seq 1 ${WAIT_LOOPS}); do
    READY_NODES=$(kubectl get nodes --no-headers 2>/dev/null | grep -c ' Ready' || true)
    echo "Aguardando nós... ${READY_NODES}/${TOTAL_NODES} prontos."
    if [ "${READY_NODES}" -eq "${TOTAL_NODES}" ]; then echo "Todos os nós estão prontos!"; break; fi
    sleep 15; if [ $i -eq ${WAIT_LOOPS} ]; then echo "ERRO: Tempo de espera esgotado."; kubectl get nodes; exit 1; fi
done
kubectl get nodes -o wide --no-headers=false

echo -e "\n--- Etapa 6.2: Aguardando a rede do cluster (CNI) ficar operacional ---"
for i in $(seq 1 ${WAIT_LOOPS}); do
    DESIRED=$(kubectl get daemonset rke2-canal -n kube-system -o jsonpath='{.status.desiredNumberScheduled}' 2>/dev/null || echo 0)
    READY=$(kubectl get daemonset rke2-canal -n kube-system -o jsonpath='{.status.numberReady}' 2>/dev/null || echo 0)
    echo "Aguardando CNI (rke2-canal)... ${READY}/${DESIRED} prontos."
    if [ "${READY}" -eq "${DESIRED}" ] && [ "${DESIRED}" -gt 0 ]; then echo "CNI está operacional!"; break; fi
    sleep 15; if [ $i -eq ${WAIT_LOOPS} ]; then echo "ERRO: Tempo de espera esgotado para CNI."; kubectl get pods -n kube-system; exit 1; fi
done

echo -e "\n--- Etapa 6.3: Aguardando o DNS do cluster (CoreDNS) ficar operacional ---"
kubectl rollout status deployment/rke2-coredns-rke2-coredns -n kube-system --timeout=$((${WAIT_LOOPS} * 15))s

# 7. INSTALAR CERT-MANAGER
echo -e "\n### Etapa 7: Instalando Cert-Manager ###"
echo "Adicionando repositórios Helm..."
if ! helm repo list | grep -q "jetstack"; then helm repo add jetstack https://charts.jetstack.io; else echo "Repositório jetstack já existe."; fi
if ! helm repo list | grep -q "rancher-latest"; then helm repo add rancher-latest https://releases.rancher.com/server-charts/latest; else echo "Repositório rancher-latest já existe."; fi
helm repo update

echo "--- Instalando ou atualizando Cert-Manager... ---"
kubectl create namespace cert-manager || echo "Namespace cert-manager já existe."
helm upgrade --install cert-manager jetstack/cert-manager \
   --namespace cert-manager \
   --set crds.enabled=true \
   --set startupapicheck.enabled=false \
   --version "${CERT_MANAGER_VERSION}" \
   --timeout 10m \
   --wait
echo "Aguardando Cert-Manager..."
kubectl -n cert-manager rollout status deploy/cert-manager-webhook --timeout=5m

# 8. INSTALAR RANCHER
echo -e "\n### Etapa 8: Instalando Rancher ###"
echo "--- Aguardando o Ingress Controller ficar pronto antes de instalar o Rancher ---"
kubectl -n kube-system rollout status daemonset/rke2-ingress-nginx-controller --timeout=5m
echo "--- Pausando por 30 segundos para permitir que os webhooks do Ingress e Cert-Manager inicializem ---"
sleep 30
echo "--- Instalando ou atualizando Rancher... ---"
kubectl create namespace cattle-system || echo "Namespace cattle-system já existe."
helm upgrade --install rancher rancher-latest/rancher \
    --namespace cattle-system \
    --set hostname="${RANCHER_HOSTNAME}" \
    --set replicas=${REPLICAS} \
    --set bootstrapPassword=admin \
    --set global.cattle.cni.enabled=true \
    --set nodeSelector."node-role\.kubernetes\.io/control-plane"=true \
    --timeout 10m \
    --wait
echo "Aguardando Rancher... (Isso pode levar vários minutos)"
kubectl -n cattle-system rollout status deploy/rancher --timeout=10m

# 9. CONFIGURAR ACESSO NODEPORT
echo -e "\n### Etapa 9: Configurando acesso NodePort para Rancher ###"
echo "--- Aplicando patch no serviço Rancher para usar NodePort ---"
kubectl patch svc rancher -n cattle-system --type='json' -p='[{"op": "replace", "path": "/spec/type", "value": "NodePort"}, {"op": "add", "path": "/spec/ports/1/nodePort", "value": 30443}]'

echo "--- Aguardando atualização do serviço ---"
sleep 10

# Obter o IP do primeiro nó server para acesso NodePort
FIRST_SERVER_IP=$(echo ${FIRST_SERVER} | grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' || echo ${FIRST_SERVER})


# --- INSTRUÇÕES FINAIS ---
echo -e "\n\n============================================================"
echo "✅ INSTALAÇÃO DO RANCHER CONCLUÍDA!"
echo "============================================================"
echo "Você pode acessar sua interface Rancher usando qualquer método:"
echo ""
echo "🌐 ACESSO PRIMÁRIO (NodePort - Recomendado):"
echo "URL: https://${FIRST_SERVER_IP}:30443"
echo ""
echo "🔗 ACESSO ALTERNATIVO (Ingress - se DNS estiver configurado):"
echo "URL: https://${RANCHER_HOSTNAME}"
echo ""
echo "📋 CREDENCIAIS DE LOGIN:"
echo "Usuário: admin"
echo "Senha Bootstrap: admin"
echo "IMPORTANTE: Faça login e defina a senha imediatamente."
echo ""
echo "🔧 GERENCIAMENTO DO CLUSTER:"
echo "Para gerenciar o cluster, certifique-se de que seu KUBECONFIG esteja definido:"
echo "export KUBECONFIG=~/.kube/config"
echo ""
echo "📝 OBSERVAÇÕES:"
echo "- Acesso NodePort (porta 30443) está configurado como método de acesso primário"
echo "- Acesso Ingress requer configuração DNS adequada para ${RANCHER_HOSTNAME}"
echo "- Todos os nós do cluster podem ser usados para acesso NodePort na porta 30443"
echo "============================================================"