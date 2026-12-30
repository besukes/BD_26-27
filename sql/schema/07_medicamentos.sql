-- VetCare — Medicamentos
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD15: medicamento. Stock nunca negativo, preços > 0 (RC09).
CREATE TABLE IF NOT EXISTS Medicamentos (
  id_medicamento      INT           NOT NULL AUTO_INCREMENT,
  nome_comercial      VARCHAR(60)   NOT NULL,
  principio_ativo     VARCHAR(60)   NOT NULL,
  forma_farmaceutica  VARCHAR(30)   NOT NULL,
  preco_atual         DECIMAL(8,2)  NOT NULL,
  stock               INT           NOT NULL DEFAULT 0,
  stock_minimo        INT           NOT NULL DEFAULT 0,
  PRIMARY KEY (id_medicamento),
  CONSTRAINT ck_med_preco CHECK (preco_atual > 0),
  CONSTRAINT ck_med_stock CHECK (stock >= 0),
  CONSTRAINT ck_med_stock_min CHECK (stock_minimo >= 0)
) ENGINE = InnoDB;
