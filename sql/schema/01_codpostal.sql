-- VetCare — Códigos postais
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD03: cada código postal corresponde a uma única localidade.
CREATE TABLE IF NOT EXISTS CodigosPostais (
  cod_postal  CHAR(8)      NOT NULL,                -- formato 0000-000
  localidade  VARCHAR(50)  NOT NULL,
  PRIMARY KEY (cod_postal),
  CONSTRAINT ck_cp_formato CHECK (cod_postal REGEXP '^[0-9]{4}-[0-9]{3}$')
) ENGINE = InnoDB;
