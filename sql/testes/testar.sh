#!/usr/bin/env bash
# Recria a BD VetCare de raiz e corre todos os scripts pela ordem:
# esquema (sql/schema/run_all.sql), povoamento, vistas, interrogações, índices,
# procedimentos/funções/gatilhos e, no fim, os testes automáticos destes
# (sql/testes/testes_procedimentos.sql). Termina com erro se algum teste falhar.
#
# Uso, na raiz do repositório:
#   sql/testes/testar.sh -u <utilizador> -p
# Para não escrever a palavra-passe em cada passo, guardar o login uma vez:
#   mysql_config_editor set --login-path=vetcare -u <utilizador> -p
#   sql/testes/testar.sh --login-path=vetcare
# ATENÇÃO: apaga a BD VetCare que existir no servidor antes de a recriar.
set -euo pipefail
raiz="$(cd "$(dirname "$0")/../.." && pwd)"

mysql "$@" -e "DROP SCHEMA IF EXISTS VetCare"
echo "== sql/schema/run_all.sql"
(cd "$raiz/sql/schema" && mysql "$@" < run_all.sql)
for f in povoamento/povoamento queries/01_vistas queries/02_interrogacoes queries/03_indices \
         queries/04_procedimentos_funcoes_gatilhos testes/testes_procedimentos; do
  echo "== sql/$f.sql"
  mysql "$@" -t < "$raiz/sql/$f.sql"
done
