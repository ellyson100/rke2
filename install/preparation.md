# Documentação de Preparação e Instalação - Cluster Rancher RKE2

## Parte 1: Criar o Usuário `rke2` em Todos os Nós

Você deve executar estes passos em **todos** os seus nós do cluster (8 nós total: 3 Control Plane + 5 Workers).

**Nós Control Plane (Server):**
- `10.98.4.82` (Nó principal/seed)
- `10.98.4.83`
- `10.98.4.84`

**Nós Worker (Agent):**
- `10.98.4.85`
- `10.98.4.86`
- `10.98.4.87`
- `10.98.4.88`
- `10.98.4.89`

### Procedimentos de Configuração:

1.  **Criar o usuário:**
    ```bash
    sudo useradd -m -s /bin/bash rke2
    ```

2.  **Definir a senha do usuário:**
    *Você precisará desta senha para fazer login como `rke2` pela primeira vez.*
    ```bash
    sudo passwd rke2
    ```

3.  **Conceder privilégios sudo sem senha ao novo usuário:**
    ```bash
    echo 'rke2 ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/99-rke2
    sudo chmod 0440 /etc/sudoers.d/99-rke2
    ```

4.  **Criar diretórios de dados customizados:**
    ```bash
    sudo mkdir -p /dados/rke2
    sudo mkdir -p /dados/kubelet
    sudo chown -R rke2:rke2 /dados/rke2 /dados/kubelet
    ```

---

## Parte 2: Configurar SSH sem Senha

Agora, a partir do seu nó principal (`10.98.4.82`), você irá configurar as chaves SSH para o usuário `rke2`.

1.  **Alternar para o usuário `rke2` no nó principal:**
    ```bash
    su - rke2
    ```

2.  **Gerar uma chave SSH:**
    *Quando solicitar um arquivo e passphrase, apenas pressione **Enter** para aceitar os padrões.*
    ```bash
    ssh-keygen
    ```

3.  **Copiar a nova chave para todos os nós do cluster:**
    *Você será solicitado a fornecer a senha do usuário `rke2` para cada comando.*
    ```bash
    # Nós Control Plane
    ssh-copy-id rke2@10.98.4.82
    ssh-copy-id rke2@10.98.4.83
    ssh-copy-id rke2@10.98.4.84
    
    # Nós Worker
    ssh-copy-id rke2@10.98.4.85
    ssh-copy-id rke2@10.98.4.86
    ssh-copy-id rke2@10.98.4.87
    ssh-copy-id rke2@10.98.4.88
    ssh-copy-id rke2@10.98.4.89
    ```

---

## Parte 3: Configurações Técnicas do Cluster

### 📋 Especificações da Instalação Atual

- **Versão RKE2**: v1.33.4+rke2r1
- **Versão Cert-Manager**: v1.18.2
- **Diretório de Dados RKE2**: `/dados/rke2`
- **Diretório de Logs Kubelet**: `/dados/kubelet`
- **Hostname Rancher**: `rancherhom.caixavidaeprevidencia.intranet`
- **Token do Cluster**: `siasrancher`

### 🏗️ Arquitetura do Cluster Atual

- **Nós Server (Control Plane)**: 3 nós (`10.98.4.82`, `10.98.4.83`, `10.98.4.84`)
- **Nós Agent (Worker)**: 5 nós (`10.98.4.85` até `10.98.4.89`)
- **Total de Nós**: 8
- **Réplicas Rancher**: 2
- **Porta NodePort**: 30443

### ⚙️ Configurações Automáticas do Script

O script [`install.sh`](install.sh:1) automaticamente:

- Desabilita SELinux e Firewalld em todos os 8 nós
- Cria os diretórios de dados customizados em cada nó
- Configura TLS-SAN para o hostname do Rancher
- Instala RKE2 com versão específica em todos os nós
- Configura Cert-Manager e Rancher
- Estabelece acesso NodePort na porta 30443

---

## Parte 4: Acesso Pós-Instalação

Após a execução completa do script, você pode acessar o Rancher usando os seguintes métodos:

### 🌐 Método de Acesso Primário (NodePort - Recomendado)

Acesse o Rancher diretamente via NodePort usando o endereço IP de **qualquer** nó do cluster:

```bash
# URL de exemplo (substitua pelo IP real de qualquer nó)
https://<IP_DO_NO>:30443
```

**Exemplos de URLs de acesso (qualquer um dos 8 nós):**
- `https://10.98.4.82:30443` (Control Plane 1)
- `https://10.98.4.83:30443` (Control Plane 2)
- `https://10.98.4.84:30443` (Control Plane 3)
- `https://10.98.4.85:30443` (Worker 1)
- `https://10.98.4.86:30443` (Worker 2)
- `https://10.98.4.87:30443` (Worker 3)
- `https://10.98.4.88:30443` (Worker 4)
- `https://10.98.4.89:30443` (Worker 5)

### 🔗 Método de Acesso Alternativo (Ingress - Requer DNS)

Se você configurou DNS para o hostname, também pode acessar via:

```bash
# URL alternativa (requer configuração DNS)
https://rancherhom.caixavidaeprevidencia.intranet
```

### 🔐 Obtendo a Senha de Bootstrap

#### Método 1: Usar Senha Padrão
O script define a senha de bootstrap padrão como:
```
Usuário: admin
Senha do bootstrap: admin
```

#### Método 2: Recuperar Senha Gerada
Se você precisar recuperar a senha de bootstrap, execute:

```bash
echo https://rancherhom.caixavidaeprevidencia.intranet/dashboard/?setup=$(kubectl get secret --namespace cattle-system bootstrap-secret -o go-template='{{.data.bootstrapPassword|base64decode}}')
```

#### Método 3: Obter Apenas a Senha
Para obter apenas a senha de bootstrap:

```bash
kubectl get secret --namespace cattle-system bootstrap-secret -o go-template='{{.data.bootstrapPassword|base64decode}}{{ "\n" }}'
```

---

## Parte 5: Procedimentos de Desinstalação

### ⚠️ AVISO CRÍTICO DE SEGURANÇA

O script [`uninstall.sh`](uninstall.sh:1) realiza uma **remoção completa e irreversível** de todos os componentes do cluster. Esta ação é **DESTRUTIVA** e todos os dados serão perdidos permanentemente.

### 🗑️ Processo de Desinstalação

1. **Confirmação de Segurança**: O script exige confirmação manual digitando `sim`
2. **Remoção de Aplicações**: Remove Rancher e Cert-Manager via Helm
3. **Desinstalação RKE2**: Executa o desinstalador oficial em todos os 8 nós
4. **Limpeza Profunda**: Remove diretórios customizados e configurações residuais
5. **Limpeza Local**: Remove arquivo kubeconfig local

### 📂 Diretórios Removidos Durante Desinstalação

- `/etc/rancher/` (configurações)
- `/dados/rke2` (dados RKE2)
- `/dados/kubelet` (logs Kubelet)
- `/var/lib/kubelet` (dados Kubelet padrão)
- `~/.kube/config` (configuração local kubectl)

### 🔄 Pós-Desinstalação

**É ALTAMENTE RECOMENDADO** reiniciar todos os 8 nós após a desinstalação para garantir que:
- Todas as montagens de rede sejam limpas
- Processos residuais sejam terminados
- Regras de iptables sejam completamente removidas

---

## Parte 6: Gerenciamento do Cluster

### 🛠️ Ferramentas de Administração

Para gerenciar o cluster, certifique-se de que seu KUBECONFIG esteja definido:

```bash
export KUBECONFIG=~/.kube/config
```

### 📊 Comandos Úteis de Monitoramento

```bash
# Verificar status dos nós (deve mostrar 8 nós)
kubectl get nodes -o wide

# Verificar pods do sistema
kubectl get pods -n kube-system

# Verificar status do Rancher
kubectl get pods -n cattle-system

# Verificar serviços e portas
kubectl get svc -n cattle-system

# Verificar distribuição de pods nos nós
kubectl get pods -o wide --all-namespaces
```

### 🔧 Troubleshooting

#### Verificar Logs do RKE2
```bash
# Em nós server (Control Plane)
sudo journalctl -u rke2-server -f

# Em nós agent (Worker)
sudo journalctl -u rke2-agent -f
```

#### Verificar Conectividade
```bash
# Testar conectividade entre nós
kubectl get nodes
kubectl describe nodes

# Verificar recursos do cluster
kubectl top nodes
kubectl top pods --all-namespaces
```

### 📈 Monitoramento de Recursos

Com 8 nós, é importante monitorar:

```bash
# Verificar uso de recursos por nó
kubectl describe nodes | grep -A 5 "Allocated resources"

# Verificar pods por nó
kubectl get pods -o wide --all-namespaces | sort -k7

# Verificar eventos do cluster
kubectl get events --sort-by=.metadata.creationTimestamp
```

---

## ⚠️ Notas Importantes de Segurança

1. **Altere a senha padrão imediatamente** após o primeiro login
2. **Configure o gerenciamento adequado de usuários** e controles de acesso
3. **Configure DNS adequadamente** se usar o método ingress
4. **Revise as configurações de firewall** para ambientes de produção
5. **Faça backup regular** dos dados críticos do cluster
6. **Monitore os logs** regularmente para identificar problemas
7. **Mantenha as versões atualizadas** conforme recomendações de segurança
8. **Monitore recursos** com 8 nós para evitar sobrecarga
9. **Configure alertas** para falhas de nós em clusters maiores

---

## 📝 Resumo de URLs e Credenciais

### 🌐 URLs de Acesso
- **NodePort (Primário)**: `https://<IP_QUALQUER_DOS_8_NOS>:30443`
- **Ingress (Alternativo)**: `https://rancherhom.caixavidaeprevidencia.intranet`

### 🔐 Credenciais Padrão
- **Usuário**: `admin`
- **Senha**: `admin`

### 📂 Diretórios Importantes
- **Dados RKE2**: `/dados/rke2`
- **Logs Kubelet**: `/dados/kubelet`
- **Configurações**: `/etc/rancher/`

### 🖥️ Configuração do Cluster
- **Total de Nós**: 8 (3 Control Plane + 5 Workers)
- **IPs Control Plane**: `10.98.4.82`, `10.98.4.83`, `10.98.4.84`
- **IPs Workers**: `10.98.4.85`, `10.98.4.86`, `10.98.4.87`, `10.98.4.88`, `10.98.4.89`
- **Réplicas Rancher**: 2
- **Versão RKE2**: v1.33.4+rke2r1

---

*Documentação atualizada para refletir a configuração atual de 8 nós e as versões mais recentes dos scripts de instalação e desinstalação.*