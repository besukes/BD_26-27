-- VetCare — Animais
-- Parte do esquema físico (5.1). Correr através de run_all.sql.

USE VetCare;

-- RD04/RD05: animal pertence a um e um só cliente.
-- Raça, data de nascimento e microchip são opcionais; microchip é chave candidata.
CREATE TABLE IF NOT EXISTS Animal (
  id_animal        INT          NOT NULL AUTO_INCREMENT,
  nome             VARCHAR(45)  NOT NULL,
  especie          VARCHAR(30)  NOT NULL,
  raca             VARCHAR(45)  NULL,
  sexo             ENUM('M','F') NOT NULL,
  data_nascimento  DATE         NULL,
  microchip        CHAR(15)     NULL,
  estado           ENUM('ativo','inativo') NOT NULL DEFAULT 'ativo',
  id_cliente       INT          NOT NULL,
  PRIMARY KEY (id_animal),
  UNIQUE KEY uq_animal_microchip (microchip),
  CONSTRAINT fk_animal_cliente FOREIGN KEY (id_cliente)
    REFERENCES Cliente (id_cliente)
) ENGINE = InnoDB;
