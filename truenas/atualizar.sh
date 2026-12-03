#!/bin/sh
# Atualiza o Sistema de Manutenção no TrueNAS com a versão mais nova do GitHub.
# Uso (no Shell do TrueNAS):  sudo sh /mnt/POOL/apps/manutencao/codigo/truenas/atualizar.sh
set -e

CODIGO="$(cd "$(dirname "$0")/.." && pwd)"

echo ">> Baixando a versão mais nova do código em $CODIGO"
docker run --rm -it -v "$CODIGO":/git alpine/git pull

echo ">> Construindo a imagem app-manutencao:latest (leva alguns minutos)"
docker build -t app-manutencao:latest "$CODIGO"

echo ""
echo "Pronto. Agora, no TrueNAS, vá em Apps, selecione o app 'manutencao' e clique em Stop e depois Start."
