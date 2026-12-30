

set -uo pipefail

PAPEIS="administrador direcao veterinario rececionista armazem"
SENHA="Teste#$RANDOM$RANDOM"
apagar=""; criar=""
for p in $PAPEIS; do
  apagar+="DROP USER IF EXISTS 'teste_$p'@'localhost';"
  criar+="CREATE USER 'teste_$p'@'localhost' IDENTIFIED BY '$SENHA' DEFAULT ROLE $p;"
done
sql_testes=$(mktemp); trap 'rm -f "$sql_testes"' EXIT

cat > "$sql_testes" <<'FIM'
veterinario|sim|SELECT * FROM vw_historico_clinico
veterinario|sim|SELECT * FROM vw_ficha_animal
veterinario|sim|SELECT peso_animal, relatorio FROM Consultas
veterinario|sim|CALL sp_registar_resultado(-1, 1, 'x')
veterinario|sim|CALL sp_passar_receita(-1, '[]')
veterinario|nao|SELECT data_pagamento FROM Consultas
veterinario|nao|SELECT * FROM vw_valor_consulta
veterinario|nao|SELECT NIF FROM Funcionarios
veterinario|nao|CALL sp_registar_pagamento(-1, 'mbway')
veterinario|nao|UPDATE Consultas SET estado = 'paga' WHERE FALSE
veterinario|nao|UPDATE Medicamentos SET stock = 0 WHERE FALSE
veterinario|nao|UPDATE Clientes SET nome = 'x' WHERE FALSE
rececionista|sim|INSERT INTO Clientes SELECT * FROM Clientes WHERE FALSE
rececionista|sim|UPDATE Animais SET estado = 'Inativo' WHERE FALSE
rececionista|sim|SELECT * FROM vw_consultas_por_pagar
rececionista|sim|SELECT * FROM vw_historico_clinico
rececionista|sim|CALL sp_cancelar_consulta(-1, 'x')
rececionista|sim|CALL sp_registar_pagamento(-1, 'mbway')
rececionista|nao|UPDATE Consultas SET relatorio = 'x' WHERE FALSE
rececionista|nao|CALL sp_registar_resultado(-1, 1, 'x')
rececionista|nao|CALL sp_passar_receita(-1, '[]')
rececionista|nao|DELETE FROM Clientes WHERE FALSE
rececionista|nao|UPDATE Especialidades SET preco = 1 WHERE FALSE
rececionista|nao|SELECT * FROM Auditorias
armazem|sim|SELECT * FROM vw_medicamentos_receitados
armazem|sim|SELECT id_medicamento, quantidade FROM Prescricoes
armazem|sim|INSERT INTO Medicamentos SELECT * FROM Medicamentos WHERE FALSE
armazem|sim|UPDATE Medicamentos SET preco_atual = 1 WHERE FALSE
armazem|sim|CALL sp_entrada_stock(-1, 1)
armazem|nao|UPDATE Medicamentos SET stock = 0 WHERE FALSE
armazem|nao|SELECT dose FROM Prescricoes
armazem|nao|SELECT * FROM Clientes
armazem|nao|SELECT * FROM Consultas
armazem|nao|SELECT * FROM vw_historico_clinico
direcao|sim|SELECT * FROM Auditorias
direcao|sim|SELECT * FROM vw_consultas_canceladas
direcao|sim|CALL sp_faturacao_periodo('2026-01-01', '2026-12-31')
direcao|sim|UPDATE Especialidades SET preco = 1 WHERE FALSE
direcao|sim|INSERT INTO Funcionarios SELECT * FROM Funcionarios WHERE FALSE
direcao|nao|UPDATE Consultas SET relatorio = 'x' WHERE FALSE
direcao|nao|CALL sp_registar_pagamento(-1, 'mbway')
direcao|nao|DELETE FROM Funcionarios WHERE FALSE
direcao|nao|CREATE TABLE teste (x INT)
administrador|sim|CREATE USER IF NOT EXISTS 'teste_armazem'@'localhost'
administrador|sim|CREATE OR REPLACE VIEW vw_teste AS SELECT 1 AS x
administrador|sim|DROP VIEW vw_teste
FIM

if ! mysql "$@" -e "$apagar $criar"; then
  echo "Não foi possível criar os utilizadores de teste." >&2; exit 1
fi

falhas=0; total=0
while IFS='|' read -r papel esperado instrucao; do
  total=$((total + 1))
  erro=$(MYSQL_PWD="$SENHA" mysql --no-defaults -h localhost -u "teste_$papel" VetCare \
         -e "$instrucao" 2>&1 >/dev/null </dev/null | grep -o 'ERROR [0-9]*' | head -1)

  case "${erro#ERROR }" in
    ""|1644|1452)                  obtido=sim ;;
    1044|1142|1143|1227|1370)      obtido=nao ;;
    *)                             obtido="$erro" ;;
  esac
  if [ "$obtido" = "$esperado" ]; then r=OK; else r="FALHOU ($obtido)"; falhas=$((falhas + 1)); fi
  printf '%-13s %-4s %-9s %s\n' "$papel" "$esperado" "$r" "$instrucao"
done < "$sql_testes"

mysql "$@" -e "$apagar" || { echo "Faltou apagar os utilizadores teste_*." >&2; falhas=$((falhas + 1)); }
echo "$((total - falhas)) de $total testes passaram."
[ "$falhas" -eq 0 ]

