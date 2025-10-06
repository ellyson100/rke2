#!/bin/bash

# ==============================================================================
# Script de Desinstalação Completa para RKE2 e Rancher
# ==============================================================================
#
# DESCRIÇÃO:
# Este script remove completamente o Rancher, RKE2 e todos os seus dados de um cluster
# de múltiplos nós. É projetado para ser seguro, exigindo confirmação
# manual e continuando a execução mesmo que algumas etapas falhem.
#
# ATENÇÃO: ESTA AÇÃO É DESTRUTIVA E IRREVERSÍVEL.
#
# PRÉ-REQUISITOS:
# 1. Uma máquina admin com acesso aos utilitários 'kubectl' e 'helm'.
# 2. Acesso SSH sem senha da máquina admin para todos os nós do cluster.
# 3. O SSH_USER deve ter privilégios sudo em todos os nós.
#
# ==============================================================================

set -o pipefail

# --- CONFIGURAÇÃO - VERIFIQUE SE CORRESPONDE À SUA INSTALAÇÃO ---

# Usuário para conexões SSH.
SSH_USER="rke2"

# Diretório de dados customizado que foi usado na instalação.
RKE2_DATA_DIR="/dados/rke2"

# Diretório de logs customizado que foi usado na instalação.
KUBELET_LOG_DIR="/dados/kubelet"

# Array de nós RKE2 Server (Control Plane).
# SERVER_NODES=("rancher1" "rancher2")
SERVER_NODES=("10.98.4.82" "10.98.4.83" "10.98.4.84")

# Array de nós RKE2 Agent (Worker).
AGENT_NODES=("10.98.4.85" "10.98.4.86" "10.98.4.87" "10.98.4.88" "10.98.4.89")

# --- FIM DA CONFIGURAÇÃO ---

# --- FUNÇÕES AUXILIARES ---

ssh_exec() {
    local node_ip=$1
    shift
    local cmd=$@
    echo "-----> [${node_ip}] Executando: ${cmd}"
    # A adição de '|| true' garante que o script continue mesmo se um comando falhar
    ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@${node_ip}" "sudo bash -c '${cmd}'" || true
}

force_delete_namespace() {
    local NS=$1
    echo "--- Tentando excluir o namespace '$NS' ---"
    
    if ! kubectl delete namespace "$NS" --timeout=2m --ignore-not-found=true; then
        echo "AVISO: O namespace '$NS' está travado no estado 'Terminating' (provavelmente por causa de finalizers)."
        echo "--- Forçando a remoção de finalizers de todos os recursos em '$NS' ---"

        API_RESOURCES=$(kubectl api-resources --namespaced=true -o name | tr "\n" "," | sed 's/,$//')
        if [ -n "$API_RESOURCES" ]; then
            kubectl get -n "$NS" -o json "$API_RESOURCES" | \
            jq -r '.items[] | "kubectl patch -n '"$NS"' \(.kind) \(.metadata.name) --type=merge -p \"{\\\"metadata\\\":{\\\"finalizers\\\":[]}}\""' | sh || \
            echo "AVISO: Não foi possível limpar todos os finalizers (pode já estar limpo ou não haver recursos com finalizers)."
        fi
        
        echo "--- Retentando a exclusão do namespace '$NS' ---"
        kubectl delete namespace "$NS" --ignore-not-found=true --force --grace-period=0 || echo "AVISO: Falha ao forçar a exclusão do namespace '$NS'."
    else
        echo "Namespace '$NS' excluído com sucesso."
    fi
}

# --- ETAPA DE CONFIRMAÇÃO DE SEGURANÇA ---

echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!! AVISO !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
echo "Este script irá remover PERMANENTEMENTE o Rancher e o RKE2 de todos os nós."
echo "Esta ação é DESTRUTIVA e todos os dados do cluster serão perdidos."
echo ""
echo "Nós a serem limpos:"
echo "Servers: ${SERVER_NODES[@]}"
echo "Agents:  ${AGENT_NODES[@]}"
echo "Diretórios a serem removidos: ${RKE2_DATA_DIR} e ${KUBELET_LOG_DIR}"
echo ""
read -p "Você tem ABSOLUTA certeza que deseja continuar? Digite 'sim' para prosseguir: " CONFIRMATION

if [ "$CONFIRMATION" != "sim" ]; then
    echo "Desinstalação cancelada pelo usuário."
    exit 1
fi

echo -e "\n### Confirmação recebida. Iniciando desinstalação... ###"

# --- ETAPA 1: REMOVER COMPONENTES DO KUBERNETES (RANCHER, CERT-MANAGER) ---

echo -e "\n### Etapa 1: Removendo aplicações do cluster via Helm e kubectl ###"
export KUBECONFIG=~/.kube/config

if ! command -v kubectl &> /dev/null || ! kubectl get nodes &> /dev/null; then
    echo "AVISO: kubectl não está configurado ou não consegue se conectar ao cluster. Pulando a remoção de componentes do Kubernetes."
else
    echo "--- Desinstalando Rancher ---"
    helm uninstall rancher -n cattle-system || echo "AVISO: Falha ao desinstalar o Helm chart do Rancher (pode já ter sido removido)."

    echo "--- Desinstalando Cert-Manager ---"
    helm uninstall cert-manager -n cert-manager || echo "AVISO: Falha ao desinstalar o Helm chart do Cert-Manager (pode já ter sido removido)."

    # Usar a função robusta para excluir os namespaces.
    force_delete_namespace "cattle-system"
    force_delete_namespace "cert-manager"

    echo "--- Removendo Repositórios Helm ---"
    helm repo remove rancher-latest || true
    helm repo remove jetstack || true
fi

# --- ETAPA 2: EXECUTAR DESINSTALADOR OFICIAL DO RKE2 ---

ALL_NODES=("${SERVER_NODES[@]}" "${AGENT_NODES[@]}")
echo -e "\n### Etapa 2: Executando o desinstalador oficial do RKE2 em todos os nós ###"

for node in "${ALL_NODES[@]}"; do
    echo "--- Iniciando desinstalação no nó: ${node} ---"

    if ssh "${SSH_USER}@${node}" 'sudo [ -f /usr/local/bin/rke2-uninstall.sh ]'; then
        ssh_exec "${node}" "/usr/local/bin/rke2-uninstall.sh"
    elif ssh "${SSH_USER}@${node}" 'sudo [ -f /usr/bin/rke2-uninstall.sh ]'; then
        ssh_exec "${node}" "/usr/bin/rke2-uninstall.sh"
    else
        echo "AVISO: Script de desinstalação oficial (rke2-uninstall.sh) não encontrado em ${node}. Pulando esta etapa para o nó."
    fi
done

# --- ETAPA 3: LIMPEZA PROFUNDA DE ARQUIVOS E DIRETÓRIOS RESIDUAIS ---

echo -e "\n### Etapa 3: Removendo arquivos, diretórios e montagens residuais ###"
for node in "${ALL_NODES[@]}"; do
    echo "--- Realizando limpeza profunda no nó: ${node} ---"

    # Desmonta volumes que podem travar a remoção dos diretórios.
    echo "--- Tentando desmontar volumes presos dentro de ${RKE2_DATA_DIR} e ${KUBELET_LOG_DIR}..."
    ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@${node}" 'sudo bash -s' <<'EOF'
mount | grep -E '/dados/rke2|/dados/log' | awk '{print $3}' | sort -r | xargs -r umount -l
EOF
    
    echo "--- Aguardando 5 segundos para a desmontagem ser concluída..."
    ssh_exec "${node}" "sleep 5"

    echo "--- Removendo diretórios de dados, logs e configuração..."
    ssh_exec "${node}" "rm -rf /etc/rancher/"
    ssh_exec "${node}" "rm -rf ${RKE2_DATA_DIR}"
    ssh_exec "${node}" "rm -rf ${KUBELET_LOG_DIR}"
    ssh_exec "${node}" "rm -rf /var/lib/kubelet"
    echo "--- Resetando serviços systemd que possam ter falhado ---"
    ssh_exec "${node}" "systemctl reset-failed"
done



# --- ETAPA 4: LIMPEZA FINAL NA MÁQUINA DE ADMINISTRAÇÃO ---

echo -e "\n### Etapa 4: Limpando o arquivo de configuração do kubectl local ###"
rm -f ~/.kube/config
echo "Arquivo ~/.kube/config removido."

echo -e "\n============================================================"
echo "✅ DESINSTALAÇÃO CONCLUÍDA"
echo "============================================================"
echo "Todos os componentes do RKE2 e Rancher foram removidos."
echo "É ALTAMENTE RECOMENDADO reiniciar todos os nós para garantir que"
echo "todas as montagens de rede, processos e regras de iptables sejam completamente limpos."
echo "============================================================"