

DROP USER IF EXISTS
  'admin_vetcare'@'localhost', 'direcao_samuel'@'localhost',
  'vet_ana'@'localhost', 'vet_bruno'@'localhost', 'vet_carla'@'localhost', 'vet_duarte'@'localhost',
  'rececao_eva'@'localhost', 'rececao_filipe'@'localhost', 'rececao_gabriela'@'localhost',
  'armazem_hugo'@'localhost';

DROP ROLE IF EXISTS administrador, direcao, veterinario, rececionista, armazem;


CREATE ROLE administrador, direcao, veterinario, rececionista, armazem;


GRANT ALL PRIVILEGES ON VetCare.* TO administrador WITH GRANT OPTION;
GRANT CREATE USER, CREATE ROLE, DROP ROLE, RELOAD, PROCESS ON *.* TO administrador;
GRANT ROLE_ADMIN, SHOW_ROUTINE ON *.* TO administrador;


GRANT SELECT ON VetCare.* TO direcao;
GRANT INSERT, UPDATE ON VetCare.Funcionarios           TO direcao;
GRANT INSERT, UPDATE ON VetCare.Telefones_Funcionarios TO direcao;
GRANT INSERT, UPDATE ON VetCare.Veterinarios           TO direcao;
GRANT INSERT, UPDATE ON VetCare.Rececionistas          TO direcao;
GRANT INSERT, UPDATE ON VetCare.Especialidades         TO direcao;
GRANT EXECUTE ON PROCEDURE VetCare.sp_faturacao_periodo TO direcao;
GRANT EXECUTE ON FUNCTION  VetCare.fn_valor_consulta    TO direcao;
GRANT EXECUTE ON FUNCTION  VetCare.fn_divida_cliente    TO direcao;


GRANT SELECT ON VetCare.Clientes           TO veterinario;
GRANT SELECT ON VetCare.Telefones_Clientes TO veterinario;
GRANT SELECT ON VetCare.CodigosPostais     TO veterinario;
GRANT SELECT ON VetCare.Animais            TO veterinario;
GRANT SELECT ON VetCare.Veterinarios       TO veterinario;
GRANT SELECT ON VetCare.Especialidades     TO veterinario;
GRANT SELECT ON VetCare.Medicamentos       TO veterinario;
GRANT SELECT ON VetCare.Receitas           TO veterinario;
GRANT SELECT ON VetCare.Prescricoes        TO veterinario;
GRANT SELECT (id_funcionario, nome, email, funcao) ON VetCare.Funcionarios TO veterinario;
GRANT SELECT (id_consulta, dia_consulta, hora_inicio, motivo, estado, preco_consulta,
              peso_animal, relatorio, data_marcacao, id_animal, id_vet, id_rececionista)
   ON VetCare.Consultas TO veterinario;
GRANT SELECT ON VetCare.vw_ficha_animal       TO veterinario;
GRANT SELECT ON VetCare.vw_veterinarios       TO veterinario;
GRANT SELECT ON VetCare.vw_agenda             TO veterinario;
GRANT SELECT ON VetCare.vw_historico_clinico  TO veterinario;
GRANT SELECT ON VetCare.vw_stock_medicamentos TO veterinario;
GRANT EXECUTE ON PROCEDURE VetCare.sp_registar_resultado TO veterinario;
GRANT EXECUTE ON PROCEDURE VetCare.sp_passar_receita     TO veterinario;


GRANT SELECT, INSERT, UPDATE ON VetCare.Clientes           TO rececionista;
GRANT SELECT, INSERT, UPDATE ON VetCare.Telefones_Clientes TO rececionista;
GRANT SELECT, INSERT, UPDATE ON VetCare.CodigosPostais     TO rececionista;
GRANT SELECT, INSERT, UPDATE ON VetCare.Animais            TO rececionista;
GRANT SELECT ON VetCare.Consultas      TO rececionista;
GRANT SELECT ON VetCare.Receitas       TO rececionista;
GRANT SELECT ON VetCare.Prescricoes    TO rececionista;
GRANT SELECT ON VetCare.Medicamentos   TO rececionista;
GRANT SELECT ON VetCare.Veterinarios   TO rececionista;
GRANT SELECT ON VetCare.Rececionistas  TO rececionista;
GRANT SELECT ON VetCare.Especialidades TO rececionista;
GRANT SELECT (id_funcionario, nome, email, funcao) ON VetCare.Funcionarios TO rececionista;
GRANT SELECT ON VetCare.vw_ficha_animal        TO rececionista;
GRANT SELECT ON VetCare.vw_veterinarios        TO rececionista;
GRANT SELECT ON VetCare.vw_agenda              TO rececionista;
GRANT SELECT ON VetCare.vw_valor_consulta      TO rececionista;
GRANT SELECT ON VetCare.vw_consultas_por_pagar TO rececionista;
GRANT SELECT ON VetCare.vw_historico_clinico   TO rececionista;
GRANT SELECT ON VetCare.vw_stock_medicamentos  TO rececionista;
GRANT EXECUTE ON PROCEDURE VetCare.sp_registar_cliente   TO rececionista;
GRANT EXECUTE ON PROCEDURE VetCare.sp_agendar_consulta   TO rececionista;
GRANT EXECUTE ON PROCEDURE VetCare.sp_reagendar_consulta TO rececionista;
GRANT EXECUTE ON PROCEDURE VetCare.sp_cancelar_consulta  TO rececionista;
GRANT EXECUTE ON PROCEDURE VetCare.sp_registar_pagamento TO rececionista;
GRANT EXECUTE ON FUNCTION  VetCare.fn_valor_consulta     TO rececionista;
GRANT EXECUTE ON FUNCTION  VetCare.fn_divida_cliente     TO rececionista;
GRANT EXECUTE ON FUNCTION  VetCare.fn_veterinario_livre  TO rececionista;

-
GRANT SELECT, INSERT ON VetCare.Medicamentos TO armazem;
GRANT UPDATE (nome, principio_ativo, forma, preco, stock_minimo_aceite)
   ON VetCare.Medicamentos TO armazem;
GRANT SELECT (id_receita, id_medicamento, quantidade, preco_unitario)
   ON VetCare.Prescricoes TO armazem;
GRANT SELECT ON VetCare.vw_stock_medicamentos      TO armazem;
GRANT SELECT ON VetCare.vw_medicamentos_receitados TO armazem;
GRANT EXECUTE ON PROCEDURE VetCare.sp_entrada_stock TO armazem;


CREATE USER 'admin_vetcare'@'localhost' IDENTIFIED BY 'Provisoria#Admin26'
  DEFAULT ROLE administrador PASSWORD EXPIRE FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;

CREATE USER 'direcao_samuel'@'localhost' IDENTIFIED BY 'Provisoria#Samuel26'
  DEFAULT ROLE direcao PASSWORD EXPIRE FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;

CREATE USER
  'vet_ana'@'localhost'    IDENTIFIED BY 'Provisoria#Ana26',
  'vet_bruno'@'localhost'  IDENTIFIED BY 'Provisoria#Bruno26',
  'vet_carla'@'localhost'  IDENTIFIED BY 'Provisoria#Carla26',
  'vet_duarte'@'localhost' IDENTIFIED BY 'Provisoria#Duarte26'
  DEFAULT ROLE veterinario PASSWORD EXPIRE FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;

CREATE USER
  'rececao_eva'@'localhost'      IDENTIFIED BY 'Provisoria#Eva26',
  'rececao_filipe'@'localhost'   IDENTIFIED BY 'Provisoria#Filipe26',
  'rececao_gabriela'@'localhost' IDENTIFIED BY 'Provisoria#Gabriela26'
  DEFAULT ROLE rececionista PASSWORD EXPIRE FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;

CREATE USER 'armazem_hugo'@'localhost' IDENTIFIED BY 'Provisoria#Hugo26'
  DEFAULT ROLE armazem PASSWORD EXPIRE FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;


SELECT to_user AS utilizador, from_user AS papel
  FROM mysql.role_edges
 WHERE from_user IN ('administrador', 'direcao', 'veterinario', 'rececionista', 'armazem')
 ORDER BY papel, utilizador;
