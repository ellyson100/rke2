#!/bin/bash

# Arquivo de log para registrar a saída das requisições.
LOG_FILE="rke2_connectivity_$(date +%Y%m%d_%H%M%S).log"

# Lista de URLs externas essenciais para a instalação.
# Inclui endereços públicos e exemplos para domínios privados.
declare -a urls=(
    "https://get.rke2.io"
    "https://releases.rancher.com/releases/latest/rancher-latest.tar.gz"
    "https://releases.k8s.io/"
    "https://quay.io/"
    "https://docker.io/"
    "https://raw.githubusercontent.com/rancher/rke2/master/README.md"
    "https://rpm.rancher.io/public.key"
    "https://get.rancher.io"
    "https://charts.jetstack.io/"
    "https://dl.fedoraproject.org/pub/epel/"
    "https://rpm.rancher.io/rke2/latest/common/centos/9/noarch/"
    "https://cvpregistry003.azurecr.io/v2/"
    "http://cvpregistry003.azurecr.io/v2/"
    "https://artifacthub.io/packages/search?org=cert-manager"
    "https://cert-manager.io/"
    
    # --- URLS DE EXEMPLO PARA AMBIENTES PRIVADOS (AZURE) ---
    #
    # ATENÇÃO: Substitua as URLs abaixo pelas suas. Elas são genéricas
    # e usadas apenas para demonstrar o formato.
    #
    # "https://mycompanyregistry.azurecr.io:443/my/image:tag"
    # "https://mycompanyartifacts.blob.core.windows.net/mycontainer/my-file.tar.gz"
)

# Limpa o arquivo de log para uma nova execução.
> $LOG_FILE

echo "Iniciando a verificação de conectividade para URLs externas."
echo "O log detalhado está sendo salvo em: $LOG_FILE"
echo "---------------------------------------------------------"

# Loop através da lista de URLs
for url in "${urls[@]}"; do
    echo "Verificando URL: $url"
    echo "[$url] - Iniciando verificação em $(date)" >> "$LOG_FILE"

    # curl -o: Salva a saída em um arquivo temporário.
    # -v: Habilita a saída verbosa (detalhes do processo de conexão).
    # -L: Segue redirecionamentos.
    # --show-error: Exibe erros mesmo se --fail for usado.
    # --max-time 15: Tempo máximo para a requisição.
    
    curl -o /dev/null -vL --show-error --max-time 15 "$url" >> "$LOG_FILE" 2>&1
    
    # Captura o código de saída do comando curl.
    if [[ $? -eq 0 ]]; then
        echo "  [SUCESSO] Conexão com $url estabelecida com sucesso."
    else
        echo "  [FALHA] Não foi possível conectar a $url. Verifique o log para mais detalhes."
        echo "  [ERRO] Conexão com $url falhou em $(date)." >> "$LOG_FILE"
    fi
    echo ""
done

echo "---------------------------------------------------------"
echo "Verificação concluída. Revise o arquivo de log para um relatório completo."
