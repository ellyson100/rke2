# RKE2 + Rancher Installation Script

Este repositório contém um script Bash abrangente para automatizar a instalação de um cluster Kubernetes RKE2 com Rancher Management Server em RHEL 9.

## 📋 Visão Geral

### Propósito
Instalar RKE2 (Rancher Kubernetes Engine 2) e Rancher Management Server em clusters Kubernetes com configuração automatizada completa.

### Arquitetura do Cluster Atual
- **3 nós Server (Control Plane)**: `10.98.4.82`, `10.98.4.83`, `10.98.4.84`
- **5 nós Agent (Worker)**: `10.98.4.85`, `10.98.4.86`, `10.98.4.87`, `10.98.4.88`, `10.98.4.89`
- **Total**: 8 nós
- **Sistema Operacional**: RHEL 9 e distribuições similares (Rocky Linux, CentOS)

### 🚀 Escalabilidade
O script é **totalmente compatível com clusters de qualquer tamanho**:
- ✅ **8+ nós**: Configuração atual otimizada
- ✅ **Configuração flexível**: Apenas altere os arrays de nós
- ✅ **Alta disponibilidade**: Suporte a múltiplos control planes
- ✅ **Produção-ready**: Configuração robusta para ambientes críticos

## ⚙️ Configuração Principal

```bash
SSH_USER="rke2"
SERVER_NODES=("10.98.4.82" "10.98.4.83" "10.98.4.84")
AGENT_NODES=("10.98.4.85" "10.98.4.86" "10.98.4.87" "10.98.4.88" "10.98.4.89")
CLUSTER_TOKEN="siasrancher"
RANCHER_HOSTNAME="rancherhom.caixavidaeprevidencia.intranet"
RKE2_VERSION="v1.33.4+rke2r1"
CERT_MANAGER_VERSION="v1.18.2"
RKE2_DATA_DIR="/dados/rke2"
KUBELET_LOG_DIR="/dados/kubelet"
REPLICAS="2"
```

### 📊 Exemplos de Configuração para Diferentes Tamanhos de Cluster

#### Cluster Pequeno (3 nós - 2 Control Plane + 1 Worker):
```bash
SERVER_NODES=("node1" "node2")
AGENT_NODES=("node3")
REPLICAS="1"
```

#### Cluster Médio (5 nós - 3 Control Plane + 2 Workers):
```bash
SERVER_NODES=("node1" "node2" "node3")
AGENT_NODES=("node4" "node5")
REPLICAS="2"
```

#### Cluster Atual (8 nós - 3 Control Plane + 5 Workers):
```bash
SERVER_NODES=("10.98.4.82" "10.98.4.83" "10.98.4.84")
AGENT_NODES=("10.98.4.85" "10.98.4.86" "10.98.4.87" "10.98.4.88" "10.98.4.89")
REPLICAS="2"
```

#### Cluster Grande (12 nós - 5 Control Plane + 7 Workers):
```bash
SERVER_NODES=("node1" "node2" "node3" "node4" "node5")
AGENT_NODES=("node6" "node7" "node8" "node9" "node10" "node11" "node12")
REPLICAS="3"
```

## 🚀 Fluxo de Execução

### Etapa 1: Configuração Inicial e Validação
- Valida configuração de 8 nós (3 Control Plane + 5 Workers)
- Define o primeiro servidor (`10.98.4.82`) como seed do cluster
- Gera token do cluster se não fornecido

### Etapa 2: Preparação dos Nós
- **SELinux**: Desabilitado completamente (`SELINUX=disabled`)
- **Firewall**: Parado, desabilitado e mascarado
- **Diretórios customizados**: Cria `/dados/rke2` e `/dados/kubelet` em todos os 8 nós
- **Simplificação**: Elimina problemas de conectividade de rede

### Etapa 3: Instalação RKE2 - Nós Server (Control Plane)
- Instala primeiro servidor (`10.98.4.82`) como seed
- Configura servidores adicionais (`10.98.4.83`, `10.98.4.84`) para se conectarem ao primeiro
- Adiciona TLS SAN para o hostname do Rancher
- Configuração de alta disponibilidade com 3 control planes

### Etapa 4: Instalação RKE2 - Nós Agent (Workers)
- Instala 5 agentes (`10.98.4.85` até `10.98.4.89`) configurados para se conectar ao primeiro servidor
- Distribuição de carga de trabalho entre múltiplos workers

### Etapa 5: Configuração kubectl Local
- Copia kubeconfig do primeiro servidor
- Instala kubectl se não estiver presente
- Aguarda todos os 8 nós ficarem prontos

### Etapa 6: Instalação Helm
- Instala gerenciador de pacotes Kubernetes
- Adiciona repositórios necessários (jetstack, rancher-latest)

### Etapa 7: Instalação cert-manager
- Instala para certificados TLS automáticos
- Versão v1.18.2 (compatível com Rancher 2.7.x+)
- Aguarda webhook ficar operacional

### Etapa 8: Aguardar Ingress Controller RKE2
- Aguarda controlador de ingress integrado ficar pronto
- Pausa para inicialização completa dos webhooks

### Etapa 9: Instalação Rancher
- Instala via Helm chart
- Configura com senha bootstrap padrão "admin"
- **2 réplicas** otimizadas para cluster de 8 nós
- Restrição aos nós control plane via nodeSelector
- Aguarda deployment ficar pronto

### Etapa 10: Configuração de Acesso NodePort
- **NodePort**: Configura acesso via porta 30443 (método primário)
- **Patch automático**: Converte service para NodePort
- **Compatibilidade**: Mantém ingress como alternativa
- **Acesso universal**: Disponível em todos os 8 nós

## 🔧 Configuração de Réplicas do Rancher

### Réplicas Recomendadas por Tamanho de Cluster:

| Tamanho do Cluster | Control Planes | Workers | Réplicas Rancher | Configuração |
|-------------------|----------------|---------|------------------|--------------|
| **3 nós** | 2 | 1 | 1 | Desenvolvimento |
| **5 nós** | 3 | 2 | 2 | Teste |
| **8 nós** | 3 | 5 | 2 | **Configuração Atual** |
| **12+ nós** | 5 | 7+ | 3-5 | Produção |

### Como Alterar Réplicas:

**No script, linha ~259:**
```bash
# Para clusters pequenos (3-5 nós)
--set replicas=1 \

# Para clusters médios (6-8 nós) - ATUAL
--set replicas=2 \

# Para clusters grandes (9+ nós)
--set replicas=3 \
```

### Configuração Automática de Recursos:
```bash
# Adicionar limites para clusters maiores
--set resources.requests.cpu=1000m \
--set resources.requests.memory=2Gi \
--set resources.limits.cpu=2000m \
--set resources.limits.memory=4Gi \
```

## 📦 Como Usar

### Pré-requisitos Críticos
1. ✅ Acesso SSH sem senha para o usuário `rke2` em todos os 8 nós
2. ✅ Usuário com privilégios sudo em todos os nós
3. ✅ Hostnames únicos configurados
4. ✅ DNS apontando para hostname do Rancher (opcional)
5. ✅ Conectividade de rede entre todos os nós
6. ✅ Diretórios `/dados/rke2` e `/dados/kubelet` criados (script cria automaticamente)

### Execução
```bash
# 1. Tornar o script executável
chmod +x install.sh

# 2. Executar o script
./install.sh
```

## 🌐 Acesso ao Rancher

Após a execução bem-sucedida, o Rancher estará acessível através de:

### 🎯 Acesso Primário (NodePort - Recomendado)
```
URL: https://<IP_QUALQUER_DOS_8_NOS>:30443
```

**Exemplos de URLs disponíveis:**
- `https://10.98.4.82:30443` (Control Plane 1)
- `https://10.98.4.83:30443` (Control Plane 2)
- `https://10.98.4.84:30443` (Control Plane 3)
- `https://10.98.4.85:30443` (Worker 1)
- `https://10.98.4.86:30443` (Worker 2)
- `https://10.98.4.87:30443` (Worker 3)
- `https://10.98.4.88:30443` (Worker 4)
- `https://10.98.4.89:30443` (Worker 5)

### 🔗 Acesso Alternativo (Ingress - Requer DNS)
```
URL: https://rancherhom.caixavidaeprevidencia.intranet
```

### 🔐 Credenciais Iniciais
- **Usuário**: `admin`
- **Senha Bootstrap**: `admin`

> ⚠️ **IMPORTANTE**: Altere a senha imediatamente após o primeiro login!

## 🗑️ Desinstalação Completa

### Script de Desinstalação
O script [`uninstall.sh`](uninstall.sh:1) remove completamente todos os componentes:

```bash
# Executar desinstalação (DESTRUTIVO!)
chmod +x uninstall.sh
./uninstall.sh
```

### Processo de Desinstalação:
1. **Confirmação obrigatória**: Digite `sim` para confirmar
2. **Remove Rancher e Cert-Manager** via Helm
3. **Executa desinstalador oficial RKE2** em todos os 8 nós
4. **Remove diretórios customizados**: `/dados/rke2`, `/dados/kubelet`
5. **Limpeza completa**: Configurações, montagens, processos

> ⚠️ **AVISO**: Ação irreversível! Todos os dados serão perdidos.

## ✅ Pontos Fortes

- ✅ **Automação completa** do processo de instalação
- ✅ **Cluster de produção** com 8 nós (3 Control Plane + 5 Workers)
- ✅ **Alta disponibilidade** com múltiplos control planes
- ✅ **Tratamento de erros** com `set -e` e `set -o pipefail`
- ✅ **Configuração simplificada** (SELinux e Firewall desabilitados)
- ✅ **Aguarda readiness** dos componentes antes de prosseguir
- ✅ **Documentação clara** com pré-requisitos e instruções
- ✅ **Duplo método de acesso** (NodePort + Ingress)
- ✅ **Diretórios customizados** para melhor organização
- ✅ **Desinstalação segura** com confirmações
- ✅ **Interface em português brasileiro**

## ⚠️ Pontos de Atenção

- ⚠️ **Senha padrão**: Bootstrap password "admin" deve ser alterada imediatamente
- ⚠️ **SELinux desabilitado**: Adequado para ambientes controlados
- ⚠️ **Firewall desabilitado**: Requer segurança externa em produção
- ⚠️ **Certificados**: Usa certificados gerados pelo Rancher
- ⚠️ **Warnings de API**: Normais no Kubernetes 1.33+ (APIs v1 Endpoints depreciadas)
- ⚠️ **Réplicas**: 2 réplicas otimizadas para cluster de 8 nós
- ⚠️ **Recursos**: Monitorar uso com 8 nós ativos
- ⚠️ **Backup**: Implementar estratégia de backup para dados críticos

## 🔧 Gerenciamento do Cluster

Para gerenciar o cluster após a instalação:

```bash
# Configurar KUBECONFIG
export KUBECONFIG=~/.kube/config

# Verificar status dos nós (deve mostrar 8 nós)
kubectl get nodes -o wide

# Verificar pods do sistema
kubectl get pods -n kube-system

# Verificar status do Rancher (2 réplicas)
kubectl get pods -n cattle-system

# Verificar distribuição de pods
kubectl get pods -o wide --all-namespaces

# Verificar recursos do cluster
kubectl top nodes
kubectl top pods --all-namespaces
```

## 🛠️ Função Auxiliar

A função `ssh_exec()` executa comandos remotos via SSH com sudo, essencial para automação do cluster:

```bash
ssh_exec() {
    local node_ip=$1
    shift
    local cmd=$@
    echo "-----> [${node_ip}] Executando: ${cmd}"
    ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "${SSH_USER}@${node_ip}" "sudo bash -c '${cmd}'"
}
```

## 📊 Monitoramento e Troubleshooting

### Comandos de Monitoramento:
```bash
# Verificar eventos do cluster
kubectl get events --sort-by=.metadata.creationTimestamp

# Verificar uso de recursos por nó
kubectl describe nodes | grep -A 5 "Allocated resources"

# Verificar logs dos serviços RKE2
sudo journalctl -u rke2-server -f  # Control Plane
sudo journalctl -u rke2-agent -f   # Workers
```

### Verificações de Saúde:
```bash
# Verificar conectividade entre nós
kubectl get nodes
kubectl get componentstatuses

# Verificar pods com problemas
kubectl get pods --all-namespaces | grep -v Running

# Verificar serviços
kubectl get svc --all-namespaces
```

## 📝 Notas Adicionais

- **NodePort**: Acesso garantido na porta 30443 em qualquer dos 8 nós do cluster
- **Ingress**: Requer configuração DNS adequada para funcionar
- **Certificados**: Gerados automaticamente pelo cert-manager
- **Alta Disponibilidade**: 3 control planes garantem disponibilidade contínua
- **Escalabilidade**: Suporte nativo a clusters de 3 a 100+ nós
- **Réplicas**: 2 réplicas do Rancher otimizadas para cluster de 8 nós
- **Diretórios**: Dados organizados em `/dados/rke2` e `/dados/kubelet`
- **Backup**: Implementar estratégia de backup para `/dados/rke2`

## 🎉 Resultado Final

Após execução bem-sucedida:
- ✅ Cluster RKE2 operacional (8 nós: 3 Control Plane + 5 Workers)
- ✅ Rancher Management Server instalado e configurado (2 réplicas)
- ✅ Acesso via NodePort (30443) em todos os 8 nós
- ✅ Acesso via Ingress (se DNS configurado)
- ✅ cert-manager para gerenciamento automático de certificados
- ✅ Helm instalado para gerenciamento de aplicações
- ✅ Configuração otimizada para alta disponibilidade
- ✅ Diretórios customizados para melhor organização
- ✅ Script de desinstalação completa disponível
- ✅ Interface completamente em português brasileiro

## 📋 Arquivos do Projeto

- [`install.sh`](install.sh:1) - Script principal de instalação
- [`uninstall.sh`](uninstall.sh:1) - Script de desinstalação completa
- [`preparation.md`](preparation.md:1) - Guia detalhado de preparação
- [`readme.md`](readme.md:1) - Este arquivo de documentação
- `deployments/` - Arquivos de deployment das aplicações
- `ingresses/` - Configurações de ingress
- `tests/` - Testes e validações

---

*Documentação atualizada para refletir a configuração atual de 8 nós (3 Control Plane + 5 Workers) e as versões mais recentes dos scripts.*