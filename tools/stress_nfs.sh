#!/bin/bash

# --- Parâmetros Configuráveis ---
MOUNT_POINT="/SIAS"
# Número de arquivos a serem criados em cada ciclo. Aumente para mais estresse.
NUM_FILES=50000
# Nome do diretório de teste que será criado dentro do ponto de montagem.
TEST_DIR_NAME="stress_test_$(hostname)_$$"

# --- Início do Script ---

# Constrói o caminho completo para o diretório de teste
TEST_DIR="${MOUNT_POINT}/${TEST_DIR_NAME}"

# Função para limpar o diretório de teste ao sair (mesmo com Ctrl+C)
cleanup() {
  echo ""
  echo "$(date +'%Y-%m-%d %H:%M:%S') - Removendo diretório de teste: ${TEST_DIR}"
  if [ -d "${TEST_DIR}" ]; then
    rm -rf "${TEST_DIR}"
    if [ $? -ne 0 ]; then
      echo "$(date +'%Y-%m-%d %H:%M:%S') - AVISO: Falha ao remover o diretório de teste. A montagem pode estar instável."
    fi
  fi
  echo "$(date +'%Y-%m-%d %H:%M:%S') - Teste finalizado."
}

# Garante que a limpeza seja executada quando o script terminar ou for interrompido
trap cleanup EXIT

# 1. Verifica se o ponto de montagem está ativo
if ! mountpoint -q "${MOUNT_POINT}"; then
  echo "ERRO: O diretório ${MOUNT_POINT} não é um ponto de montagem ativo."
  exit 1
fi
echo "$(date +'%Y-%m-%d %H:%M:%S') - Ponto de montagem ${MOUNT_POINT} está ativo. Iniciando o teste..."

# 2. Cria um diretório de teste seguro
echo "$(date +'%Y-%m-%d %H:%M:%S') - Criando diretório de teste: ${TEST_DIR}"
mkdir "${TEST_DIR}"
if [ $? -ne 0 ]; then
  echo "ERRO: Não foi possível criar o diretório de teste em ${MOUNT_POINT}. Verifique as permissões ou a estabilidade da montagem."
  exit 1
fi

# 3. Inicia o loop de estresse
echo "$(date +'%Y-%m-%d %H:%M:%S') - Iniciando ciclo de criação e exclusão de ${NUM_FILES} arquivos..."
for i in $(seq 1 ${NUM_FILES}); do
  FILE_PATH="${TEST_DIR}/test_file_${i}.txt"
  TEST_CONTENT="Teste de escrita para o arquivo ${i} em $(date)"
  
  # Escreve no arquivo
  echo "${TEST_CONTENT}" > "${FILE_PATH}"
  if [ $? -ne 0 ]; then
    echo "ERRO FATAL: Falha ao ESCREVER no arquivo ${FILE_PATH}. A montagem provavelmente caiu."
    exit 1
  fi

  # Lê o arquivo
  cat "${FILE_PATH}" > /dev/null
  if [ $? -ne 0 ]; then
    echo "ERRO FATAL: Falha ao LER o arquivo ${FILE_PATH}. A montagem provavelmente caiu."
    exit 1
  fi
  
  # Imprime um ponto para mostrar progresso, sem poluir a tela
  echo -n "."
done

echo "" # Nova linha após os pontos de progresso
echo "$(date +'%Y-%m-%d %H:%M:%S') - Ciclo de ${NUM_FILES} operações concluído com sucesso!"

# A função cleanup() será chamada automaticamente na saída.
exit 0
