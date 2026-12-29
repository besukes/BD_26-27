-- VetCare — Registo de auditoria
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RC17: registo de auditoria (cancelamentos, pagamentos e movimentos de stock).
-- Preenchido pelos gatilhos de sql/gatilhos/gatilhos.sql.
CREATE TABLE IF NOT EXISTS Auditorias (
  id_auditoria  INT           NOT NULL AUTO_INCREMENT,
  tabela        VARCHAR(45)   NOT NULL,
  id_registo    INT           NOT NULL,
  operacao      VARCHAR(30)   NOT NULL,   -- 'cancelamento', 'pagamento', 'stock'...
  detalhe       VARCHAR(300)  NULL,
  utilizador    VARCHAR(100)  NOT NULL,
  data_hora     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_auditoria)
) ENGINE = InnoDB;
