-- VetCare — Clientes e respetivos telefones
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD01: cliente (dono). Email opcional. NIF é chave candidata (RC07).
CREATE TABLE IF NOT EXISTS Clientes (
  nif         CHAR(9)      NOT NULL,
  nome        VARCHAR(45)  NOT NULL,
  email       VARCHAR(100) NULL,
  rua         VARCHAR(50)  NOT NULL,
  cod_postal  CHAR(8)      NOT NULL,
  PRIMARY KEY (nif),
  CONSTRAINT ck_cliente_nif CHECK (nif REGEXP '^[0-9]{9}$'),
  CONSTRAINT fk_cliente_cp FOREIGN KEY (cod_postal)
    REFERENCES CodigosPostais (cod_postal) ON UPDATE CASCADE
) ENGINE = InnoDB;

-- RD02: atributo multivalor telefone (1,n).
CREATE TABLE IF NOT EXISTS Telefones_Clientes (
  nif_cliente   CHAR(9)       NOT NULL,
  telefone      VARCHAR(15)   NOT NULL,
  PRIMARY KEY (nif_cliente,telefone),
  CONSTRAINT fk_telcli_cliente FOREIGN KEY (nif_cliente)
    REFERENCES Clientes (nif) ON DELETE CASCADE
) ENGINE = InnoDB;
