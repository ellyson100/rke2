#!/bin/bash

# Diretório para salvar os arquivos YAML gerados
OUTPUT_DIR="generated_ingresses"
# Arquivo de entrada com os dados da tabela
INPUT_FILE="Ingresses.txt"

# Verifica se o arquivo de entrada existe
if [ ! -f "$INPUT_FILE" ]; then
    echo "Erro: O arquivo de entrada '$INPUT_FILE' não foi encontrado."
    exit 1
fi

# Limpa o diretório antigo para evitar arquivos incorretos
rm -rf "$OUTPUT_DIR"
mkdir -p "$OUTPUT_DIR"

echo "Iniciando a geração dos manifestos de Ingress..."

tail -n +2 "$INPUT_FILE" | while read -r namespace name request_host path_type path extra_col target_service port ingress_class; do
  
  # Define o nome do arquivo de saída
  FILENAME="$OUTPUT_DIR/${namespace}-${name}-ingress.yaml"

  echo "Gerando: $FILENAME"

  # --- TEMPLATE YAML ATUALIZADO ---
  cat > "$FILENAME" <<EOF
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: $name
  namespace: $namespace
  annotations:
    # Esta anotação continua sendo importante para o NGINX entender o regex no path
    nginx.ingress.kubernetes.io/use-regex: "true"
spec:
  # ESTE É O CAMPO CORRETO PARA A VERSÃO ATUAL DO KUBERNETES
  ingressClassName: $ingress_class
  rules:
  - host: "$request_host"
    http:
      paths:
      - path: "$path"
        pathType: ImplementationSpecific
        backend:
          service:
            name: $target_service
            port:
              number: $port
EOF
done

echo "Geração concluída! Os arquivos em '$OUTPUT_DIR' agora estão corretos."