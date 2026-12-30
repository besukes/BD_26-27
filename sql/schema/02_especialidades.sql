-- VetCare — Especialidades
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD08: especialidade com código, designação e preço (o preço da consulta
-- depende apenas da especialidade do veterinário).
CREATE TABLE IF NOT EXISTS Especialidades (
  id_especialidade  INT           NOT NULL AUTO_INCREMENT,
  designacao        ENUM('geral', 'dermatologia', 'ortopedia')   NOT NULL,
  preco             DECIMAL(8,2)  NOT NULL,
  PRIMARY KEY (id_especialidade),
  UNIQUE KEY uq_especialidade_designacao (designacao),
  CONSTRAINT ck_especialidade_preco CHECK (preco > 0)
) ENGINE = InnoDB;
