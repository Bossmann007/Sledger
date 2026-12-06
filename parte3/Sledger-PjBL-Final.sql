-- Sledger - PjBL completo (Partes 1, 2 e 3). MySQL 8+, executar como root, do início ao fim.
-- Schema: sledger. Ordem: DDL, melhorias, carga, consultas, alterações, consultas do professor,
-- validação e Parte 3. Roda do início ao fim sem parar: a falha proposital da seção 9.2 (ERROR 1644)
-- é capturada pela procedure sp_teste_falha, que mostra o erro e deixa o script seguir.
-- Testado no MySQL Community 26.10 (compatível com MySQL 8.0/8.4) e no MySQL Workbench 8.0.47.
-- ATENÇÃO, efeitos fora do schema: recria os usuários analista, operador, compliance, auditor e dba
-- (@localhost) e os papéis r_*, e grava binlog_expire_logs_seconds com SET PERSIST (seção 10.2).
-- Em macOS/Windows (lower_case_table_names 1 ou 2) o DROP SCHEMA `sledger` também apaga um schema `Sledger`.
SET SQL_SAFE_UPDATES = 0; -- os UPDATE/DELETE filtram por colunas que não são chave (modo seguro do Workbench)

-- ===== PARTE 1: DDL =====

-- DDL da Parte 1 (forward engineering do MySQL Workbench), sem alterações de modelo.
-- As mudanças da Parte 2 vêm logo depois, no bloco MELHORIAS (M1-M7).
-- ATENÇÃO: recria o schema do zero (reexecução limpa).
DROP SCHEMA IF EXISTS `sledger`;


SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

CREATE SCHEMA IF NOT EXISTS `sledger` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `sledger`;


-- -----------------------------------------------------
-- Table `RedeBlockchain`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `RedeBlockchain` (
  `id_rede`             INT NOT NULL AUTO_INCREMENT,
  `nome`                VARCHAR(50)  NOT NULL,
  `protocolo`           VARCHAR(30)  NOT NULL,
  `confirmacoes_padrao` INT NOT NULL DEFAULT 6,
  PRIMARY KEY (`id_rede`),
  UNIQUE INDEX `uk_rede_nome` (`nome` ASC) VISIBLE)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Ativo`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Ativo` (
  `id_ativo`       INT NOT NULL AUTO_INCREMENT,
  `simbolo`        VARCHAR(10) NOT NULL,
  `nome`           VARCHAR(80) NOT NULL,
  `casas_decimais` INT NOT NULL,
  `id_rede`        INT NOT NULL,
  PRIMARY KEY (`id_ativo`),
  UNIQUE INDEX `uk_ativo_rede_simbolo` (`id_rede` ASC, `simbolo` ASC) VISIBLE,
  INDEX `fk_ativo_rede_idx` (`id_rede` ASC) VISIBLE,
  CONSTRAINT `fk_ativo_rede`
    FOREIGN KEY (`id_rede`)
    REFERENCES `RedeBlockchain` (`id_rede`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Cliente`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Cliente` (
  `id_cliente`    INT NOT NULL AUTO_INCREMENT,
  `documento`     VARCHAR(14)  NOT NULL,
  `nome`          VARCHAR(120) NOT NULL,
  `email`         VARCHAR(120) NOT NULL,
  `status`        ENUM('ATIVO', 'SUSPENSO', 'ENCERRADO') NOT NULL DEFAULT 'ATIVO',
  `cadastrado_em` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_cliente`),
  UNIQUE INDEX `uk_cliente_documento` (`documento` ASC) VISIBLE)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Conta`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Conta` (
  `id_conta`   INT NOT NULL AUTO_INCREMENT,
  `id_cliente` INT NULL,
  `id_ativo`   INT NOT NULL,
  `tipo`       ENUM('CLIENTE', 'HOT', 'COLD', 'RESERVA') NOT NULL,
  `status`     ENUM('ATIVA', 'BLOQUEADA', 'ENCERRADA') NOT NULL DEFAULT 'ATIVA',
  PRIMARY KEY (`id_conta`),
  INDEX `fk_conta_cliente_idx` (`id_cliente` ASC) VISIBLE,
  INDEX `fk_conta_ativo_idx` (`id_ativo` ASC) VISIBLE,
  CONSTRAINT `fk_conta_cliente`
    FOREIGN KEY (`id_cliente`)
    REFERENCES `Cliente` (`id_cliente`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_conta_ativo`
    FOREIGN KEY (`id_ativo`)
    REFERENCES `Ativo` (`id_ativo`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `chk_conta_titular` CHECK (
    (`tipo` = 'CLIENTE' AND `id_cliente` IS NOT NULL)
    OR (`tipo` IN ('HOT', 'COLD', 'RESERVA') AND `id_cliente` IS NULL)
  ))
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `EnderecoCarteira`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `EnderecoCarteira` (
  `id_endereco` INT NOT NULL AUTO_INCREMENT,
  `id_conta`    INT NOT NULL,
  `endereco`    VARCHAR(100) NOT NULL,
  `tipo`        ENUM('DEPOSITO', 'SAQUE') NOT NULL DEFAULT 'DEPOSITO',
  PRIMARY KEY (`id_endereco`),
  UNIQUE INDEX `uk_endereco` (`endereco` ASC) VISIBLE,
  INDEX `fk_endereco_conta_idx` (`id_conta` ASC) VISIBLE,
  CONSTRAINT `fk_endereco_conta`
    FOREIGN KEY (`id_conta`)
    REFERENCES `Conta` (`id_conta`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Transacao`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Transacao` (
  `id_transacao`       INT NOT NULL AUTO_INCREMENT,
  `ocorrida_em`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `descricao`          VARCHAR(255) NOT NULL,
  `referencia_externa` VARCHAR(128) NULL,
  `status`             ENUM('CONFIRMADA', 'ESTORNADA') NOT NULL DEFAULT 'CONFIRMADA',
  PRIMARY KEY (`id_transacao`))
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Lancamento`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Lancamento` (
  `id_lancamento` INT NOT NULL AUTO_INCREMENT,
  `id_transacao`  INT NOT NULL,
  `id_conta`      INT NOT NULL,
  `tipo`          ENUM('DEBITO', 'CREDITO') NOT NULL,
  `valor`         DECIMAL(20,8) NOT NULL,
  PRIMARY KEY (`id_lancamento`),
  INDEX `fk_lancamento_transacao_idx` (`id_transacao` ASC) VISIBLE,
  INDEX `fk_lancamento_conta_idx` (`id_conta` ASC) VISIBLE,
  CONSTRAINT `fk_lancamento_transacao`
    FOREIGN KEY (`id_transacao`)
    REFERENCES `Transacao` (`id_transacao`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_lancamento_conta`
    FOREIGN KEY (`id_conta`)
    REFERENCES `Conta` (`id_conta`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `chk_lancamento_valor_positivo` CHECK (`valor` > 0))
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Movimentacao`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Movimentacao` (
  `id_movimentacao` INT NOT NULL AUTO_INCREMENT,
  `id_cliente`      INT NOT NULL,
  `id_ativo`        INT NOT NULL,
  `id_conta`        INT NOT NULL,
  `id_transacao`    INT NULL,
  `valor`           DECIMAL(20,8) NOT NULL,
  `solicitada_em`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `status`          ENUM('PENDENTE', 'CONFIRMADA', 'CANCELADA', 'FALHA') NOT NULL DEFAULT 'PENDENTE',
  `tipo_mov`        ENUM('DEPOSITO', 'SAQUE') NOT NULL,
  PRIMARY KEY (`id_movimentacao`),
  INDEX `fk_mov_cliente_idx` (`id_cliente` ASC) VISIBLE,
  INDEX `fk_mov_ativo_idx` (`id_ativo` ASC) VISIBLE,
  INDEX `fk_mov_conta_idx` (`id_conta` ASC) VISIBLE,
  INDEX `fk_mov_transacao_idx` (`id_transacao` ASC) VISIBLE,
  CONSTRAINT `fk_mov_cliente`
    FOREIGN KEY (`id_cliente`)
    REFERENCES `Cliente` (`id_cliente`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_mov_ativo`
    FOREIGN KEY (`id_ativo`)
    REFERENCES `Ativo` (`id_ativo`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_mov_conta`
    FOREIGN KEY (`id_conta`)
    REFERENCES `Conta` (`id_conta`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_mov_transacao`
    FOREIGN KEY (`id_transacao`)
    REFERENCES `Transacao` (`id_transacao`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `chk_mov_valor_positivo` CHECK (`valor` > 0))
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Deposito`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Deposito` (
  `id_movimentacao`      INT NOT NULL,
  `tx_hash_rede`         VARCHAR(128) NOT NULL,
  `confirmacoes_minimas` INT NOT NULL,
  `confirmacoes_atuais`  INT NOT NULL DEFAULT 0,
  `endereco_origem`      VARCHAR(100) NULL,
  PRIMARY KEY (`id_movimentacao`),
  UNIQUE INDEX `uk_deposito_tx` (`tx_hash_rede` ASC) VISIBLE,
  CONSTRAINT `fk_deposito_mov`
    FOREIGN KEY (`id_movimentacao`)
    REFERENCES `Movimentacao` (`id_movimentacao`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `Saque`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `Saque` (
  `id_movimentacao`  INT NOT NULL,
  `endereco_destino` VARCHAR(100) NOT NULL,
  `status_aprovacao` ENUM('PENDENTE', 'APROVADO', 'REJEITADO') NOT NULL DEFAULT 'PENDENTE',
  `aprovado_em`      DATETIME NULL,
  PRIMARY KEY (`id_movimentacao`),
  CONSTRAINT `fk_saque_mov`
    FOREIGN KEY (`id_movimentacao`)
    REFERENCES `Movimentacao` (`id_movimentacao`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `ReservaSaldo`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `ReservaSaldo` (
  `id_reserva`       INT NOT NULL AUTO_INCREMENT,
  `id_saque`         INT NOT NULL,
  `id_conta`         INT NOT NULL,
  `valor`            DECIMAL(20,8) NOT NULL,
  `criada_em`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `liberada_em`      DATETIME NULL,
  `motivo_liberacao` ENUM('CONFIRMADA', 'FALHA', 'REJEITADA', 'TIMEOUT') NULL,
  PRIMARY KEY (`id_reserva`),
  INDEX `fk_reserva_saque_idx` (`id_saque` ASC) VISIBLE,
  INDEX `fk_reserva_conta_idx` (`id_conta` ASC) VISIBLE,
  CONSTRAINT `fk_reserva_saque`
    FOREIGN KEY (`id_saque`)
    REFERENCES `Saque` (`id_movimentacao`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_reserva_conta`
    FOREIGN KEY (`id_conta`)
    REFERENCES `Conta` (`id_conta`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `chk_reserva_valor` CHECK (`valor` > 0))
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `SnapshotReserva`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `SnapshotReserva` (
  `id_snapshot`           INT NOT NULL AUTO_INCREMENT,
  `capturado_em`          DATETIME NOT NULL,
  `total_devido_clientes` DECIMAL(20,8) NOT NULL,
  `total_on_chain`        DECIMAL(20,8) NOT NULL,
  `merkle_root`           VARCHAR(128) NOT NULL,
  `status`                ENUM('RASCUNHO', 'PUBLICADO') NOT NULL DEFAULT 'RASCUNHO',
  PRIMARY KEY (`id_snapshot`),
  UNIQUE INDEX `uk_snapshot_capturado` (`capturado_em` ASC) VISIBLE)
ENGINE = InnoDB;

-- -----------------------------------------------------
-- Table `FolhaProva`
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `FolhaProva` (
  `id_folha`     INT NOT NULL AUTO_INCREMENT,
  `id_snapshot`  INT NOT NULL,
  `id_cliente`   INT NOT NULL,
  `saldo_devido` DECIMAL(20,8) NOT NULL,
  `hash_folha`   VARCHAR(128) NOT NULL,
  PRIMARY KEY (`id_folha`),
  UNIQUE INDEX `uk_folha_snapshot_cliente` (`id_snapshot` ASC, `id_cliente` ASC) VISIBLE,
  INDEX `fk_folha_snapshot_idx` (`id_snapshot` ASC) VISIBLE,
  INDEX `fk_folha_cliente_idx` (`id_cliente` ASC) VISIBLE,
  CONSTRAINT `fk_folha_snapshot`
    FOREIGN KEY (`id_snapshot`)
    REFERENCES `SnapshotReserva` (`id_snapshot`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION,
  CONSTRAINT `fk_folha_cliente`
    FOREIGN KEY (`id_cliente`)
    REFERENCES `Cliente` (`id_cliente`)
    ON DELETE NO ACTION
    ON UPDATE NO ACTION)
ENGINE = InnoDB;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;


-- ===== PARTE 2: MELHORIAS (M1-M7) =====

-- Melhorias da Parte 2 sobre o modelo da Parte 1.
-- Executado uma única vez, logo após o DDL e antes da carga.
-- Cada bloco corresponde a um item da seção "Ajustes e melhorias" do relatório.
USE `sledger`;

-- M1 | Snapshot por ativo.
-- Na Parte 1 o SnapshotReserva tinha um único total devido/on-chain, o que obrigaria
-- somar BTC com ETH (unidades diferentes). Agora cada snapshot pertence a um ativo,
-- e a unicidade passa a ser (ativo, instante de captura).
ALTER TABLE `SnapshotReserva`
  ADD COLUMN `id_ativo` INT NOT NULL AFTER `id_snapshot`,
  DROP INDEX `uk_snapshot_capturado`,
  ADD UNIQUE INDEX `uk_snapshot_ativo_capturado` (`id_ativo`, `capturado_em`),
  ADD CONSTRAINT `fk_snapshot_ativo`
    FOREIGN KEY (`id_ativo`) REFERENCES `Ativo` (`id_ativo`)
    ON DELETE NO ACTION ON UPDATE NO ACTION,
  ADD CONSTRAINT `chk_snapshot_totais` CHECK (`total_devido_clientes` >= 0 AND `total_on_chain` >= 0);

-- M2 | Uma única conta CLIENTE por par (cliente, ativo).
-- Evita dividir o direito do cliente em duas contas do mesmo ativo. HOT/COLD têm
-- id_cliente NULL e o MySQL admite vários NULL em índice UNIQUE.
ALTER TABLE `Conta`
  ADD UNIQUE INDEX `uk_conta_cliente_ativo` (`id_cliente`, `id_ativo`);

-- M3 | Cotação de referência em USD por ativo.
-- Necessária para consolidar posições de ativos diferentes (saldo total em USD,
-- dashboard de custódia). Guardamos apenas a cotação vigente e quando foi atualizada;
-- histórico de preços fica fora do escopo (seria uma tabela CotacaoAtivo).
ALTER TABLE `Ativo`
  ADD COLUMN `preco_usd` DECIMAL(20,8) NOT NULL DEFAULT 0 AFTER `id_rede`,
  ADD COLUMN `preco_atualizado_em` DATETIME NULL AFTER `preco_usd`,
  ADD CONSTRAINT `chk_ativo_preco` CHECK (`preco_usd` >= 0 AND `casas_decimais` BETWEEN 0 AND 30);

-- M4 | Rastreabilidade do saque.
-- motivo_rejeicao registra por que um saque não foi concluído (saldo insuficiente,
-- aprovação negada, falha de rede ou timeout); antes isso só podia ser inferido.
-- tx_hash_rede guarda o hash da transação transmitida, simétrico ao Depósito, e
-- permite conciliar saídas com a blockchain mesmo antes da confirmação.
ALTER TABLE `Saque`
  ADD COLUMN `motivo_rejeicao` ENUM('SALDO_INSUFICIENTE', 'APROVACAO_NEGADA', 'FALHA_REDE', 'TIMEOUT') NULL AFTER `aprovado_em`,
  ADD COLUMN `tx_hash_rede` VARCHAR(128) NULL AFTER `motivo_rejeicao`,
  ADD UNIQUE INDEX `uk_saque_tx` (`tx_hash_rede`),
  ADD CONSTRAINT `chk_saque_aprovacao` CHECK ((`status_aprovacao` = 'APROVADO') = (`aprovado_em` IS NOT NULL)),
  ADD CONSTRAINT `chk_saque_motivo` CHECK (`status_aprovacao` <> 'REJEITADO' OR `motivo_rejeicao` IS NOT NULL);

-- M5 | Regras de coerência que antes ficavam só no texto.
ALTER TABLE `Deposito`
  ADD CONSTRAINT `chk_deposito_confirmacoes` CHECK (`confirmacoes_atuais` >= 0 AND `confirmacoes_minimas` >= 1);
ALTER TABLE `ReservaSaldo`
  ADD CONSTRAINT `chk_reserva_liberacao` CHECK ((`liberada_em` IS NULL) = (`motivo_liberacao` IS NULL));
ALTER TABLE `FolhaProva`
  ADD CONSTRAINT `chk_folha_saldo` CHECK (`saldo_devido` > 0);

-- M6 | Índices para as consultas do dia a dia (filas, extrato por período, reservas ativas).
ALTER TABLE `Movimentacao`
  ADD INDEX `idx_mov_tipo_status` (`tipo_mov`, `status`),
  ADD INDEX `idx_mov_cliente_data` (`id_cliente`, `solicitada_em`);
ALTER TABLE `ReservaSaldo`
  ADD INDEX `idx_reserva_conta_liberacao` (`id_conta`, `liberada_em`);
ALTER TABLE `Transacao`
  ADD INDEX `idx_transacao_ocorrida` (`ocorrida_em`);

-- M7 | View do saldo derivado.
-- O saldo continua NÃO armazenado (3FN: o saldo é derivado dos lançamentos); a view apenas centraliza a regra
-- "saldo contábil = créditos − débitos" e "disponível = contábil − reservas ativas",
-- para que todas as consultas usem a mesma definição.
CREATE OR REPLACE VIEW `vw_saldo_conta` AS
SELECT co.id_conta, co.id_cliente, co.id_ativo, co.tipo AS tipo_conta,
       COALESCE(l.saldo, 0)                      AS saldo_contabil,
       COALESCE(r.reservado, 0)                  AS reserva_ativa,
       COALESCE(l.saldo, 0) - COALESCE(r.reservado, 0) AS saldo_disponivel,
       l.ultimo_lancamento
FROM Conta co
LEFT JOIN (
  SELECT lc.id_conta,
         SUM(CASE WHEN lc.tipo = 'CREDITO' THEN lc.valor ELSE -lc.valor END) AS saldo,
         MAX(t.ocorrida_em) AS ultimo_lancamento
  FROM Lancamento lc
  JOIN Transacao t ON t.id_transacao = lc.id_transacao
  GROUP BY lc.id_conta
) l ON l.id_conta = co.id_conta
LEFT JOIN (
  SELECT id_conta, SUM(valor) AS reservado
  FROM ReservaSaldo WHERE liberada_em IS NULL
  GROUP BY id_conta
) r ON r.id_conta = co.id_conta;


-- ===== PARTE 2: CARGA =====

-- Carga simulada do Sledger (gerada por script Python com semente fixa).
-- Executada logo depois do DDL e das melhorias.
USE `sledger`;

INSERT INTO `RedeBlockchain` (`id_rede`, `nome`, `protocolo`, `confirmacoes_padrao`) VALUES
  (1, 'Bitcoin', 'UTXO / Proof of Work', 3),
  (2, 'Ethereum', 'EVM / Proof of Stake', 12),
  (3, 'Solana', 'Proof of History + PoS', 32),
  (4, 'Tron', 'TVM / Delegated PoS', 20),
  (5, 'Polygon PoS', 'EVM / Proof of Stake', 128),
  (6, 'BNB Smart Chain', 'EVM / Proof of Staked Auth.', 15),
  (7, 'Avalanche C-Chain', 'EVM / Snowman', 1),
  (8, 'Arbitrum One', 'EVM / Optimistic Rollup', 20),
  (9, 'OP Mainnet', 'EVM / Optimistic Rollup', 20),
  (10, 'Base', 'EVM / Optimistic Rollup', 20),
  (11, 'Litecoin', 'UTXO / Proof of Work', 6),
  (12, 'Dogecoin', 'UTXO / Proof of Work', 40),
  (13, 'Cardano', 'eUTXO / Ouroboros PoS', 15),
  (14, 'Polkadot', 'Nominated Proof of Stake', 2),
  (15, 'XRP Ledger', 'XRP Ledger Consensus', 1),
  (16, 'Stellar', 'Stellar Consensus Protocol', 1),
  (17, 'Cosmos Hub', 'Tendermint / CometBFT', 1),
  (18, 'NEAR Protocol', 'Nightshade PoS', 3),
  (19, 'Algorand', 'Pure Proof of Stake', 1),
  (20, 'Tezos', 'Liquid Proof of Stake', 2),
  (21, 'Ethereum Sepolia (testnet)', 'EVM / Proof of Stake', 12);

INSERT INTO `Ativo` (`id_ativo`, `simbolo`, `nome`, `casas_decimais`, `id_rede`, `preco_usd`, `preco_atualizado_em`) VALUES
  (1, 'BTC', 'Bitcoin', 8, 1, 98450.00, '2026-10-12 18:00:00'),
  (2, 'ETH', 'Ether', 18, 2, 3412.50, '2026-10-12 18:00:00'),
  (3, 'SOL', 'Solana', 9, 3, 162.30, '2026-10-12 18:00:00'),
  (4, 'USDT', 'Tether USD (TRC-20)', 6, 4, 1.0002, '2026-10-12 18:00:00'),
  (5, 'POL', 'Polygon Ecosystem Token', 18, 5, 0.4510, '2026-10-12 18:00:00'),
  (6, 'BNB', 'BNB', 18, 6, 604.80, '2026-10-12 18:00:00'),
  (7, 'AVAX', 'Avalanche', 18, 7, 31.20, '2026-10-12 18:00:00'),
  (8, 'ARB', 'Arbitrum', 18, 8, 0.8120, '2026-10-12 18:00:00'),
  (9, 'OP', 'Optimism', 18, 9, 1.7340, '2026-10-12 18:00:00'),
  (10, 'USDC', 'USD Coin (Base)', 6, 10, 0.9998, '2026-10-12 18:00:00'),
  (11, 'LTC', 'Litecoin', 8, 11, 86.40, '2026-10-12 18:00:00'),
  (12, 'DOGE', 'Dogecoin', 8, 12, 0.1532, '2026-10-12 18:00:00'),
  (13, 'ADA', 'Cardano', 6, 13, 0.6120, '2026-10-12 18:00:00'),
  (14, 'DOT', 'Polkadot', 10, 14, 6.4800, '2026-10-12 18:00:00'),
  (15, 'XRP', 'XRP', 6, 15, 0.5530, '2026-10-12 18:00:00'),
  (16, 'XLM', 'Stellar Lumens', 7, 16, 0.1140, '2026-10-12 18:00:00'),
  (17, 'ATOM', 'Cosmos', 6, 17, 7.5200, '2026-10-12 18:00:00'),
  (18, 'NEAR', 'NEAR', 24, 18, 4.8100, '2026-10-12 18:00:00'),
  (19, 'ALGO', 'Algorand', 6, 19, 0.1810, '2026-10-12 18:00:00'),
  (20, 'XTZ', 'Tezos', 6, 20, 0.8530, '2026-10-12 18:00:00');

INSERT INTO `Cliente` (`id_cliente`, `documento`, `nome`, `email`, `status`, `cadastrado_em`) VALUES
  (1, '15881399803', 'Ana Beatriz Moreira', 'ana.moreira@example.com', 'ATIVO', '2026-08-21 18:03:06'),
  (2, '98797309176', 'Bruno Carvalho Lima', 'bruno.lima@example.com', 'ATIVO', '2026-08-06 17:01:02'),
  (3, '41707536406', 'Camila Ferreira Santos', 'camila.santos@example.com', 'ATIVO', '2026-08-18 05:03:02'),
  (4, '56815188418', 'Diego Almeida Rocha', 'diego.rocha@example.com', 'ATIVO', '2026-08-15 07:04:49'),
  (5, '72940557691', 'Eduarda Nogueira Pires', 'eduarda.pires@example.com', 'ATIVO', '2026-08-05 17:39:17'),
  (6, '69871689705', 'Felipe Barbosa Teixeira', 'felipe.teixeira@example.com', 'ATIVO', '2026-08-20 15:52:35'),
  (7, '84697880943', 'Gabriela Martins Costa', 'gabriela.costa@example.com', 'ATIVO', '2026-08-12 05:35:25'),
  (8, '20819672785', 'Henrique Souza Ribeiro', 'henrique.ribeiro@example.com', 'ATIVO', '2026-08-12 10:43:10'),
  (9, '17784864876', 'Isabela Cardoso Mendes', 'isabela.mendes@example.com', 'ATIVO', '2026-08-25 16:45:19'),
  (10, '76634400210', 'João Pedro Azevedo', 'joao.azevedo@example.com', 'ATIVO', '2026-08-23 13:52:25'),
  (11, '87534778719', 'Larissa Gomes Duarte', 'larissa.duarte@example.com', 'ATIVO', '2026-08-22 09:54:50'),
  (12, '80457178400', 'Marcelo Vieira Campos', 'marcelo.campos@example.com', 'ATIVO', '2026-08-23 07:41:27'),
  (13, '26714751362', 'Natália Ramos Freitas', 'natalia.freitas@example.com', 'ATIVO', '2026-08-21 07:12:42'),
  (14, '27010798109', 'Otávio Pereira Lopes', 'otavio.lopes@example.com', 'ATIVO', '2026-08-10 23:36:32'),
  (15, '31908452048', 'Paula Cristina Araújo', 'paula.araujo@example.com', 'ATIVO', '2026-08-16 13:11:14'),
  (16, '99728379000118', 'Vértice Capital Gestora de Recursos Ltda', 'contato@verticecapital.example.com', 'ATIVO', '2026-08-07 16:52:40'),
  (17, '98416229000106', 'Araucária Tesouraria Digital S.A.', 'tesouraria@araucaria.example.com', 'ATIVO', '2026-08-16 04:31:15'),
  (18, '86628360000158', 'Nimbus Pagamentos Ltda', 'financeiro@nimbuspag.example.com', 'SUSPENSO', '2026-08-06 11:39:18'),
  (19, '61055008000140', 'Litoral Trading de Ativos Ltda', 'operacoes@litoraltrading.example.com', 'ATIVO', '2026-08-24 10:36:31'),
  (20, '54751779000106', 'Pinhão Ventures Participações S.A.', 'backoffice@pinhaoventures.example.com', 'ATIVO', '2026-08-09 14:55:08');

INSERT INTO `Conta` (`id_conta`, `id_cliente`, `id_ativo`, `tipo`, `status`) VALUES
  (1, NULL, 1, 'HOT', 'ATIVA'),
  (2, NULL, 2, 'HOT', 'ATIVA'),
  (3, NULL, 3, 'HOT', 'ATIVA'),
  (4, NULL, 4, 'HOT', 'ATIVA'),
  (5, NULL, 5, 'HOT', 'ATIVA'),
  (6, NULL, 6, 'HOT', 'ATIVA'),
  (7, NULL, 7, 'HOT', 'ATIVA'),
  (8, NULL, 8, 'HOT', 'ATIVA'),
  (9, NULL, 9, 'HOT', 'ATIVA'),
  (10, NULL, 10, 'HOT', 'ATIVA'),
  (11, NULL, 11, 'HOT', 'ATIVA'),
  (12, NULL, 12, 'HOT', 'ATIVA'),
  (13, NULL, 13, 'HOT', 'ATIVA'),
  (14, NULL, 14, 'HOT', 'ATIVA'),
  (15, NULL, 15, 'HOT', 'ATIVA'),
  (16, NULL, 16, 'HOT', 'ATIVA'),
  (17, NULL, 17, 'HOT', 'ATIVA'),
  (18, NULL, 18, 'HOT', 'ATIVA'),
  (19, NULL, 19, 'HOT', 'ATIVA'),
  (20, NULL, 20, 'HOT', 'ATIVA'),
  (21, NULL, 1, 'COLD', 'ATIVA'),
  (22, NULL, 2, 'COLD', 'ATIVA'),
  (23, NULL, 3, 'COLD', 'ATIVA'),
  (24, NULL, 4, 'COLD', 'ATIVA'),
  (25, NULL, 5, 'COLD', 'ATIVA'),
  (26, NULL, 6, 'COLD', 'ATIVA'),
  (27, NULL, 7, 'COLD', 'ATIVA'),
  (28, NULL, 8, 'COLD', 'ATIVA'),
  (29, NULL, 9, 'COLD', 'ATIVA'),
  (30, NULL, 10, 'COLD', 'ATIVA'),
  (31, NULL, 11, 'COLD', 'ATIVA'),
  (32, NULL, 12, 'COLD', 'ATIVA'),
  (33, NULL, 13, 'COLD', 'ATIVA'),
  (34, NULL, 14, 'COLD', 'ATIVA'),
  (35, NULL, 15, 'COLD', 'ATIVA'),
  (36, NULL, 16, 'COLD', 'ATIVA'),
  (37, NULL, 17, 'COLD', 'ATIVA'),
  (38, NULL, 18, 'COLD', 'ATIVA'),
  (39, NULL, 19, 'COLD', 'ATIVA'),
  (40, NULL, 20, 'COLD', 'ATIVA'),
  (41, 1, 1, 'CLIENTE', 'ATIVA'),
  (42, 1, 3, 'CLIENTE', 'ATIVA'),
  (43, 1, 14, 'CLIENTE', 'ATIVA'),
  (44, 2, 1, 'CLIENTE', 'ATIVA'),
  (45, 2, 2, 'CLIENTE', 'ATIVA'),
  (46, 2, 15, 'CLIENTE', 'ATIVA'),
  (47, 3, 3, 'CLIENTE', 'ATIVA'),
  (48, 3, 4, 'CLIENTE', 'ATIVA'),
  (49, 3, 16, 'CLIENTE', 'ATIVA'),
  (50, 4, 1, 'CLIENTE', 'ATIVA'),
  (51, 4, 2, 'CLIENTE', 'ATIVA'),
  (52, 4, 4, 'CLIENTE', 'ATIVA'),
  (53, 4, 17, 'CLIENTE', 'ATIVA'),
  (54, 5, 1, 'CLIENTE', 'ATIVA'),
  (55, 5, 5, 'CLIENTE', 'ATIVA'),
  (56, 5, 18, 'CLIENTE', 'ATIVA'),
  (57, 6, 1, 'CLIENTE', 'ATIVA'),
  (58, 6, 2, 'CLIENTE', 'ATIVA'),
  (59, 6, 3, 'CLIENTE', 'ATIVA'),
  (60, 6, 4, 'CLIENTE', 'ATIVA'),
  (61, 6, 6, 'CLIENTE', 'ATIVA'),
  (62, 6, 19, 'CLIENTE', 'ATIVA'),
  (63, 7, 7, 'CLIENTE', 'ATIVA'),
  (64, 7, 20, 'CLIENTE', 'ATIVA'),
  (65, 8, 1, 'CLIENTE', 'ATIVA'),
  (66, 8, 2, 'CLIENTE', 'ATIVA'),
  (67, 8, 8, 'CLIENTE', 'ATIVA'),
  (68, 9, 1, 'CLIENTE', 'ATIVA'),
  (69, 9, 2, 'CLIENTE', 'ATIVA'),
  (70, 9, 4, 'CLIENTE', 'ATIVA'),
  (71, 9, 9, 'CLIENTE', 'ATIVA'),
  (72, 10, 1, 'CLIENTE', 'ATIVA'),
  (73, 10, 2, 'CLIENTE', 'ATIVA'),
  (74, 10, 3, 'CLIENTE', 'ATIVA'),
  (75, 10, 10, 'CLIENTE', 'ATIVA'),
  (76, 11, 3, 'CLIENTE', 'ATIVA'),
  (77, 11, 4, 'CLIENTE', 'ATIVA'),
  (78, 11, 11, 'CLIENTE', 'ATIVA'),
  (79, 12, 1, 'CLIENTE', 'ATIVA'),
  (80, 12, 2, 'CLIENTE', 'ATIVA'),
  (81, 12, 4, 'CLIENTE', 'ATIVA'),
  (82, 12, 5, 'CLIENTE', 'ATIVA'),
  (83, 12, 12, 'CLIENTE', 'ATIVA'),
  (84, 13, 1, 'CLIENTE', 'ATIVA'),
  (85, 13, 6, 'CLIENTE', 'ATIVA'),
  (86, 13, 13, 'CLIENTE', 'ATIVA'),
  (87, 14, 1, 'CLIENTE', 'ATIVA'),
  (88, 14, 2, 'CLIENTE', 'ATIVA'),
  (89, 14, 7, 'CLIENTE', 'ATIVA'),
  (90, 14, 14, 'CLIENTE', 'ATIVA'),
  (91, 15, 4, 'CLIENTE', 'ATIVA'),
  (92, 15, 8, 'CLIENTE', 'ATIVA'),
  (93, 15, 15, 'CLIENTE', 'ATIVA'),
  (94, 16, 1, 'CLIENTE', 'ATIVA'),
  (95, 16, 2, 'CLIENTE', 'ATIVA'),
  (96, 16, 3, 'CLIENTE', 'ATIVA'),
  (97, 16, 4, 'CLIENTE', 'ATIVA'),
  (98, 16, 9, 'CLIENTE', 'ATIVA'),
  (99, 16, 16, 'CLIENTE', 'ATIVA'),
  (100, 17, 1, 'CLIENTE', 'ATIVA'),
  (101, 17, 2, 'CLIENTE', 'ATIVA'),
  (102, 17, 4, 'CLIENTE', 'ATIVA'),
  (103, 17, 10, 'CLIENTE', 'ATIVA'),
  (104, 17, 17, 'CLIENTE', 'ATIVA'),
  (105, 18, 1, 'CLIENTE', 'ATIVA'),
  (106, 18, 2, 'CLIENTE', 'ATIVA'),
  (107, 18, 4, 'CLIENTE', 'ATIVA'),
  (108, 18, 10, 'CLIENTE', 'ATIVA'),
  (109, 18, 11, 'CLIENTE', 'ATIVA'),
  (110, 18, 18, 'CLIENTE', 'ATIVA'),
  (111, 19, 2, 'CLIENTE', 'ATIVA'),
  (112, 19, 4, 'CLIENTE', 'ATIVA'),
  (113, 19, 10, 'CLIENTE', 'ATIVA'),
  (114, 19, 12, 'CLIENTE', 'ATIVA'),
  (115, 19, 19, 'CLIENTE', 'ATIVA'),
  (116, 20, 1, 'CLIENTE', 'ATIVA'),
  (117, 20, 2, 'CLIENTE', 'ATIVA'),
  (118, 20, 4, 'CLIENTE', 'ATIVA'),
  (119, 20, 10, 'CLIENTE', 'ATIVA'),
  (120, 20, 13, 'CLIENTE', 'ATIVA'),
  (121, 20, 20, 'CLIENTE', 'ATIVA');

INSERT INTO `EnderecoCarteira` (`id_endereco`, `id_conta`, `endereco`, `tipo`) VALUES
  (1, 1, 'bc1qafvpxg5t3ed34wey29f9cdskvu6smdqdjxzulx', 'DEPOSITO'),
  (2, 1, 'bc1qdnyw8k7fg06xpud2qcqf8kflk97j7vc74qd7nk', 'SAQUE'),
  (3, 21, 'bc1q5lncjj50uju047h2m87qnx3tnfxv8rjslq4v2l', 'DEPOSITO'),
  (4, 2, '0xa939da0a61353314b90d4bdcc7d7450c847008fd', 'DEPOSITO'),
  (5, 2, '0x8a42518aa107f174cb78a6bbeef965d4f0bd1529', 'SAQUE'),
  (6, 22, '0xb8430691cc5324ca89165999b4c60fdb505a4503', 'DEPOSITO'),
  (7, 3, 'Zjynir1vQ5QLEbAfgG97MY7xvo5RHgLi8PXY8caGvPku', 'DEPOSITO'),
  (8, 3, 'WeP65r6tYrLHqjFBMUZcNMzojwYSMCDtWFxmPqsPTvte', 'SAQUE'),
  (9, 23, 'REAVpdjp9UJNv8MJvxVHAbhJFNAcr8JKdWhSS2cnNkTN', 'DEPOSITO'),
  (10, 4, 'T7krYkwhvjqbaEUPiN4SoC1JcmH9NeigTv', 'DEPOSITO'),
  (11, 4, 'TrtXwyXN13qFh8jwJM2rEsWZJghQ6cmDbr', 'SAQUE'),
  (12, 24, 'T17ANFWEfkBnL6dTnakec972JT3CcoZFXj', 'DEPOSITO'),
  (13, 5, '0xaabaf8fa81f40fb8e6b8c961d29f2afaab5258c3', 'DEPOSITO'),
  (14, 5, '0x60e76d468f4abc644441189548b4e55154df097b', 'SAQUE'),
  (15, 25, '0x2ed4a41f013b8a0562dd6577f6b5ddeb69ef2663', 'DEPOSITO'),
  (16, 6, '0x2b5356d6d0489bc0fe8bf4347bec1a82eeb38912', 'DEPOSITO'),
  (17, 6, '0x12e3cef04a403c2580123a49f7ae7c7ad1f75e63', 'SAQUE'),
  (18, 26, '0xfcf0f6c1e497a8d0b53b625ec33dc0761858b285', 'DEPOSITO'),
  (19, 7, '0x163e1be16f1925286091f8257f1b7ce2710dc2e5', 'DEPOSITO'),
  (20, 7, '0x5756ac85e20b247f4a5f340c2fdab20873c79590', 'SAQUE'),
  (21, 27, '0x0a5e37f5f324094d80e94c0e337ae2c8ee98edf9', 'DEPOSITO'),
  (22, 8, '0xa530669c7a537c4ac69c8be7591695d4ecf191a9', 'DEPOSITO'),
  (23, 8, '0xd79bbc70ddcb7cb03765fcf5d6b02336c3eb3d7a', 'SAQUE'),
  (24, 28, '0x9032a4ed336fa532b74ee3d420ed2ef1efb31d5d', 'DEPOSITO'),
  (25, 9, '0x287d3b50498d37b2d28ad975d818e9d86e5b9893', 'DEPOSITO'),
  (26, 9, '0x706aa3acdec3bdeacb0bcb8f0bde10913ad8c980', 'SAQUE'),
  (27, 29, '0x6612751be31943d73232c14e09dbe61d9485c12e', 'DEPOSITO'),
  (28, 10, '0xdfe40934d68e46a59036ec2bc20b2876a829327e', 'DEPOSITO'),
  (29, 10, '0xb454683c8fb665bf2491b78f1948ec36938d2fa9', 'SAQUE'),
  (30, 30, '0x94129d26600a60a38fda71bffd1ab68bc20de11f', 'DEPOSITO'),
  (31, 11, 'ltc1qayt8q8j8hvgfkfx083yqdt9emdmvlvvve6tsrf', 'DEPOSITO'),
  (32, 11, 'ltc1qzjnhp6ekd6xdggmuxx3kl63kxp5svnu68k849h', 'SAQUE'),
  (33, 31, 'ltc1qnngjk0lckykx59kkt0dt6rt005423n922z427w', 'DEPOSITO'),
  (34, 12, 'Dr4DqtfAYDF3QV3D3LaZXVmamr7zTnSw5z', 'DEPOSITO'),
  (35, 12, 'D7LSGP661C2GZG34wL1hE11LBRDqV6yUY7', 'SAQUE'),
  (36, 32, 'DNPCueG36y9TV3Zn6sArfxtVX2xNsYfoCe', 'DEPOSITO'),
  (37, 13, 'addr1qcf5eez49z7u8r897lz2typnjn4vtgp7tzuanxej69k8xcsjgutac', 'DEPOSITO'),
  (38, 13, 'addr1q2d09maa2l9tcgx2r3s48w0m8n8x47ggapdsrvey9xt397t7d7eqt', 'SAQUE'),
  (39, 33, 'addr1q4x32c9fttpfjg9zltnn35er844vez5y58ckghr5upr3u27njf7s5', 'DEPOSITO'),
  (40, 14, '13Dh2ACP1B7PvB1Qn86Jbz9fiHu8tZEK8d2xa9tEZSph5uFQ', 'DEPOSITO'),
  (41, 14, '1t9o8zo9CCEmttayjmREYszsbWYS3Kn1QLBKvRamMKkAH9qV', 'SAQUE'),
  (42, 34, '1UJvz5hnBgtzwhyYLHohVSS3JvpW6FgFSo4jQN2KdSQW1dT4', 'DEPOSITO'),
  (43, 15, 'rNUHmFFEZWswkfBRbwXW71gqfSKHKSvfLt', 'DEPOSITO'),
  (44, 15, 'ru3yGWC2MTbGuw9uTRk1XNRZeRP6ToLb4Y', 'SAQUE'),
  (45, 35, 'rcaC3jyGdUBtC3ehbyVTdNGongY6812rda', 'DEPOSITO'),
  (46, 16, 'G72BBLIKA7BF3JQTL7JDYJRRNE54R3YRNKNH3644KFSFXNST4Z4IWLEC', 'DEPOSITO'),
  (47, 16, 'GNNKEI3Z2KK5FOMHLR7FXBIXJLD7SKVYU7M6G7ZNSUJ3C3QUAEESXS2C', 'SAQUE'),
  (48, 36, 'G3XSVCB5RUHSHAHNPEX3CQBM5EV2EAEDHVSQTYEXGW7WPIEDKWSCKEDS', 'DEPOSITO'),
  (49, 17, 'cosmos1ph5mdgzgfswn7unlakxmj0pk3srrqv9ndknv5u', 'DEPOSITO'),
  (50, 17, 'cosmos1fj2qt6frzr2ulcus8mfh5x6kg2zkxwwset50mk', 'SAQUE'),
  (51, 37, 'cosmos15v5gj3vnvg7kerkt84wqsw8zakstl5ca0dkp9p', 'DEPOSITO'),
  (52, 18, '05bee2fcf8c3febafadd0bb96df1fa62c589e2fe86d8164022e5416aea1a1ffe', 'DEPOSITO'),
  (53, 18, 'a9bf203c5664e2f8a386a33a6fe6ccf9f29e647258b4ff375e880971d8559639', 'SAQUE'),
  (54, 38, '66a2639af992acc5f24b4094cb22c5ca7b15f21b4cb9d0ab27101e29cabae556', 'DEPOSITO'),
  (55, 19, 'RODKJZVQCKOPRNAVA3HIJ4XUOVTPQS7RTWFUXMKF5CM2FM4NAP4XJ2AU72', 'DEPOSITO'),
  (56, 19, 'DUHN6ZHJVPLV6UP5C6MBADYK45OI2RRUK7SO2ARNHCSG7KZFRIKVGUJEZV', 'SAQUE'),
  (57, 39, '6Z4WJ2BXFWMOKB46CGOF4V7BYDHZY6YTR44P73H553DMSIMYU2YCL3P4VR', 'DEPOSITO'),
  (58, 20, 'tz1pWJ7NKYXjDEhDWKqjqFUjRkuD1usLHS7c', 'DEPOSITO'),
  (59, 20, 'tz168vZuuGE7XbCz4ML1jpzhLd8QEC7TjZX2', 'SAQUE'),
  (60, 40, 'tz1WZnqKHmjDuip6WFTqXP6tCyqYkBQPhMok', 'DEPOSITO');

INSERT INTO `Transacao` (`id_transacao`, `ocorrida_em`, `descricao`, `referencia_externa`, `status`) VALUES
  (1, '2026-09-01 11:50:16', 'Depósito on-chain confirmado: 1.109 ETH', '0x62c338966ec0125251ccd340aa744a0f128dbed24db4826338c5165a74f3c664', 'CONFIRMADA'),
  (2, '2026-09-01 17:39:38', 'Depósito on-chain confirmado: 651.8 USDT', 'c3a61ab43323df4a813ade53d32533c89bb82af16807979230f028f84190920b', 'CONFIRMADA'),
  (3, '2026-09-01 19:55:26', 'Depósito on-chain confirmado: 0.8454 ETH', '0xa71f003b6f303e4f3e549a918b472626004d8813da6c1cc3658cbdfb3e8d9743', 'CONFIRMADA'),
  (4, '2026-09-01 22:16:58', 'Depósito on-chain confirmado: 4508 USDT', 'ee6880b3963ac821681fa3540ad17c79b9d4dae4361b3d3deca0a4da2e177dcb', 'CONFIRMADA'),
  (5, '2026-09-02 00:19:32', 'Depósito on-chain confirmado: 3697 USDT', '156f4c273faf2185838fba54a6a654c631a32e04efb42d5288d3786aca8d41ba', 'CONFIRMADA'),
  (6, '2026-09-02 02:05:32', 'Depósito on-chain confirmado: 15450 POL', '0x3240d82f2300a4801ea384705920091af999c0f2c8ce738b738a704a992523f9', 'CONFIRMADA'),
  (7, '2026-09-02 05:55:35', 'Depósito on-chain confirmado: 0.6663 ETH', '0x10b8daca9c2bf68364ea635c78ecc08138d2582be87165f1d783175f24f5875c', 'CONFIRMADA'),
  (8, '2026-09-02 05:53:43', 'Depósito on-chain confirmado: 2.126 ETH', '0x6856090a92e7b59d62524ef5d5f122ff88db3555bf12e7c5283aa8d00455658a', 'CONFIRMADA'),
  (9, '2026-09-02 09:05:41', 'Depósito on-chain confirmado: 98.48 ATOM', '591e608da5716a0aa8e19b8767093d992650edb7c8c19d2f81829c1db84d2f6b', 'CONFIRMADA'),
  (10, '2026-09-02 13:29:50', 'Depósito on-chain confirmado: 31160 ADA', '3474b12f74c76cec91fc27950fe83cbaf4b8fcdfec78830567b2d7b99d886659', 'CONFIRMADA'),
  (11, '2026-09-02 17:37:21', 'Depósito on-chain confirmado: 1501 DOT', '92ab6d6a95d91c53a9ff34f9c443154ab20474a87a939db4a6587d729fc8582a', 'CONFIRMADA'),
  (12, '2026-09-02 17:26:49', 'Depósito on-chain confirmado: 129500 ALGO', '50545114f2a9fb195206eebf74e2013e3a9d6b190d2e4b480dd707f98a620b26', 'CONFIRMADA'),
  (13, '2026-09-02 22:32:54', 'Depósito on-chain confirmado: 3272 USDT', 'ebbff04a482648691e69493b8d5e5bb91b7e6f800491991f8326f92a0a03f293', 'CONFIRMADA'),
  (14, '2026-09-03 00:42:23', 'Depósito on-chain confirmado: 0.03793 BTC', 'fc18c85feb3b2f8f5feb744db37b09f57e76bb79634ba1544ffeecacbb9e55bd', 'CONFIRMADA'),
  (15, '2026-09-03 01:37:37', 'Depósito on-chain confirmado: 0.0127 BTC', '361be3fdbc311cd5679aa25e5160474af1e90f80ef54ae46f67242c026809bfc', 'CONFIRMADA'),
  (16, '2026-09-03 06:54:57', 'Depósito on-chain confirmado: 1000 ATOM', 'ce8a6f1df5419f52efd06f48c6edf7ea6085ff4154d8306a2f196bbc7400224b', 'CONFIRMADA'),
  (17, '2026-09-03 11:19:57', 'Depósito on-chain confirmado: 0.0446 BTC', '3fc822affc733bb34c48da77fb440feff4841c51a78a8e32325be7c0e6b95240', 'CONFIRMADA'),
  (18, '2026-09-03 14:11:21', 'Depósito on-chain confirmado: 13660 USDT', '810957eded791d02c8e4f01b4adae0b4a93a6e827f2157750f33dc88e5dd0690', 'CONFIRMADA'),
  (19, '2026-09-03 18:25:25', 'Depósito on-chain confirmado: 0.08911 BTC', '54b4e1814d88a939b0a8617606565dcebef7e3346b43f1dbc8983ac2a6fade54', 'CONFIRMADA'),
  (20, '2026-09-03 20:52:14', 'Depósito on-chain confirmado: 2380 XTZ', '9e2a6574e9f89afd18c5e5396d2b1d3e439db91e5335b271125a79a20ac5bf05', 'CONFIRMADA'),
  (21, '2026-09-03 21:37:26', 'Depósito on-chain confirmado: 0.07608 BTC', '263d3bd36d836912d90b122db7a80b04a4aca81aa8ed67bb6a31baaf85764bcf', 'CONFIRMADA'),
  (22, '2026-09-04 11:09:25', 'Depósito on-chain confirmado: 2684 USDC', '0x268a81e864684fa2545318e0be7cbe0068f31f4b03220d72e75369857fa80c3f', 'CONFIRMADA'),
  (23, '2026-09-04 15:53:32', 'Depósito on-chain confirmado: 9394 POL', '0x360c6d5ff013e5c2f3ebbd1e0893907a54b5cb6db813e20b5a384a21be1866ee', 'CONFIRMADA'),
  (24, '2026-09-04 17:28:00', 'Depósito on-chain confirmado: 241.9 DOT', 'cf2003de42b5537cfdb33a1a808b0298990500d41479484d71205aeaa5ff2fe4', 'CONFIRMADA'),
  (25, '2026-09-04 21:40:26', 'Depósito on-chain confirmado: 0.2778 ETH', '0xa10d4a96fb28b435d4c6b2c0477754a174f1e6d27a53e68d5b5116f128173074', 'CONFIRMADA'),
  (26, '2026-09-05 00:44:15', 'Depósito on-chain confirmado: 0.7154 ETH', '0x69f2440e0e8c41d7d808d7a6d043de708afbe91d3faa751a73218aeabc0fb835', 'CONFIRMADA'),
  (27, '2026-09-05 03:29:58', 'Depósito on-chain confirmado: 0.4295 ETH', '0x62a8d46e9cecb2956f61b5ccdc7d8c1f19f937b03f14d4e5e9b19bbb1d8b06b4', 'CONFIRMADA'),
  (28, '2026-09-05 03:38:49', 'Depósito on-chain confirmado: 2786 USDT', 'b6c4060934fe70e6aef3acc58c670540f8e12e63c0f83ead4a0cb236b45c30d8', 'CONFIRMADA'),
  (29, '2026-09-05 07:54:50', 'Depósito on-chain confirmado: 8.718 SOL', 'e95722e8584abb7e91e201d51ba78b78d697e5cb07b31c8bc67d801d73aa30f9', 'CONFIRMADA'),
  (30, '2026-09-05 17:29:56', 'Depósito on-chain confirmado: 4188 USDT', '264e4962f33e385edd7a366bb7fce90f5552777555140d2e645d7ee44a267448', 'CONFIRMADA'),
  (31, '2026-09-05 22:14:56', 'Depósito on-chain confirmado: 1338 USDC', '0x80e7e4eaa1c308b28865dbba9b9af4e7ae694f9a32fc29508d4e35897b524eb3', 'CONFIRMADA'),
  (32, '2026-09-05 23:05:41', 'Depósito on-chain confirmado: 135.8 SOL', 'c875defd724233250d0f227b8d1787d6e9528fe2439f56139659d54b5bd5a6ce', 'CONFIRMADA'),
  (33, '2026-09-06 01:36:47', 'Depósito on-chain confirmado: 3.107 ETH', '0x7d3fd21249a078b379fd7cc72507288c93208b724befc303dc031c275cbcd0c1', 'CONFIRMADA'),
  (34, '2026-09-06 02:50:30', 'Depósito on-chain confirmado: 4.362 SOL', 'c7f74ea3906d2574da769bb60b6ae40c40765d2a10b151ab3f9ff7dfbd982e04', 'CONFIRMADA'),
  (35, '2026-09-06 03:34:04', 'Depósito on-chain confirmado: 0.6029 ETH', '0x68ef50c84173901f32b4939d095b43bc40f9a7ac5dab4812261c3c4d4249ab5e', 'CONFIRMADA'),
  (36, '2026-09-06 09:57:51', 'Depósito on-chain confirmado: 0.02679 BTC', '0c25cfe42dc36bfb12e0be505640e3f811411d05ca4573dc9735649da0fbc944', 'CONFIRMADA'),
  (37, '2026-09-06 10:40:24', 'Depósito on-chain confirmado: 0.06602 BTC', '279e7df4bed60bf833e058f564c4f88eb2f2408d71d89a1759bb9bee5044f5ae', 'CONFIRMADA'),
  (38, '2026-09-06 12:34:38', 'Depósito on-chain confirmado: 0.06326 BTC', 'f51971754392e603b9ca1aab1159f4dd5acb4e07011380a399b22d609d1a16d8', 'CONFIRMADA'),
  (39, '2026-09-06 13:12:56', 'Depósito on-chain confirmado: 858.7 USDT', '49abe51fcbc8ed12921676b5288f242ee40d70d05c9b790cd0fc7634f81d96cd', 'CONFIRMADA'),
  (40, '2026-09-06 14:12:21', 'Depósito on-chain confirmado: 0.08296 BTC', '16a9c51c8f47823c2699d32555edd53b9a1e3c4b7d76ed20887df97c6dfa6de2', 'CONFIRMADA'),
  (41, '2026-09-06 13:27:57', 'Depósito on-chain confirmado: 1361 USDT', '281930f80df0c0b94035041502f50bcf7580bfa4efd1bfcd8cea773af066a5ff', 'CONFIRMADA'),
  (42, '2026-09-06 16:45:30', 'Depósito on-chain confirmado: 0.08194 BTC', 'fc77b3b4c0cbd86f287f100b93f5e05fecd63c06e36af022b22ec6aaa282499d', 'CONFIRMADA'),
  (43, '2026-09-06 17:36:47', 'Depósito on-chain confirmado: 28.65 BNB', '0xe7b6c3c8faf39f892f24fbaf1b2e75d1332a52661a911c9ce8fb9d4e6b4ea2c7', 'CONFIRMADA'),
  (44, '2026-09-06 18:25:48', 'Depósito on-chain confirmado: 17260 DOGE', 'ff6b80a3d143b2c1a0a4969715c92ac374b2381870d37ffedd14cd46ea35622f', 'CONFIRMADA'),
  (45, '2026-09-06 19:13:17', 'Depósito on-chain confirmado: 0.9649 ETH', '0xcc3edc88bc25fd2375ef5181bf36c0b28e726ccbf40a1fd1ade4ee4ffcbef1d9', 'CONFIRMADA'),
  (46, '2026-09-06 22:55:54', 'Depósito on-chain confirmado: 127.6 AVAX', '0x337225ede7b6cc4744f8141f765bc8a21d9ec125765732e6df26bd9b66784195', 'CONFIRMADA'),
  (47, '2026-09-07 01:33:08', 'Depósito on-chain confirmado: 0.03286 BTC', 'bbc2c17f978b02ec9ca8a6161e8dc18b7b6fe68af7c198a758fae73e3d42f72a', 'CONFIRMADA'),
  (48, '2026-09-07 01:18:29', 'Depósito on-chain confirmado: 2207 USDT', 'a0dba053e1528847bd771cf9ddab9e958beb7e3c9184d1d20ce06758fe0cda4d', 'CONFIRMADA'),
  (49, '2026-09-07 05:41:17', 'Depósito on-chain confirmado: 0.008935 BTC', '6e3bb9ef355f1d25adb63b5be7df33914e2106930be3a7adff85f5457990ec69', 'CONFIRMADA'),
  (50, '2026-09-07 06:05:22', 'Depósito on-chain confirmado: 1359 USDT', 'c55dc952fc1ba893d347e519cd7dd15998809627a4ec9a0965cc29b37320d56b', 'CONFIRMADA'),
  (51, '2026-09-07 10:09:39', 'Depósito on-chain confirmado: 63.31 SOL', '3bd5d3bee7e51fd38ce97d718945641b52fa6971368efb61149cca1e15f12f66', 'CONFIRMADA'),
  (52, '2026-09-07 14:38:34', 'Depósito on-chain confirmado: 1.891 ETH', '0x780ab355878af3ae4d909ca9e40fddca1d4d11dc613696b99adf5d2f17dd2576', 'CONFIRMADA'),
  (53, '2026-09-07 23:14:23', 'Depósito on-chain confirmado: 4186 DOGE', 'b720d995b1d4eb5272018cee2179ec203f0027762ad664b01200427908a78371', 'CONFIRMADA'),
  (54, '2026-09-08 00:05:47', 'Depósito on-chain confirmado: 909.8 XTZ', 'd4fc22096b0f09c65318b848273d938033ae980ed8dc3a592f9d962b0af8cf78', 'CONFIRMADA'),
  (55, '2026-09-08 01:47:04', 'Depósito on-chain confirmado: 6.437 ETH', '0x444815259d3e8b3cfa7f26c2945746aa22c76e62d64d13f46ab387cc75c77e8e', 'CONFIRMADA'),
  (56, '2026-09-08 05:58:13', 'Depósito on-chain confirmado: 6012 OP', '0xa1a2b99905024c22a6a5b45fa1156d227b472e1a6d467f84a51537c1e9157802', 'CONFIRMADA'),
  (57, '2026-09-08 05:29:56', 'Depósito on-chain confirmado: 0.007777 BTC', '4607fda59d5439b02b605c0dd251c6cc01bba16406a2953dbf09bf7c287fdb3b', 'CONFIRMADA'),
  (58, '2026-09-08 06:28:18', 'Depósito on-chain confirmado: 0.00652 BTC', '150b2ab69762d3d7828c23709428856d0063533bd864507847aefade08f13cc9', 'CONFIRMADA'),
  (59, '2026-09-08 14:01:28', 'Depósito on-chain confirmado: 822.4 USDC', '0x6489e9aa85c1e3a2a75ed419eb751a47e3c018d500062efc4732a350ff188cd8', 'CONFIRMADA'),
  (60, '2026-09-08 14:23:02', 'Depósito on-chain confirmado: 24220 ALGO', 'eb3bc8f40558b64891050c4b24bdfaa28b3a34b7718a2b0e0fe28050633a6b13', 'CONFIRMADA'),
  (61, '2026-09-08 14:30:52', 'Depósito on-chain confirmado: 5323 XRP', '6decc66828648415e8da4a5189200680a8817e3c691a1e0542bd73c3f9c58c89', 'CONFIRMADA'),
  (62, '2026-09-08 18:55:59', 'Depósito on-chain confirmado: 13090 OP', '0x8238748615613f50f563d5f49eb361a79d66084cdc7a277c53d4fd7ffbfb9a1a', 'CONFIRMADA'),
  (63, '2026-09-08 18:56:09', 'Depósito on-chain confirmado: 16430 USDT', 'fe9216e444278c3b584768214195027e719ce51bd00d524f5bc9b860534e1a0f', 'CONFIRMADA'),
  (64, '2026-09-08 20:47:09', 'Depósito on-chain confirmado: 1637 ARB', '0x1b5d63e5f652fcbeddd359297a8552c52e11e1d5dcfb07ed60912f1526866a09', 'CONFIRMADA'),
  (65, '2026-09-08 22:25:53', 'Depósito on-chain confirmado: 336.4 NEAR', '6fb3df3c495faf0e532af3d5cd934b4771217c3f66b4f104beb32bc380137e57', 'CONFIRMADA'),
  (66, '2026-09-09 04:21:08', 'Depósito on-chain confirmado: 32.67 LTC', '5008f76e6cebc1c31ca631ca22261e3a1a9fed773d36b4c678a655f697fb7b89', 'CONFIRMADA'),
  (67, '2026-09-09 04:01:26', 'Depósito on-chain confirmado: 11130 USDC', '0xbf476c837162119d622544cc3e78ae06b6ce870684a445636f326e6d2fab3204', 'CONFIRMADA'),
  (68, '2026-09-09 07:28:46', 'Depósito on-chain confirmado: 1612 ARB', '0x0ee0496da2efdf10f10ef866d135154a63550eb8c708cf17d985dcee974f7dfd', 'CONFIRMADA'),
  (69, '2026-09-09 08:42:43', 'Depósito on-chain confirmado: 17.42 SOL', 'bd00af82d948f585c4b7e301b6de49ee772d69295b72880825e648bbd36e8cd7', 'CONFIRMADA'),
  (70, '2026-09-09 08:07:46', 'Depósito on-chain confirmado: 2116 NEAR', '02c289aba301669690f2729127c2f8169fb7936fff9485c589fd6516469b9aee', 'CONFIRMADA'),
  (71, '2026-09-09 13:24:41', 'Depósito on-chain confirmado: 330 AVAX', '0x17d6b2f225e04c4fa8d29154229b648542b66a2ac3408025892f941d2d789a90', 'CONFIRMADA'),
  (72, '2026-09-09 18:13:08', 'Depósito on-chain confirmado: 72600 XLM', '7fb5e3b5d794e68f198d2ef29b98df66edc385599adcb2ab5bc7a726a8fc7bca', 'CONFIRMADA'),
  (73, '2026-09-10 05:04:31', 'Depósito on-chain confirmado: 31630 XLM', '274833d93d1a7fb8ffbaa09485e1bda73d077091c9616f16792470b07c4343cb', 'CONFIRMADA'),
  (74, '2026-09-10 06:48:24', 'Depósito on-chain confirmado: 1350 USDC', '0x9fb0038f1867a9a8bf9deb98781c0df83df8cd26b16e440f5886487cc05406f2', 'CONFIRMADA'),
  (75, '2026-09-10 08:55:19', 'Depósito on-chain confirmado: 1409 ADA', '72c6967767aef259b5338ee727dba331c0e629f821720994e68b75e890d242ba', 'CONFIRMADA'),
  (76, '2026-09-10 10:00:43', 'Depósito on-chain confirmado: 4.179 ETH', '0x33c34f1ae81ab2969ec5f8f543a873ad591113ec0c758e0fc0fd05d37eb05f43', 'CONFIRMADA'),
  (77, '2026-09-10 12:21:06', 'Depósito on-chain confirmado: 24290 XRP', 'b3876e68a9f2f1ee168b28f048587ffe9f3ab509b34a3f39197de1a8b6a53326', 'CONFIRMADA'),
  (78, '2026-09-10 14:48:47', 'Depósito on-chain confirmado: 204.1 LTC', '96da0db487396e941de18afce933339b0cbc175b52b48a51a670e3878106b74a', 'CONFIRMADA'),
  (79, '2026-09-10 19:22:55', 'Depósito on-chain confirmado: 39.54 SOL', '95722a07c34e4d72df2e729d135297a166f999eaab6adbba604fa20f4d6cbd1f', 'CONFIRMADA'),
  (80, '2026-09-10 20:22:08', 'Depósito on-chain confirmado: 0.02736 BTC', '3cca12b6c7aef9d3bd8a6b5e962dd9c3f67c0705b62b53c886056cc67fd757ee', 'CONFIRMADA'),
  (81, '2026-09-10 23:13:28', 'Depósito on-chain confirmado: 13.7 BNB', '0xb763abd2efc87445c64e3ca868fa9566dde0ece6f48d18b96f5be9852d239c26', 'CONFIRMADA'),
  (82, '2026-09-12 10:28:47', 'Depósito on-chain confirmado: 1730 OP', '0x5b4b41f0f4d583d2b35c0326b18f70a128cce1dedd27c4d33705dcf0d0013ca0', 'CONFIRMADA'),
  (83, '2026-09-13 12:14:38', 'Saque on-chain confirmado: 51.04 AVAX', '0x3cbdab51a38759f6e3e331a78ead75cb26490c9f1ae3572be4fd4a83357c83f2', 'CONFIRMADA'),
  (84, '2026-09-14 01:29:03', 'Depósito on-chain confirmado: 5998 USDT', '7f2dbb5b1ad13205e843ca7666e68432f2a403bd972ebcc7fac7c4bfc7c55842', 'CONFIRMADA'),
  (85, '2026-09-14 13:19:09', 'Saque on-chain confirmado: 96.76 DOT', '807118fd433b4371531997ce4cad8e855caaf2fd4df99d9c491f088ff62abdce', 'CONFIRMADA'),
  (86, '2026-09-14 12:54:40', 'Depósito on-chain confirmado: 6.161 SOL', '1f43791372c7bdd50671e6929b629d15eb5558d23198a962e0acee69b0e59e20', 'CONFIRMADA'),
  (87, '2026-09-14 23:25:23', 'Depósito on-chain confirmado: 0.06094 BTC', '898fc18f61798c53791fe3773d23135333a6a4f80e0e203b52ae007ed1bdcd21', 'CONFIRMADA'),
  (88, '2026-09-15 03:00:00', 'Sweep hot → cold de 0.435469 BTC', 'SWEEP-BTC-0915', 'CONFIRMADA'),
  (89, '2026-09-15 03:00:00', 'Sweep hot → cold de 14.01072 ETH', 'SWEEP-ETH-0915', 'CONFIRMADA'),
  (90, '2026-09-15 18:32:15', 'Depósito on-chain confirmado: 3516 XTZ', 'b73128b18fdf14ab6f048ecb540a2b22509a81161fdf0a7202a1d35a648d4f26', 'CONFIRMADA'),
  (91, '2026-09-16 03:00:00', 'Sweep hot → cold de 36585.9 USDT', 'SWEEP-USDT-0916', 'CONFIRMADA'),
  (92, '2026-09-17 07:41:42', 'Saque on-chain confirmado: 600.4 DOT', 'bd749b18d4405289deaa0782c23e86bf2a50a1f3c9d7c8c1f41d3ef6b05e5bba', 'CONFIRMADA'),
  (93, '2026-09-17 03:00:00', 'Sweep hot → cold de 165.1866 SOL', 'SWEEP-SOL-0917', 'CONFIRMADA'),
  (94, '2026-09-17 10:40:02', 'Saque on-chain confirmado: 0.015172 BTC', 'acad38ed4b63fc3f2cc1e3f89c20b47ec8b60e75a938cdf3f15043a33fcad1b6', 'CONFIRMADA'),
  (95, '2026-09-18 02:49:43', 'Saque on-chain confirmado: 563.6 ADA', '41b342c1276b07e243c0946ba5869da4235ef653707a497849f17fcf6a4d4843', 'CONFIRMADA'),
  (96, '2026-09-18 14:05:00', 'Transferência interna entre clientes: 0.02074 BTC', 'TRF-0001', 'CONFIRMADA'),
  (97, '2026-09-21 10:40:00', 'Transferência interna entre clientes: 0.12885 ETH', 'TRF-0002', 'CONFIRMADA'),
  (98, '2026-09-21 15:09:37', 'Depósito on-chain confirmado: 0.005078 BTC', '3e7d158c532e49a345cdf10241f21e86a9e401676078fec48ad3ba627c717f20', 'CONFIRMADA'),
  (99, '2026-09-21 22:13:57', 'Depósito on-chain confirmado: 1.758 ETH', '0xd98a57143571b8d4b18b83f73637e63f763ec208233dc83741fae4557ef301d1', 'CONFIRMADA'),
  (100, '2026-09-23 01:34:02', 'Saque on-chain confirmado: 39.392 ATOM', 'd02499e70fe868d2b9e8ada0667571f22e5ffc23ff16dd73cca9c2d8ba9b14af', 'CONFIRMADA'),
  (101, '2026-09-23 15:48:52', 'Depósito on-chain confirmado: 0.06094 BTC', '171d0b23a3123fe7452354787b272691b460a1579915f9acdb82e34b21262794', 'CONFIRMADA'),
  (102, '2026-09-23 16:15:00', 'Transferência interna entre clientes: 441.4 USDT', 'TRF-0003', 'CONFIRMADA'),
  (103, '2026-09-24 17:01:37', 'Depósito on-chain confirmado: 0.01015 BTC', 'c505a6a98dff72e20f3afab044a5456060dcde3c14425042ff1601ba80e97ebc', 'CONFIRMADA'),
  (104, '2026-09-25 03:00:00', 'Sweep hot → cold de 25.41 BNB', 'SWEEP-BNB-0925', 'CONFIRMADA'),
  (105, '2026-09-25 04:28:41', 'Depósito on-chain confirmado: 1.653 BNB', '0x6b1de1500adbe7b06b34c39a469d8184bd8b1c409a8382cb9f9a689a445f4cd3', 'CONFIRMADA'),
  (106, '2026-09-25 16:23:01', 'Depósito on-chain confirmado: 6527 DOGE', 'f0286af79c0ab767fde2ff5cc25bac13d5bcca72d2d75c030b39293c92a3314f', 'CONFIRMADA'),
  (107, '2026-09-26 02:04:23', 'Depósito on-chain confirmado: 9.92 BNB', '0x1eb29e642dc2362bc707ae2b1a7ba1a68382dc7f8a7636bcba41a58aa6f53166', 'CONFIRMADA'),
  (108, '2026-09-26 11:00:00', 'Transferência interna entre clientes: 0.004929 BTC', 'TRF-0004', 'CONFIRMADA'),
  (109, '2026-09-27 00:55:08', 'Depósito on-chain confirmado: 0.1465 ETH', '0xcfa30f3ff4df864e2774441d324c38131db17133a7156bb4f7513abcce90c415', 'CONFIRMADA'),
  (110, '2026-09-27 10:05:28', 'Depósito on-chain confirmado: 0.03047 BTC', '9022736e263c80aeb4549cbac4f260979670851f803edfe310d0dad2346474b3', 'CONFIRMADA'),
  (111, '2026-09-29 07:40:44', 'Depósito on-chain confirmado: 132.9 ATOM', '346920e171e68a5a8bffdeea3c1a1755baadacdd46f18a47a6449642874a5964', 'CONFIRMADA'),
  (112, '2026-09-30 03:00:00', 'Sweep hot → cold de 0.229067 BTC', 'SWEEP-BTC-0930', 'CONFIRMADA'),
  (113, '2026-09-30 03:00:00', 'Sweep hot → cold de 6.746988 ETH', 'SWEEP-ETH-0930', 'CONFIRMADA'),
  (114, '2026-09-30 03:00:00', 'Sweep hot → cold de 10394.64 USDC', 'SWEEP-USDC-0930', 'CONFIRMADA'),
  (115, '2026-09-30 06:07:21', 'Depósito on-chain confirmado: 0.01015 BTC', '44a5d1824d898d072371bf660c3f057c93a06c178fc0780b030360971df40ce1', 'CONFIRMADA'),
  (116, '2026-09-30 14:17:05', 'Depósito on-chain confirmado: 0.293 ETH', '0xbcbd896ad9574429a1e064f39a0dd41a9404b25987145001c0872ec5467fa337', 'CONFIRMADA'),
  (117, '2026-10-01 18:52:41', 'Depósito on-chain confirmado: 9.92 BNB', '0x1bffc37e168823abc2777b9b146a2556aedfabb8560f0d654d694e6fb4c80141', 'CONFIRMADA'),
  (118, '2026-10-02 09:40:30', 'Depósito on-chain confirmado: 1730 OP', '0x55a1b59feebb1d193b272b683080baa70761fb72f6bccb96a9168c1c5e1f87a8', 'CONFIRMADA'),
  (119, '2026-10-02 09:30:00', 'Transferência interna entre clientes: 0.32535 ETH', 'TRF-0005', 'ESTORNADA'),
  (120, '2026-10-02 12:30:00', 'Estorno da transação 119 (destinatário incorreto)', 'EST-0119', 'CONFIRMADA'),
  (121, '2026-10-02 22:21:38', 'Depósito on-chain confirmado: 18.48 SOL', '5a2ddaaf326151db2a5110d16a024857a0b3d0c4544a4120b79b3b71fc2d3a47', 'CONFIRMADA'),
  (122, '2026-10-03 15:20:00', 'Transferência interna entre clientes: 2.25295 ETH', 'TRF-0006', 'CONFIRMADA'),
  (123, '2026-10-04 10:06:51', 'Depósito on-chain confirmado: 66.48 ATOM', '29c978d195483b759389726ac8e747470bda70736a50fc3232c51f9addc1df35', 'CONFIRMADA'),
  (124, '2026-10-04 15:03:11', 'Saque on-chain confirmado: 1.67362 ETH', '0x8910678e88143433c2330ab975d39cc899231ea890ee985f5c78b65cc1f11446', 'CONFIRMADA'),
  (125, '2026-10-04 19:42:08', 'Saque on-chain confirmado: 0.010716 BTC', 'c1d8317bdbd2f601cab408eeb25c1011dd07f451c826a66f6207e4485c1da19d', 'CONFIRMADA'),
  (126, '2026-10-04 20:47:35', 'Saque on-chain confirmado: 64.1764 SOL', '986ce6358e468d2515fdcc67b267b70ab03fbf2f7957e5f6035badd85b520fb9', 'CONFIRMADA'),
  (127, '2026-10-04 20:21:20', 'Depósito on-chain confirmado: 0.8791 ETH', '0xa673c09db24c5085805ad15744e8a3303eee8ace8ebda6bda33a278948055f75', 'CONFIRMADA'),
  (128, '2026-10-05 11:01:20', 'Saque on-chain confirmado: 0.002608 BTC', '1916cdaef653ff22b23c8e5e0f56949b7adf7db7e19f7be04d681b81e0296046', 'CONFIRMADA'),
  (129, '2026-10-06 13:24:50', 'Saque on-chain confirmado: 15.816 SOL', 'a6d005b8f1e385b61d774830afdbb103ce2e64acdaed109926666ef709c92013', 'CONFIRMADA'),
  (130, '2026-10-06 13:45:00', 'Transferência interna entre clientes: 0.006715 BTC', 'TRF-0007', 'CONFIRMADA'),
  (131, '2026-10-08 09:34:03', 'Saque on-chain confirmado: 1.18734 ETH', '0x0cad06ee772e6439b8841a63198e4bd17b5209bd73a7e3cdf4c0706a7a7026f4', 'CONFIRMADA'),
  (132, '2026-10-08 14:59:51', 'Depósito on-chain confirmado: 0.293 ETH', '0x00a9f03c6dd667edfd499e4d43d35d24883f7d2ef314e5be711bf4bb3e219d37', 'CONFIRMADA'),
  (133, '2026-10-08 23:43:13', 'Depósito on-chain confirmado: 0.1465 ETH', '0xaa8baca6318af2f4e5f9d4c53b699f42cf7a1da301a0788d0931079c3d5dafad', 'CONFIRMADA'),
  (134, '2026-10-09 04:07:45', 'Depósito on-chain confirmado: 6651 POL', '0xa6fc4c3a59528277858e5a992263016ad7a4baddbcfa0f645459b50b5fa89010', 'CONFIRMADA'),
  (135, '2026-10-09 20:19:18', 'Depósito on-chain confirmado: 0.8791 ETH', '0xeed3eda565eff593c7d2c9e102ef23b4fbc41b304418cdbd8d7c9534e4488cab', 'CONFIRMADA');

INSERT INTO `Lancamento` (`id_lancamento`, `id_transacao`, `id_conta`, `tipo`, `valor`) VALUES
  (1, 1, 111, 'CREDITO', 1.10900000),
  (2, 1, 2, 'DEBITO', 1.10900000),
  (3, 2, 91, 'CREDITO', 651.80000000),
  (4, 2, 4, 'DEBITO', 651.80000000),
  (5, 3, 51, 'CREDITO', 0.84540000),
  (6, 3, 2, 'DEBITO', 0.84540000),
  (7, 4, 112, 'CREDITO', 4508.00000000),
  (8, 4, 4, 'DEBITO', 4508.00000000),
  (9, 5, 52, 'CREDITO', 3697.00000000),
  (10, 5, 4, 'DEBITO', 3697.00000000),
  (11, 6, 55, 'CREDITO', 15450.00000000),
  (12, 6, 5, 'DEBITO', 15450.00000000),
  (13, 7, 80, 'CREDITO', 0.66630000),
  (14, 7, 2, 'DEBITO', 0.66630000),
  (15, 8, 73, 'CREDITO', 2.12600000),
  (16, 8, 2, 'DEBITO', 2.12600000),
  (17, 9, 53, 'CREDITO', 98.48000000),
  (18, 9, 17, 'DEBITO', 98.48000000),
  (19, 10, 86, 'CREDITO', 31160.00000000),
  (20, 10, 13, 'DEBITO', 31160.00000000),
  (21, 11, 43, 'CREDITO', 1501.00000000),
  (22, 11, 14, 'DEBITO', 1501.00000000),
  (23, 12, 115, 'CREDITO', 129500.00000000),
  (24, 12, 19, 'DEBITO', 129500.00000000),
  (25, 13, 48, 'CREDITO', 3272.00000000),
  (26, 13, 4, 'DEBITO', 3272.00000000),
  (27, 14, 105, 'CREDITO', 0.03793000),
  (28, 14, 1, 'DEBITO', 0.03793000),
  (29, 15, 54, 'CREDITO', 0.01270000),
  (30, 15, 1, 'DEBITO', 0.01270000),
  (31, 16, 104, 'CREDITO', 1000.00000000),
  (32, 16, 17, 'DEBITO', 1000.00000000),
  (33, 17, 57, 'CREDITO', 0.04460000),
  (34, 17, 1, 'DEBITO', 0.04460000),
  (35, 18, 60, 'CREDITO', 13660.00000000),
  (36, 18, 4, 'DEBITO', 13660.00000000),
  (37, 19, 79, 'CREDITO', 0.08911000),
  (38, 19, 1, 'DEBITO', 0.08911000),
  (39, 20, 64, 'CREDITO', 2380.00000000),
  (40, 20, 20, 'DEBITO', 2380.00000000),
  (41, 21, 94, 'CREDITO', 0.07608000),
  (42, 21, 1, 'DEBITO', 0.07608000),
  (43, 22, 113, 'CREDITO', 2684.00000000),
  (44, 22, 10, 'DEBITO', 2684.00000000),
  (45, 23, 82, 'CREDITO', 9394.00000000),
  (46, 23, 5, 'DEBITO', 9394.00000000),
  (47, 24, 90, 'CREDITO', 241.90000000),
  (48, 24, 14, 'DEBITO', 241.90000000),
  (49, 25, 101, 'CREDITO', 0.27780000),
  (50, 25, 2, 'DEBITO', 0.27780000),
  (51, 26, 106, 'CREDITO', 0.71540000),
  (52, 26, 2, 'DEBITO', 0.71540000),
  (53, 27, 45, 'CREDITO', 0.42950000),
  (54, 27, 2, 'DEBITO', 0.42950000),
  (55, 28, 118, 'CREDITO', 2786.00000000),
  (56, 28, 4, 'DEBITO', 2786.00000000),
  (57, 29, 42, 'CREDITO', 8.71800000),
  (58, 29, 3, 'DEBITO', 8.71800000),
  (59, 30, 107, 'CREDITO', 4188.00000000),
  (60, 30, 4, 'DEBITO', 4188.00000000),
  (61, 31, 103, 'CREDITO', 1338.00000000),
  (62, 31, 10, 'DEBITO', 1338.00000000),
  (63, 32, 74, 'CREDITO', 135.80000000),
  (64, 32, 3, 'DEBITO', 135.80000000),
  (65, 33, 58, 'CREDITO', 3.10700000),
  (66, 33, 2, 'DEBITO', 3.10700000),
  (67, 34, 59, 'CREDITO', 4.36200000),
  (68, 34, 3, 'DEBITO', 4.36200000),
  (69, 35, 69, 'CREDITO', 0.60290000),
  (70, 35, 2, 'DEBITO', 0.60290000),
  (71, 36, 50, 'CREDITO', 0.02679000),
  (72, 36, 1, 'DEBITO', 0.02679000),
  (73, 37, 65, 'CREDITO', 0.06602000),
  (74, 37, 1, 'DEBITO', 0.06602000),
  (75, 38, 68, 'CREDITO', 0.06326000),
  (76, 38, 1, 'DEBITO', 0.06326000),
  (77, 39, 70, 'CREDITO', 858.70000000),
  (78, 39, 4, 'DEBITO', 858.70000000),
  (79, 40, 41, 'CREDITO', 0.08296000),
  (80, 40, 1, 'DEBITO', 0.08296000),
  (81, 41, 81, 'CREDITO', 1361.00000000),
  (82, 41, 4, 'DEBITO', 1361.00000000),
  (83, 42, 44, 'CREDITO', 0.08194000),
  (84, 42, 1, 'DEBITO', 0.08194000),
  (85, 43, 61, 'CREDITO', 28.65000000),
  (86, 43, 6, 'DEBITO', 28.65000000),
  (87, 44, 114, 'CREDITO', 17260.00000000),
  (88, 44, 12, 'DEBITO', 17260.00000000),
  (89, 45, 66, 'CREDITO', 0.96490000),
  (90, 45, 2, 'DEBITO', 0.96490000),
  (91, 46, 63, 'CREDITO', 127.60000000),
  (92, 46, 7, 'DEBITO', 127.60000000),
  (93, 47, 100, 'CREDITO', 0.03286000),
  (94, 47, 1, 'DEBITO', 0.03286000),
  (95, 48, 97, 'CREDITO', 2207.00000000),
  (96, 48, 4, 'DEBITO', 2207.00000000),
  (97, 49, 72, 'CREDITO', 0.00893500),
  (98, 49, 1, 'DEBITO', 0.00893500),
  (99, 50, 77, 'CREDITO', 1359.00000000),
  (100, 50, 4, 'DEBITO', 1359.00000000),
  (101, 51, 47, 'CREDITO', 63.31000000),
  (102, 51, 3, 'DEBITO', 63.31000000),
  (103, 52, 88, 'CREDITO', 1.89100000),
  (104, 52, 2, 'DEBITO', 1.89100000),
  (105, 53, 83, 'CREDITO', 4186.00000000),
  (106, 53, 12, 'DEBITO', 4186.00000000),
  (107, 54, 121, 'CREDITO', 909.80000000),
  (108, 54, 20, 'DEBITO', 909.80000000),
  (109, 55, 117, 'CREDITO', 6.43700000),
  (110, 55, 2, 'DEBITO', 6.43700000),
  (111, 56, 98, 'CREDITO', 6012.00000000),
  (112, 56, 9, 'DEBITO', 6012.00000000),
  (113, 57, 87, 'CREDITO', 0.00777700),
  (114, 57, 1, 'DEBITO', 0.00777700),
  (115, 58, 84, 'CREDITO', 0.00652000),
  (116, 58, 1, 'DEBITO', 0.00652000),
  (117, 59, 75, 'CREDITO', 822.40000000),
  (118, 59, 10, 'DEBITO', 822.40000000),
  (119, 60, 62, 'CREDITO', 24220.00000000),
  (120, 60, 19, 'DEBITO', 24220.00000000),
  (121, 61, 93, 'CREDITO', 5323.00000000),
  (122, 61, 15, 'DEBITO', 5323.00000000),
  (123, 62, 71, 'CREDITO', 13090.00000000),
  (124, 62, 9, 'DEBITO', 13090.00000000),
  (125, 63, 102, 'CREDITO', 16430.00000000),
  (126, 63, 4, 'DEBITO', 16430.00000000),
  (127, 64, 92, 'CREDITO', 1637.00000000),
  (128, 64, 8, 'DEBITO', 1637.00000000),
  (129, 65, 110, 'CREDITO', 336.40000000),
  (130, 65, 18, 'DEBITO', 336.40000000),
  (131, 66, 109, 'CREDITO', 32.67000000),
  (132, 66, 11, 'DEBITO', 32.67000000),
  (133, 67, 119, 'CREDITO', 11130.00000000),
  (134, 67, 10, 'DEBITO', 11130.00000000),
  (135, 68, 67, 'CREDITO', 1612.00000000),
  (136, 68, 8, 'DEBITO', 1612.00000000),
  (137, 69, 76, 'CREDITO', 17.42000000),
  (138, 69, 3, 'DEBITO', 17.42000000),
  (139, 70, 56, 'CREDITO', 2116.00000000),
  (140, 70, 18, 'DEBITO', 2116.00000000),
  (141, 71, 89, 'CREDITO', 330.00000000),
  (142, 71, 7, 'DEBITO', 330.00000000),
  (143, 72, 99, 'CREDITO', 72600.00000000),
  (144, 72, 16, 'DEBITO', 72600.00000000),
  (145, 73, 49, 'CREDITO', 31630.00000000),
  (146, 73, 16, 'DEBITO', 31630.00000000),
  (147, 74, 108, 'CREDITO', 1350.00000000),
  (148, 74, 10, 'DEBITO', 1350.00000000),
  (149, 75, 120, 'CREDITO', 1409.00000000),
  (150, 75, 13, 'DEBITO', 1409.00000000),
  (151, 76, 95, 'CREDITO', 4.17900000),
  (152, 76, 2, 'DEBITO', 4.17900000),
  (153, 77, 46, 'CREDITO', 24290.00000000),
  (154, 77, 15, 'DEBITO', 24290.00000000),
  (155, 78, 78, 'CREDITO', 204.10000000),
  (156, 78, 11, 'DEBITO', 204.10000000),
  (157, 79, 96, 'CREDITO', 39.54000000),
  (158, 79, 3, 'DEBITO', 39.54000000),
  (159, 80, 116, 'CREDITO', 0.02736000),
  (160, 80, 1, 'DEBITO', 0.02736000),
  (161, 81, 85, 'CREDITO', 13.70000000),
  (162, 81, 6, 'DEBITO', 13.70000000),
  (163, 82, 71, 'CREDITO', 1730.00000000),
  (164, 82, 9, 'DEBITO', 1730.00000000),
  (165, 83, 63, 'DEBITO', 51.04000000),
  (166, 83, 7, 'CREDITO', 51.04000000),
  (167, 84, 81, 'CREDITO', 5998.00000000),
  (168, 84, 4, 'DEBITO', 5998.00000000),
  (169, 85, 90, 'DEBITO', 96.76000000),
  (170, 85, 14, 'CREDITO', 96.76000000),
  (171, 86, 74, 'CREDITO', 6.16100000),
  (172, 86, 3, 'DEBITO', 6.16100000),
  (173, 87, 79, 'CREDITO', 0.06094000),
  (174, 87, 1, 'DEBITO', 0.06094000),
  (175, 88, 21, 'DEBITO', 0.43546900),
  (176, 88, 1, 'CREDITO', 0.43546900),
  (177, 89, 22, 'DEBITO', 14.01072000),
  (178, 89, 2, 'CREDITO', 14.01072000),
  (179, 90, 64, 'CREDITO', 3516.00000000),
  (180, 90, 20, 'DEBITO', 3516.00000000),
  (181, 91, 24, 'DEBITO', 36585.90000000),
  (182, 91, 4, 'CREDITO', 36585.90000000),
  (183, 92, 43, 'DEBITO', 600.40000000),
  (184, 92, 14, 'CREDITO', 600.40000000),
  (185, 93, 23, 'DEBITO', 165.18660000),
  (186, 93, 3, 'CREDITO', 165.18660000),
  (187, 94, 105, 'DEBITO', 0.01517200),
  (188, 94, 1, 'CREDITO', 0.01517200),
  (189, 95, 120, 'DEBITO', 563.60000000),
  (190, 95, 13, 'CREDITO', 563.60000000),
  (191, 96, 41, 'DEBITO', 0.02074000),
  (192, 96, 44, 'CREDITO', 0.02074000),
  (193, 97, 45, 'DEBITO', 0.12885000),
  (194, 97, 51, 'CREDITO', 0.12885000),
  (195, 98, 72, 'CREDITO', 0.00507800),
  (196, 98, 1, 'DEBITO', 0.00507800),
  (197, 99, 95, 'CREDITO', 1.75800000),
  (198, 99, 2, 'DEBITO', 1.75800000),
  (199, 100, 53, 'DEBITO', 39.39200000),
  (200, 100, 17, 'CREDITO', 39.39200000),
  (201, 101, 44, 'CREDITO', 0.06094000),
  (202, 101, 1, 'DEBITO', 0.06094000),
  (203, 102, 97, 'DEBITO', 441.40000000),
  (204, 102, 102, 'CREDITO', 441.40000000),
  (205, 103, 44, 'CREDITO', 0.01015000),
  (206, 103, 1, 'DEBITO', 0.01015000),
  (207, 104, 26, 'DEBITO', 25.41000000),
  (208, 104, 6, 'CREDITO', 25.41000000),
  (209, 105, 85, 'CREDITO', 1.65300000),
  (210, 105, 6, 'DEBITO', 1.65300000),
  (211, 106, 114, 'CREDITO', 6527.00000000),
  (212, 106, 12, 'DEBITO', 6527.00000000),
  (213, 107, 61, 'CREDITO', 9.92000000),
  (214, 107, 6, 'DEBITO', 9.92000000),
  (215, 108, 100, 'DEBITO', 0.00492900),
  (216, 108, 41, 'CREDITO', 0.00492900),
  (217, 109, 58, 'CREDITO', 0.14650000),
  (218, 109, 2, 'DEBITO', 0.14650000),
  (219, 110, 54, 'CREDITO', 0.03047000),
  (220, 110, 1, 'DEBITO', 0.03047000),
  (221, 111, 104, 'CREDITO', 132.90000000),
  (222, 111, 17, 'DEBITO', 132.90000000),
  (223, 112, 21, 'DEBITO', 0.22906700),
  (224, 112, 1, 'CREDITO', 0.22906700),
  (225, 113, 22, 'DEBITO', 6.74698800),
  (226, 113, 2, 'CREDITO', 6.74698800),
  (227, 114, 30, 'DEBITO', 10394.64000000),
  (228, 114, 10, 'CREDITO', 10394.64000000),
  (229, 115, 79, 'CREDITO', 0.01015000),
  (230, 115, 1, 'DEBITO', 0.01015000),
  (231, 116, 101, 'CREDITO', 0.29300000),
  (232, 116, 2, 'DEBITO', 0.29300000),
  (233, 117, 85, 'CREDITO', 9.92000000),
  (234, 117, 6, 'DEBITO', 9.92000000),
  (235, 118, 98, 'CREDITO', 1730.00000000),
  (236, 118, 9, 'DEBITO', 1730.00000000),
  (237, 119, 58, 'DEBITO', 0.32535000),
  (238, 119, 66, 'CREDITO', 0.32535000),
  (239, 120, 66, 'DEBITO', 0.32535000),
  (240, 120, 58, 'CREDITO', 0.32535000),
  (241, 121, 74, 'CREDITO', 18.48000000),
  (242, 121, 3, 'DEBITO', 18.48000000),
  (243, 122, 117, 'DEBITO', 2.25295000),
  (244, 122, 106, 'CREDITO', 2.25295000),
  (245, 123, 104, 'CREDITO', 66.48000000),
  (246, 123, 17, 'DEBITO', 66.48000000),
  (247, 124, 117, 'DEBITO', 1.67362000),
  (248, 124, 2, 'CREDITO', 1.67362000),
  (249, 125, 50, 'DEBITO', 0.01071600),
  (250, 125, 1, 'CREDITO', 0.01071600),
  (251, 126, 74, 'DEBITO', 64.17640000),
  (252, 126, 3, 'CREDITO', 64.17640000),
  (253, 127, 117, 'CREDITO', 0.87910000),
  (254, 127, 2, 'DEBITO', 0.87910000),
  (255, 128, 84, 'DEBITO', 0.00260800),
  (256, 128, 1, 'CREDITO', 0.00260800),
  (257, 129, 96, 'DEBITO', 15.81600000),
  (258, 129, 3, 'CREDITO', 15.81600000),
  (259, 130, 41, 'DEBITO', 0.00671500),
  (260, 130, 54, 'CREDITO', 0.00671500),
  (261, 131, 106, 'DEBITO', 1.18734000),
  (262, 131, 2, 'CREDITO', 1.18734000),
  (263, 132, 73, 'CREDITO', 0.29300000),
  (264, 132, 2, 'DEBITO', 0.29300000),
  (265, 133, 111, 'CREDITO', 0.14650000),
  (266, 133, 2, 'DEBITO', 0.14650000),
  (267, 134, 55, 'CREDITO', 6651.00000000),
  (268, 134, 5, 'DEBITO', 6651.00000000),
  (269, 135, 58, 'CREDITO', 0.87910000),
  (270, 135, 2, 'DEBITO', 0.87910000);

INSERT INTO `Movimentacao` (`id_movimentacao`, `id_cliente`, `id_ativo`, `id_conta`, `id_transacao`, `valor`, `solicitada_em`, `status`, `tipo_mov`) VALUES
  (1, 19, 2, 111, 1, 1.10900000, '2026-09-01 11:03:16', 'CONFIRMADA', 'DEPOSITO'),
  (2, 15, 4, 91, 2, 651.80000000, '2026-09-01 17:05:38', 'CONFIRMADA', 'DEPOSITO'),
  (3, 4, 2, 51, 3, 0.84540000, '2026-09-01 19:45:26', 'CONFIRMADA', 'DEPOSITO'),
  (4, 19, 4, 112, 4, 4508.00000000, '2026-09-01 21:05:58', 'CONFIRMADA', 'DEPOSITO'),
  (5, 4, 4, 52, 5, 3697.00000000, '2026-09-01 23:04:32', 'CONFIRMADA', 'DEPOSITO'),
  (6, 5, 5, 55, 6, 15450.00000000, '2026-09-02 01:13:32', 'CONFIRMADA', 'DEPOSITO'),
  (7, 12, 2, 80, 7, 0.66630000, '2026-09-02 04:30:35', 'CONFIRMADA', 'DEPOSITO'),
  (8, 10, 2, 73, 8, 2.12600000, '2026-09-02 05:07:43', 'CONFIRMADA', 'DEPOSITO'),
  (9, 4, 17, 53, 9, 98.48000000, '2026-09-02 08:47:41', 'CONFIRMADA', 'DEPOSITO'),
  (10, 13, 13, 86, 10, 31160.00000000, '2026-09-02 12:56:50', 'CONFIRMADA', 'DEPOSITO'),
  (11, 1, 14, 43, 11, 1501.00000000, '2026-09-02 16:26:21', 'CONFIRMADA', 'DEPOSITO'),
  (12, 19, 19, 115, 12, 129500.00000000, '2026-09-02 17:12:49', 'CONFIRMADA', 'DEPOSITO'),
  (13, 3, 4, 48, 13, 3272.00000000, '2026-09-02 21:29:54', 'CONFIRMADA', 'DEPOSITO'),
  (14, 18, 1, 105, 14, 0.03793000, '2026-09-02 23:39:23', 'CONFIRMADA', 'DEPOSITO'),
  (15, 5, 1, 54, 15, 0.01270000, '2026-09-03 00:37:37', 'CONFIRMADA', 'DEPOSITO'),
  (16, 17, 17, 104, 16, 1000.00000000, '2026-09-03 06:49:57', 'CONFIRMADA', 'DEPOSITO'),
  (17, 6, 1, 57, 17, 0.04460000, '2026-09-03 11:09:57', 'CONFIRMADA', 'DEPOSITO'),
  (18, 6, 4, 60, 18, 13660.00000000, '2026-09-03 14:04:21', 'CONFIRMADA', 'DEPOSITO'),
  (19, 12, 1, 79, 19, 0.08911000, '2026-09-03 17:19:25', 'CONFIRMADA', 'DEPOSITO'),
  (20, 7, 20, 64, 20, 2380.00000000, '2026-09-03 20:39:14', 'CONFIRMADA', 'DEPOSITO'),
  (21, 16, 1, 94, 21, 0.07608000, '2026-09-03 21:25:26', 'CONFIRMADA', 'DEPOSITO'),
  (22, 19, 10, 113, 22, 2684.00000000, '2026-09-04 09:53:25', 'CONFIRMADA', 'DEPOSITO'),
  (23, 12, 5, 82, 23, 9394.00000000, '2026-09-04 15:18:32', 'CONFIRMADA', 'DEPOSITO'),
  (24, 14, 14, 90, 24, 241.90000000, '2026-09-04 17:15:00', 'CONFIRMADA', 'DEPOSITO'),
  (25, 17, 2, 101, 25, 0.27780000, '2026-09-04 20:18:26', 'CONFIRMADA', 'DEPOSITO'),
  (26, 18, 2, 106, 26, 0.71540000, '2026-09-05 00:31:15', 'CONFIRMADA', 'DEPOSITO'),
  (27, 2, 2, 45, 27, 0.42950000, '2026-09-05 02:17:58', 'CONFIRMADA', 'DEPOSITO'),
  (28, 20, 4, 118, 28, 2786.00000000, '2026-09-05 02:30:49', 'CONFIRMADA', 'DEPOSITO'),
  (29, 1, 3, 42, 29, 8.71800000, '2026-09-05 06:48:50', 'CONFIRMADA', 'DEPOSITO'),
  (30, 18, 4, 107, 30, 4188.00000000, '2026-09-05 16:18:56', 'CONFIRMADA', 'DEPOSITO'),
  (31, 17, 10, 103, 31, 1338.00000000, '2026-09-05 21:18:56', 'CONFIRMADA', 'DEPOSITO'),
  (32, 10, 3, 74, 32, 135.80000000, '2026-09-05 22:01:41', 'CONFIRMADA', 'DEPOSITO'),
  (33, 6, 2, 58, 33, 3.10700000, '2026-09-06 01:16:47', 'CONFIRMADA', 'DEPOSITO'),
  (34, 6, 3, 59, 34, 4.36200000, '2026-09-06 01:29:30', 'CONFIRMADA', 'DEPOSITO'),
  (35, 9, 2, 69, 35, 0.60290000, '2026-09-06 02:13:04', 'CONFIRMADA', 'DEPOSITO'),
  (36, 4, 1, 50, 36, 0.02679000, '2026-09-06 08:57:51', 'CONFIRMADA', 'DEPOSITO'),
  (37, 8, 1, 65, 37, 0.06602000, '2026-09-06 09:53:24', 'CONFIRMADA', 'DEPOSITO'),
  (38, 9, 1, 68, 38, 0.06326000, '2026-09-06 12:19:38', 'CONFIRMADA', 'DEPOSITO'),
  (39, 9, 4, 70, 39, 858.70000000, '2026-09-06 12:19:56', 'CONFIRMADA', 'DEPOSITO'),
  (40, 1, 1, 41, 40, 0.08296000, '2026-09-06 12:57:21', 'CONFIRMADA', 'DEPOSITO'),
  (41, 12, 4, 81, 41, 1361.00000000, '2026-09-06 13:01:57', 'CONFIRMADA', 'DEPOSITO'),
  (42, 2, 1, 44, 42, 0.08194000, '2026-09-06 16:04:30', 'CONFIRMADA', 'DEPOSITO'),
  (43, 6, 6, 61, 43, 28.65000000, '2026-09-06 16:57:47', 'CONFIRMADA', 'DEPOSITO'),
  (44, 19, 12, 114, 44, 17260.00000000, '2026-09-06 17:58:48', 'CONFIRMADA', 'DEPOSITO'),
  (45, 8, 2, 66, 45, 0.96490000, '2026-09-06 18:07:17', 'CONFIRMADA', 'DEPOSITO'),
  (46, 7, 7, 63, 46, 127.60000000, '2026-09-06 22:37:54', 'CONFIRMADA', 'DEPOSITO'),
  (47, 17, 1, 100, 47, 0.03286000, '2026-09-07 00:21:08', 'CONFIRMADA', 'DEPOSITO'),
  (48, 16, 4, 97, 48, 2207.00000000, '2026-09-07 01:07:29', 'CONFIRMADA', 'DEPOSITO'),
  (49, 10, 1, 72, 49, 0.00893500, '2026-09-07 04:11:17', 'CONFIRMADA', 'DEPOSITO'),
  (50, 11, 4, 77, 50, 1359.00000000, '2026-09-07 04:48:22', 'CONFIRMADA', 'DEPOSITO'),
  (51, 3, 3, 47, 51, 63.31000000, '2026-09-07 09:10:39', 'CONFIRMADA', 'DEPOSITO'),
  (52, 14, 2, 88, 52, 1.89100000, '2026-09-07 13:09:34', 'CONFIRMADA', 'DEPOSITO'),
  (53, 12, 12, 83, 53, 4186.00000000, '2026-09-07 23:03:23', 'CONFIRMADA', 'DEPOSITO'),
  (54, 20, 20, 121, 54, 909.80000000, '2026-09-07 23:41:47', 'CONFIRMADA', 'DEPOSITO'),
  (55, 20, 2, 117, 55, 6.43700000, '2026-09-08 00:32:04', 'CONFIRMADA', 'DEPOSITO'),
  (56, 16, 9, 98, 56, 6012.00000000, '2026-09-08 04:52:13', 'CONFIRMADA', 'DEPOSITO'),
  (57, 14, 1, 87, 57, 0.00777700, '2026-09-08 05:11:56', 'CONFIRMADA', 'DEPOSITO'),
  (58, 13, 1, 84, 58, 0.00652000, '2026-09-08 05:19:18', 'CONFIRMADA', 'DEPOSITO'),
  (59, 10, 10, 75, 59, 822.40000000, '2026-09-08 12:52:28', 'CONFIRMADA', 'DEPOSITO'),
  (60, 6, 19, 62, 60, 24220.00000000, '2026-09-08 13:52:02', 'CONFIRMADA', 'DEPOSITO'),
  (61, 15, 15, 93, 61, 5323.00000000, '2026-09-08 13:54:52', 'CONFIRMADA', 'DEPOSITO'),
  (62, 9, 9, 71, 62, 13090.00000000, '2026-09-08 17:55:59', 'CONFIRMADA', 'DEPOSITO'),
  (63, 17, 4, 102, 63, 16430.00000000, '2026-09-08 17:56:09', 'CONFIRMADA', 'DEPOSITO'),
  (64, 15, 8, 92, 64, 1637.00000000, '2026-09-08 20:05:09', 'CONFIRMADA', 'DEPOSITO'),
  (65, 18, 18, 110, 65, 336.40000000, '2026-09-08 21:49:53', 'CONFIRMADA', 'DEPOSITO'),
  (66, 18, 11, 109, 66, 32.67000000, '2026-09-09 02:56:08', 'CONFIRMADA', 'DEPOSITO'),
  (67, 20, 10, 119, 67, 11130.00000000, '2026-09-09 03:48:26', 'CONFIRMADA', 'DEPOSITO'),
  (68, 8, 8, 67, 68, 1612.00000000, '2026-09-09 07:13:46', 'CONFIRMADA', 'DEPOSITO'),
  (69, 11, 3, 76, 69, 17.42000000, '2026-09-09 07:15:43', 'CONFIRMADA', 'DEPOSITO'),
  (70, 5, 18, 56, 70, 2116.00000000, '2026-09-09 07:15:46', 'CONFIRMADA', 'DEPOSITO'),
  (71, 14, 7, 89, 71, 330.00000000, '2026-09-09 12:09:41', 'CONFIRMADA', 'DEPOSITO'),
  (72, 16, 16, 99, 72, 72600.00000000, '2026-09-09 17:08:08', 'CONFIRMADA', 'DEPOSITO'),
  (73, 3, 16, 49, 73, 31630.00000000, '2026-09-10 04:10:31', 'CONFIRMADA', 'DEPOSITO'),
  (74, 18, 10, 108, 74, 1350.00000000, '2026-09-10 05:54:24', 'CONFIRMADA', 'DEPOSITO'),
  (75, 20, 13, 120, 75, 1409.00000000, '2026-09-10 08:08:19', 'CONFIRMADA', 'DEPOSITO'),
  (76, 16, 2, 95, 76, 4.17900000, '2026-09-10 09:06:43', 'CONFIRMADA', 'DEPOSITO'),
  (77, 2, 15, 46, 77, 24290.00000000, '2026-09-10 11:12:06', 'CONFIRMADA', 'DEPOSITO'),
  (78, 11, 11, 78, 78, 204.10000000, '2026-09-10 14:26:47', 'CONFIRMADA', 'DEPOSITO'),
  (79, 16, 3, 96, 79, 39.54000000, '2026-09-10 18:00:55', 'CONFIRMADA', 'DEPOSITO'),
  (80, 20, 1, 116, 80, 0.02736000, '2026-09-10 19:19:08', 'CONFIRMADA', 'DEPOSITO'),
  (81, 13, 6, 85, 81, 13.70000000, '2026-09-10 21:50:28', 'CONFIRMADA', 'DEPOSITO'),
  (82, 9, 9, 71, 82, 1730.00000000, '2026-09-12 09:48:47', 'CONFIRMADA', 'DEPOSITO'),
  (83, 7, 7, 63, 83, 51.04000000, '2026-09-13 09:28:38', 'CONFIRMADA', 'SAQUE'),
  (84, 12, 4, 81, 84, 5998.00000000, '2026-09-14 00:33:03', 'CONFIRMADA', 'DEPOSITO'),
  (85, 14, 14, 90, 85, 96.76000000, '2026-09-14 09:09:09', 'CONFIRMADA', 'SAQUE'),
  (86, 3, 4, 48, NULL, 1308.80000000, '2026-09-14 11:48:19', 'FALHA', 'SAQUE'),
  (87, 10, 3, 74, 86, 6.16100000, '2026-09-14 12:33:40', 'CONFIRMADA', 'DEPOSITO'),
  (88, 12, 1, 79, 87, 0.06094000, '2026-09-14 22:45:23', 'CONFIRMADA', 'DEPOSITO'),
  (89, 7, 20, 64, 90, 3516.00000000, '2026-09-15 18:18:15', 'CONFIRMADA', 'DEPOSITO'),
  (90, 12, 5, 82, NULL, 3757.60000000, '2026-09-16 02:54:44', 'FALHA', 'SAQUE'),
  (91, 18, 2, 106, NULL, 0.28616000, '2026-09-17 00:04:51', 'CANCELADA', 'SAQUE'),
  (92, 1, 14, 43, 92, 600.40000000, '2026-09-17 02:22:42', 'CONFIRMADA', 'SAQUE'),
  (93, 18, 1, 105, 94, 0.01517200, '2026-09-17 08:59:02', 'CONFIRMADA', 'SAQUE'),
  (94, 20, 13, 120, 95, 563.60000000, '2026-09-17 23:10:43', 'CONFIRMADA', 'SAQUE'),
  (95, 12, 12, 83, NULL, 5874.00000000, '2026-09-18 11:41:37', 'FALHA', 'DEPOSITO'),
  (96, 4, 1, 50, NULL, 0.00914100, '2026-09-20 09:53:32', 'FALHA', 'DEPOSITO'),
  (97, 10, 1, 72, 98, 0.00507800, '2026-09-21 14:22:37', 'CONFIRMADA', 'DEPOSITO'),
  (98, 16, 2, 95, 99, 1.75800000, '2026-09-21 22:06:57', 'CONFIRMADA', 'DEPOSITO'),
  (99, 11, 4, 77, NULL, 1834.65000000, '2026-09-22 04:10:24', 'CANCELADA', 'SAQUE'),
  (100, 4, 17, 53, 100, 39.39200000, '2026-09-22 23:23:02', 'CONFIRMADA', 'SAQUE'),
  (101, 2, 1, 44, 101, 0.06094000, '2026-09-23 14:19:52', 'CONFIRMADA', 'DEPOSITO'),
  (102, 2, 1, 44, 103, 0.01015000, '2026-09-24 16:32:37', 'CONFIRMADA', 'DEPOSITO'),
  (103, 13, 6, 85, 105, 1.65300000, '2026-09-25 03:31:41', 'CONFIRMADA', 'DEPOSITO'),
  (104, 19, 12, 114, 106, 6527.00000000, '2026-09-25 16:15:01', 'CONFIRMADA', 'DEPOSITO'),
  (105, 6, 6, 61, 107, 9.92000000, '2026-09-26 00:42:23', 'CONFIRMADA', 'DEPOSITO'),
  (106, 6, 2, 58, 109, 0.14650000, '2026-09-27 00:17:08', 'CONFIRMADA', 'DEPOSITO'),
  (107, 5, 1, 54, 110, 0.03047000, '2026-09-27 08:43:28', 'CONFIRMADA', 'DEPOSITO'),
  (108, 17, 17, 104, 111, 132.90000000, '2026-09-29 07:26:44', 'CONFIRMADA', 'DEPOSITO'),
  (109, 12, 1, 79, 115, 0.01015000, '2026-09-30 05:03:21', 'CONFIRMADA', 'DEPOSITO'),
  (110, 17, 2, 101, 116, 0.29300000, '2026-09-30 13:08:05', 'CONFIRMADA', 'DEPOSITO'),
  (111, 13, 6, 85, 117, 9.92000000, '2026-10-01 18:25:41', 'CONFIRMADA', 'DEPOSITO'),
  (112, 7, 20, 64, NULL, 7959.60000000, '2026-10-02 08:24:33', 'CANCELADA', 'SAQUE'),
  (113, 16, 9, 98, 118, 1730.00000000, '2026-10-02 09:08:30', 'CONFIRMADA', 'DEPOSITO'),
  (114, 10, 3, 74, 121, 18.48000000, '2026-10-02 21:10:38', 'CONFIRMADA', 'DEPOSITO'),
  (115, 17, 17, 104, 123, 66.48000000, '2026-10-04 09:24:51', 'CONFIRMADA', 'DEPOSITO'),
  (116, 20, 2, 117, 124, 1.67362000, '2026-10-04 10:51:11', 'CONFIRMADA', 'SAQUE'),
  (117, 4, 1, 50, 125, 0.01071600, '2026-10-04 14:57:08', 'CONFIRMADA', 'SAQUE'),
  (118, 10, 3, 74, 126, 64.17640000, '2026-10-04 19:31:35', 'CONFIRMADA', 'SAQUE'),
  (119, 20, 2, 117, 127, 0.87910000, '2026-10-04 20:16:20', 'CONFIRMADA', 'DEPOSITO'),
  (120, 13, 1, 84, 128, 0.00260800, '2026-10-05 07:21:20', 'CONFIRMADA', 'SAQUE'),
  (121, 16, 3, 96, 129, 15.81600000, '2026-10-06 11:06:50', 'CONFIRMADA', 'SAQUE'),
  (122, 9, 9, 71, NULL, 5928.00000000, '2026-10-06 17:01:43', 'FALHA', 'SAQUE'),
  (123, 17, 4, 102, NULL, 6748.56000000, '2026-10-07 22:35:41', 'CANCELADA', 'SAQUE'),
  (124, 5, 5, 55, NULL, 6180.00000000, '2026-10-08 01:19:17', 'FALHA', 'SAQUE'),
  (125, 18, 2, 106, 131, 1.18734000, '2026-10-08 08:00:03', 'CONFIRMADA', 'SAQUE'),
  (126, 10, 2, 73, 132, 0.29300000, '2026-10-08 14:07:51', 'CONFIRMADA', 'DEPOSITO'),
  (127, 19, 2, 111, 133, 0.14650000, '2026-10-08 22:48:13', 'CONFIRMADA', 'DEPOSITO'),
  (128, 5, 5, 55, 134, 6651.00000000, '2026-10-09 03:55:45', 'CONFIRMADA', 'DEPOSITO'),
  (129, 1, 1, 41, NULL, 0.02417360, '2026-10-09 09:15:00', 'PENDENTE', 'SAQUE'),
  (130, 16, 2, 95, NULL, 2.37480000, '2026-10-09 12:15:00', 'PENDENTE', 'SAQUE'),
  (131, 6, 2, 58, 135, 0.87910000, '2026-10-09 20:08:18', 'CONFIRMADA', 'DEPOSITO'),
  (132, 2, 1, 44, NULL, 0.02031000, '2026-10-10 10:05:00', 'PENDENTE', 'DEPOSITO'),
  (133, 3, 4, 48, NULL, 1308.80000000, '2026-10-10 10:15:00', 'PENDENTE', 'SAQUE'),
  (134, 9, 4, 70, NULL, 1999.00000000, '2026-10-10 13:05:00', 'PENDENTE', 'DEPOSITO'),
  (135, 19, 10, 113, NULL, 1073.60000000, '2026-10-10 13:15:00', 'PENDENTE', 'SAQUE'),
  (136, 4, 2, 51, NULL, 0.58600000, '2026-10-11 11:05:00', 'PENDENTE', 'DEPOSITO'),
  (137, 8, 2, 66, NULL, 0.38596000, '2026-10-11 11:15:00', 'PENDENTE', 'SAQUE'),
  (138, 12, 1, 79, NULL, 0.02031000, '2026-10-11 14:05:00', 'PENDENTE', 'DEPOSITO'),
  (139, 6, 3, 59, NULL, 12.32000000, '2026-10-12 12:05:00', 'PENDENTE', 'DEPOSITO'),
  (140, 12, 5, 82, NULL, 4434.00000000, '2026-10-12 15:05:00', 'PENDENTE', 'DEPOSITO'),
  (141, 12, 1, 79, NULL, 0.06408000, '2026-10-12 17:30:00', 'PENDENTE', 'SAQUE'),
  (142, 20, 4, 118, NULL, 1114.40000000, '2026-10-12 17:30:00', 'PENDENTE', 'SAQUE');

INSERT INTO `Deposito` (`id_movimentacao`, `tx_hash_rede`, `confirmacoes_minimas`, `confirmacoes_atuais`, `endereco_origem`) VALUES
  (1, '0x62c338966ec0125251ccd340aa744a0f128dbed24db4826338c5165a74f3c664', 12, 29, '0x11b15febe9f212031464161db8ff247fd5f518b7'),
  (2, 'c3a61ab43323df4a813ade53d32533c89bb82af16807979230f028f84190920b', 20, 41, 'T4BdKpgCKLB8yJG8sFMXoXA71scuGznsNV'),
  (3, '0xa71f003b6f303e4f3e549a918b472626004d8813da6c1cc3658cbdfb3e8d9743', 12, 35, '0x123ca41179c840691ec93b49fe0a77cac411330e'),
  (4, 'ee6880b3963ac821681fa3540ad17c79b9d4dae4361b3d3deca0a4da2e177dcb', 20, 26, 'T9mvMuYMsQk3f43uqcG3EKQJdFNAgzVN3Y'),
  (5, '156f4c273faf2185838fba54a6a654c631a32e04efb42d5288d3786aca8d41ba', 20, 28, 'T9DXUaNubpxEKw9uYNsvQS3rkErwHeTxxm'),
  (6, '0x3240d82f2300a4801ea384705920091af999c0f2c8ce738b738a704a992523f9', 128, 128, '0xd8447c3d5acc9a0e26b797cc7ce11d93e7bd9b4c'),
  (7, '0x10b8daca9c2bf68364ea635c78ecc08138d2582be87165f1d783175f24f5875c', 12, 32, '0x409518df0234a3afe8c815cf3d82dbd071e82fa2'),
  (8, '0x6856090a92e7b59d62524ef5d5f122ff88db3555bf12e7c5283aa8d00455658a', 12, 25, '0x17c84f1bfaa802a0f75473362f11bf8f3dd638b0'),
  (9, '591e608da5716a0aa8e19b8767093d992650edb7c8c19d2f81829c1db84d2f6b', 1, 8, 'cosmos1gjmanh7d08m7akfc6lkntpeeafcgzymr46dda9'),
  (10, '3474b12f74c76cec91fc27950fe83cbaf4b8fcdfec78830567b2d7b99d886659', 15, 38, 'addr1q7wn88p4v2c6gf757jqjmnz75vlwfg0tjfcljjsphz0p00sa07f7m'),
  (11, '92ab6d6a95d91c53a9ff34f9c443154ab20474a87a939db4a6587d729fc8582a', 2, 26, '14HeyLw8vrYGvPYuijB1X825iERBY1xDr3mLRqs5pqsmaUTf'),
  (12, '50545114f2a9fb195206eebf74e2013e3a9d6b190d2e4b480dd707f98a620b26', 1, 10, 'FEAZO77HF5ITJXYQOMXQWX2LA5NM4QUI3DIOKVMVHUNQI3RYTKTL6OPM33'),
  (13, 'ebbff04a482648691e69493b8d5e5bb91b7e6f800491991f8326f92a0a03f293', 20, 43, 'Tx5ETwqAKfwF9YgRr2D4ckopvPVSuysyFD'),
  (14, 'fc18c85feb3b2f8f5feb744db37b09f57e76bb79634ba1544ffeecacbb9e55bd', 3, 25, 'bc1q36jjmcpqauj8ufx4hvmanwdqlz4cvpmh9jp7rr'),
  (15, '361be3fdbc311cd5679aa25e5160474af1e90f80ef54ae46f67242c026809bfc', 3, 14, 'bc1qwz259r4aeen7wyswlrsp246qeys6865dxf6ph7'),
  (16, 'ce8a6f1df5419f52efd06f48c6edf7ea6085ff4154d8306a2f196bbc7400224b', 1, 2, 'cosmos1rkz4syw2qxtj834emxv9ru8q7yn2xnwd8saleu'),
  (17, '3fc822affc733bb34c48da77fb440feff4841c51a78a8e32325be7c0e6b95240', 3, 19, 'bc1qh290sl987rathnch74tk4ygzk93t7wuuxrdr3v'),
  (18, '810957eded791d02c8e4f01b4adae0b4a93a6e827f2157750f33dc88e5dd0690', 20, 32, 'TEEqG9F5grRqX3XiJwHs37bXbMeY2yBvmf'),
  (19, '54b4e1814d88a939b0a8617606565dcebef7e3346b43f1dbc8983ac2a6fade54', 3, 11, 'bc1qj5g9n9zn6jyglaqsxwsrfp3fq5t72nz87pru3q'),
  (20, '9e2a6574e9f89afd18c5e5396d2b1d3e439db91e5335b271125a79a20ac5bf05', 2, 5, 'tz17Z3z68C4csqGt88Kki3Ljt9GkmhU8iSmL'),
  (21, '263d3bd36d836912d90b122db7a80b04a4aca81aa8ed67bb6a31baaf85764bcf', 3, 6, 'bc1qkvgnqrsplsm4dpnku9ralqzgc8jzpqh7g3v6a6'),
  (22, '0x268a81e864684fa2545318e0be7cbe0068f31f4b03220d72e75369857fa80c3f', 20, 22, '0x20b5f3e868e38bffc1f7143db4dc0b411496f399'),
  (23, '0x360c6d5ff013e5c2f3ebbd1e0893907a54b5cb6db813e20b5a384a21be1866ee', 128, 136, '0x3e019e9ba1c2122f444cb968276dbbd96cb3879c'),
  (24, 'cf2003de42b5537cfdb33a1a808b0298990500d41479484d71205aeaa5ff2fe4', 2, 4, '1yqbGLXqBuC1iDSAsYJkri4syVqFuZmUzkoSzGvJpUBK27aa'),
  (25, '0xa10d4a96fb28b435d4c6b2c0477754a174f1e6d27a53e68d5b5116f128173074', 12, 21, '0x607027190e76d1264b7bfe67cc3fedeb08ca424c'),
  (26, '0x69f2440e0e8c41d7d808d7a6d043de708afbe91d3faa751a73218aeabc0fb835', 12, 13, '0xbcdbe80fc1911f77ce731c8e815097b44a364d30'),
  (27, '0x62a8d46e9cecb2956f61b5ccdc7d8c1f19f937b03f14d4e5e9b19bbb1d8b06b4', 12, 22, '0x97b993cc7025a32f57b2cffd76da1c3751ed93e6'),
  (28, 'b6c4060934fe70e6aef3acc58c670540f8e12e63c0f83ead4a0cb236b45c30d8', 20, 26, 'TNLyBE8rNACUaDkAu2Nm8fWQQCmCxvB2yK'),
  (29, 'e95722e8584abb7e91e201d51ba78b78d697e5cb07b31c8bc67d801d73aa30f9', 32, 56, 'Th9brFMrxEpAQ36YUnQXAwhvF8QVAPP9H7izcfPfdNNb'),
  (30, '264e4962f33e385edd7a366bb7fce90f5552777555140d2e645d7ee44a267448', 20, 26, 'T9dV1QNkPonQcpTHR4nNFEi5xVyJ55bi8o'),
  (31, '0x80e7e4eaa1c308b28865dbba9b9af4e7ae694f9a32fc29508d4e35897b524eb3', 20, 26, '0xb2f5919666e0dcd090acdf960d422f2b31c9f912'),
  (32, 'c875defd724233250d0f227b8d1787d6e9528fe2439f56139659d54b5bd5a6ce', 32, 35, 'Qmyir3CRjJf7NA1NrHUYYoUbtQq2Ecbe3PLbz5xi8FEQ'),
  (33, '0x7d3fd21249a078b379fd7cc72507288c93208b724befc303dc031c275cbcd0c1', 12, 23, '0xdb6a8d338f333d625f5f283a339d56ac1ab3435e'),
  (34, 'c7f74ea3906d2574da769bb60b6ae40c40765d2a10b151ab3f9ff7dfbd982e04', 32, 49, 'CthKdeD4okUrKNYn58i6kMYameSBVFB8kztjiLrBAjP3'),
  (35, '0x68ef50c84173901f32b4939d095b43bc40f9a7ac5dab4812261c3c4d4249ab5e', 12, 36, '0xb658861175c85229bed21a8cb1fdcff2b8a9ab7c'),
  (36, '0c25cfe42dc36bfb12e0be505640e3f811411d05ca4573dc9735649da0fbc944', 3, 14, 'bc1qxe95sfrjlghj2np2x9tu3cf8xc6tcmgdq9xhq9'),
  (37, '279e7df4bed60bf833e058f564c4f88eb2f2408d71d89a1759bb9bee5044f5ae', 3, 18, 'bc1q3wd0jn5pqgat5ll4pqk8petrywd9k5vncjszum'),
  (38, 'f51971754392e603b9ca1aab1159f4dd5acb4e07011380a399b22d609d1a16d8', 3, 23, 'bc1qlej0dl0h8fslw3her7aetvufenw6gxruw7flfc'),
  (39, '49abe51fcbc8ed12921676b5288f242ee40d70d05c9b790cd0fc7634f81d96cd', 20, 40, 'TReLKgWVsonMEw2hMHZD829iEtqo8Km1Dy'),
  (40, '16a9c51c8f47823c2699d32555edd53b9a1e3c4b7d76ed20887df97c6dfa6de2', 3, 7, 'bc1qmmxcd25fv0whdnmx26ckdx4trqxlzllq9lqtw5'),
  (41, '281930f80df0c0b94035041502f50bcf7580bfa4efd1bfcd8cea773af066a5ff', 20, 21, 'Tng5BPdyXrMc3cvjc45mybYi1DuZxSZacC'),
  (42, 'fc77b3b4c0cbd86f287f100b93f5e05fecd63c06e36af022b22ec6aaa282499d', 3, 28, 'bc1qk2s3eyd2j538ghtrqf8q6sru876r5s3mx0sa0q'),
  (43, '0xe7b6c3c8faf39f892f24fbaf1b2e75d1332a52661a911c9ce8fb9d4e6b4ea2c7', 15, 29, '0x019b6eb73776892982a4cec023465e8bdda7c35b'),
  (44, 'ff6b80a3d143b2c1a0a4969715c92ac374b2381870d37ffedd14cd46ea35622f', 40, 48, 'D8qr7uy84wekfn9wLDJqAmUBJtRnUGeEA1'),
  (45, '0xcc3edc88bc25fd2375ef5181bf36c0b28e726ccbf40a1fd1ade4ee4ffcbef1d9', 12, 35, '0x1feb66e41fd804bc939684de9e863db5139d4fec'),
  (46, '0x337225ede7b6cc4744f8141f765bc8a21d9ec125765732e6df26bd9b66784195', 1, 20, '0xe9174fce5052badb448bede877637299a15d0815'),
  (47, 'bbc2c17f978b02ec9ca8a6161e8dc18b7b6fe68af7c198a758fae73e3d42f72a', 3, 23, 'bc1qtlpdevhgew0vns6u8e4cvutkjthqkfah7wlk8a'),
  (48, 'a0dba053e1528847bd771cf9ddab9e958beb7e3c9184d1d20ce06758fe0cda4d', 20, 41, 'TcB8qXxLGQEVmJQxpvn6NNm829jvhk9S5e'),
  (49, '6e3bb9ef355f1d25adb63b5be7df33914e2106930be3a7adff85f5457990ec69', 3, 6, 'bc1q5j8g4lcy43qhxn7jwx348rd9gy4zh7us6tnssk'),
  (50, 'c55dc952fc1ba893d347e519cd7dd15998809627a4ec9a0965cc29b37320d56b', 20, 39, 'TfVsVkfE52JuvYChbHw61xxrhvWYmfhJKY'),
  (51, '3bd5d3bee7e51fd38ce97d718945641b52fa6971368efb61149cca1e15f12f66', 32, 47, 'iceB87bDVWNQAZfAkmQh5LYGBiuWFA1xkfUPMp3rknGX'),
  (52, '0x780ab355878af3ae4d909ca9e40fddca1d4d11dc613696b99adf5d2f17dd2576', 12, 30, '0xa810fe5222b67a9537e86a889a5ee0e181663e7a'),
  (53, 'b720d995b1d4eb5272018cee2179ec203f0027762ad664b01200427908a78371', 40, 48, 'DRHF6FrCfDbqY2HrjcDggY2eEvXHftUH8e'),
  (54, 'd4fc22096b0f09c65318b848273d938033ae980ed8dc3a592f9d962b0af8cf78', 2, 25, 'tz1CdfEmubSxJ5GVYSrXZRL6BmYndfokpc29'),
  (55, '0x444815259d3e8b3cfa7f26c2945746aa22c76e62d64d13f46ab387cc75c77e8e', 12, 15, '0x6f5a2f34e711cd4f1138993527c1f8f1af441f98'),
  (56, '0xa1a2b99905024c22a6a5b45fa1156d227b472e1a6d467f84a51537c1e9157802', 20, 34, '0x9b51feec66c6be0af68377a914ca0b5fc5bd2e79'),
  (57, '4607fda59d5439b02b605c0dd251c6cc01bba16406a2953dbf09bf7c287fdb3b', 3, 13, 'bc1q3p8apdrtdvcfjge4zzhvaq07jcuqxufswfh5kf'),
  (58, '150b2ab69762d3d7828c23709428856d0063533bd864507847aefade08f13cc9', 3, 20, 'bc1q7qma5xlgp5j3tprgw4wmg8x2dku04dt35m274e'),
  (59, '0x6489e9aa85c1e3a2a75ed419eb751a47e3c018d500062efc4732a350ff188cd8', 20, 44, '0x7fbdeae2c2516e1ed860b3b85264d33fb82427eb'),
  (60, 'eb3bc8f40558b64891050c4b24bdfaa28b3a34b7718a2b0e0fe28050633a6b13', 1, 14, 'ACTYKRAID5VHVTBPPNXX4OZ6HWNFNVS6O44XJY2UKY32PFICLIDCIZWR4F'),
  (61, '6decc66828648415e8da4a5189200680a8817e3c691a1e0542bd73c3f9c58c89', 1, 19, 'rvFituA4TGSEeZgNXwjf1WaoTWmmffcZuu'),
  (62, '0x8238748615613f50f563d5f49eb361a79d66084cdc7a277c53d4fd7ffbfb9a1a', 20, 31, '0x695ad0347e3f3803ddd2de958356133068b70f8d'),
  (63, 'fe9216e444278c3b584768214195027e719ce51bd00d524f5bc9b860534e1a0f', 20, 30, 'TbJE9oZN6TEa8RwsH7hHNPPVd4DQsSJpXj'),
  (64, '0x1b5d63e5f652fcbeddd359297a8552c52e11e1d5dcfb07ed60912f1526866a09', 20, 26, '0x6692600caea2badf72b3c192fca61c86ad688c60'),
  (65, '6fb3df3c495faf0e532af3d5cd934b4771217c3f66b4f104beb32bc380137e57', 3, 12, 'f360e17a9c79a8010f453f7a7016645f847aca60e2603c1d0540ed6524e04000'),
  (66, '5008f76e6cebc1c31ca631ca22261e3a1a9fed773d36b4c678a655f697fb7b89', 6, 25, 'ltc1q4afac7xzgaf4vznnpcfzfrmzpmvthswqjw9629'),
  (67, '0xbf476c837162119d622544cc3e78ae06b6ce870684a445636f326e6d2fab3204', 20, 32, '0xdf9b3fea45b99332949cf7ca0774d4cd017d6224'),
  (68, '0x0ee0496da2efdf10f10ef866d135154a63550eb8c708cf17d985dcee974f7dfd', 20, 30, '0x36a87f5b1130ad4d96ebc6dcbdc95bccaac1288b'),
  (69, 'bd00af82d948f585c4b7e301b6de49ee772d69295b72880825e648bbd36e8cd7', 32, 36, 'dhTeW2ce9nPxfHXGMJgqp4kSM7sGghVQAh36FU9Txmj9'),
  (70, '02c289aba301669690f2729127c2f8169fb7936fff9485c589fd6516469b9aee', 3, 23, 'f5d6dea49dceb669de028d6df117b3eb84dab7f4043f7fce6c8d20843743d6c1'),
  (71, '0x17d6b2f225e04c4fa8d29154229b648542b66a2ac3408025892f941d2d789a90', 1, 14, '0xd543aba0c8b63850379edd11f668a4f9c2d193e3'),
  (72, '7fb5e3b5d794e68f198d2ef29b98df66edc385599adcb2ab5bc7a726a8fc7bca', 1, 15, 'GLBJPHUENJQ4GAIUEKR6DLBG4YJLWCJ5WJ5GO5QIEIRL4OZNOUAZXPDH'),
  (73, '274833d93d1a7fb8ffbaa09485e1bda73d077091c9616f16792470b07c4343cb', 1, 3, 'GCMLMY3CJ32M7TEVXOVYUKVX3T2X74ELCK2EGXOVDQTXFK3HSSRMDEOY'),
  (74, '0x9fb0038f1867a9a8bf9deb98781c0df83df8cd26b16e440f5886487cc05406f2', 20, 23, '0xdb8c17d18866fcd9fba744d6bef41a336c62648d'),
  (75, '72c6967767aef259b5338ee727dba331c0e629f821720994e68b75e890d242ba', 15, 32, 'addr1qrunpn9tm8npympmyzdejdgg0kg8x6qdpl6rjedu5ljr2gdvhajsh'),
  (76, '0x33c34f1ae81ab2969ec5f8f543a873ad591113ec0c758e0fc0fd05d37eb05f43', 12, 24, '0xaaf6db5d98d931ecbfedec75239a4c504483a256'),
  (77, 'b3876e68a9f2f1ee168b28f048587ffe9f3ab509b34a3f39197de1a8b6a53326', 1, 4, 'rH9fXdswHbL9g5RyT1GQPC1gqXirsjzhAm'),
  (78, '96da0db487396e941de18afce933339b0cbc175b52b48a51a670e3878106b74a', 6, 14, 'ltc1qs5xfmuzr7zy2pz0c95tt94hczhqn9jq09c4wu8'),
  (79, '95722a07c34e4d72df2e729d135297a166f999eaab6adbba604fa20f4d6cbd1f', 32, 50, 'L2x9esEjKebiPCDXNo2ThutSwamRnzVjKrq7SWHVgELf'),
  (80, '3cca12b6c7aef9d3bd8a6b5e962dd9c3f67c0705b62b53c886056cc67fd757ee', 3, 17, 'bc1q0p6s9tmccf3vx4tqt6xqu96n855taf4segdhxz'),
  (81, '0xb763abd2efc87445c64e3ca868fa9566dde0ece6f48d18b96f5be9852d239c26', 15, 32, '0x7a6177b13c1954b1fe5e2900d8a1e8c42f66b9e1'),
  (82, '0x5b4b41f0f4d583d2b35c0326b18f70a128cce1dedd27c4d33705dcf0d0013ca0', 20, 30, '0xab069c5e18f9d5f141656fb0cd4cd55556a0d0d9'),
  (84, '7f2dbb5b1ad13205e843ca7666e68432f2a403bd972ebcc7fac7c4bfc7c55842', 20, 41, 'TQAbF5b3bvKM7cYfWTH3LpmkmHBMjg3SGU'),
  (87, '1f43791372c7bdd50671e6929b629d15eb5558d23198a962e0acee69b0e59e20', 32, 33, 'MXYSoizYdkNP54NF7y2hmN4Ci9w74skkZg6iAdDN3ogo'),
  (88, '898fc18f61798c53791fe3773d23135333a6a4f80e0e203b52ae007ed1bdcd21', 3, 12, 'bc1qhg8m5xqrup9uky8v8cg3uakh99dnpalc0vsx0g'),
  (89, 'b73128b18fdf14ab6f048ecb540a2b22509a81161fdf0a7202a1d35a648d4f26', 2, 14, 'tz11wiD9eYHnZJzABk97yUxMWAX3C8eYMb88'),
  (95, 'a65350e9acb49dd46b061afc3aed9ae668b56e43edb48588a39c3ffde7756f53', 40, 0, 'DLRcUK7Cgopm1BK7VU6sSwR7uqJXTP9WNN'),
  (96, '33473d5eeec160cac186c900cfc34cb03f26c92f51b54474ef9ce443d1209035', 3, 0, 'bc1q5n23rkuznel8u76uffkmcjljha5k2e3eksavzq'),
  (97, '3e7d158c532e49a345cdf10241f21e86a9e401676078fec48ad3ba627c717f20', 3, 23, 'bc1q79e80vwfsex9f88xxpdhaesr8axrp6h26jvh8a'),
  (98, '0xd98a57143571b8d4b18b83f73637e63f763ec208233dc83741fae4557ef301d1', 12, 21, '0x72bcf25b4c5b6c9a7cfb542fc460ae9ad9edda94'),
  (101, '171d0b23a3123fe7452354787b272691b460a1579915f9acdb82e34b21262794', 3, 17, 'bc1qclwxadqe6unk2tw9ahfpgzjzkd97yut48t9cku'),
  (102, 'c505a6a98dff72e20f3afab044a5456060dcde3c14425042ff1601ba80e97ebc', 3, 11, 'bc1qgjuwr7eju3wfpy5v6h8qgfyrrqtv84k7u2sg6r'),
  (103, '0x6b1de1500adbe7b06b34c39a469d8184bd8b1c409a8382cb9f9a689a445f4cd3', 15, 28, '0x7c0f714a25835837e82e983393f0da4073af7be0'),
  (104, 'f0286af79c0ab767fde2ff5cc25bac13d5bcca72d2d75c030b39293c92a3314f', 40, 47, 'DHMUsVavV93d58nXTpjuDmvGTcASP83beC'),
  (105, '0x1eb29e642dc2362bc707ae2b1a7ba1a68382dc7f8a7636bcba41a58aa6f53166', 15, 17, '0x1967a458a1fe93878d2186589dbe2afc681e77ef'),
  (106, '0xcfa30f3ff4df864e2774441d324c38131db17133a7156bb4f7513abcce90c415', 12, 26, '0xa8bdbec96a1d580c071533a958943456ad410500'),
  (107, '9022736e263c80aeb4549cbac4f260979670851f803edfe310d0dad2346474b3', 3, 27, 'bc1qm76j6hpc2q2qm0vgfekz5q03ls0s7c370ke4zr'),
  (108, '346920e171e68a5a8bffdeea3c1a1755baadacdd46f18a47a6449642874a5964', 1, 9, 'cosmos122y4a4qt7h0u4wg6zc060jtzqz7nu8spzqfms2'),
  (109, '44a5d1824d898d072371bf660c3f057c93a06c178fc0780b030360971df40ce1', 3, 22, 'bc1qeks4wg0jv84ms4afasjd4zfk378elmm2lx9y5n'),
  (110, '0xbcbd896ad9574429a1e064f39a0dd41a9404b25987145001c0872ec5467fa337', 12, 26, '0x03503580e260f97d84c538698606064a2c20041c'),
  (111, '0x1bffc37e168823abc2777b9b146a2556aedfabb8560f0d654d694e6fb4c80141', 15, 31, '0x082561b859828a1a5e1af9794e619a628200f53c'),
  (113, '0x55a1b59feebb1d193b272b683080baa70761fb72f6bccb96a9168c1c5e1f87a8', 20, 37, '0x184dda283297b6551eceac021b72b21365a73635'),
  (114, '5a2ddaaf326151db2a5110d16a024857a0b3d0c4544a4120b79b3b71fc2d3a47', 32, 55, 'B6Dqdieoq6r9hfZzgHyTncm84LkUCNvFsHY6XhMpEwNc'),
  (115, '29c978d195483b759389726ac8e747470bda70736a50fc3232c51f9addc1df35', 1, 25, 'cosmos1qd98t0c9a2rt3ldeyjxlgpzs9uh7g0wkcd69nw'),
  (119, '0xa673c09db24c5085805ad15744e8a3303eee8ace8ebda6bda33a278948055f75', 12, 17, '0xf34f1e2d9f48f9efae25975414b86f4192b7904b'),
  (126, '0x00a9f03c6dd667edfd499e4d43d35d24883f7d2ef314e5be711bf4bb3e219d37', 12, 12, '0x49571dc90fad48a5682b994a54ecc9aa4d1204e6'),
  (127, '0xaa8baca6318af2f4e5f9d4c53b699f42cf7a1da301a0788d0931079c3d5dafad', 12, 18, '0x9a54a551edbf129d6f0b352920e360afb836bd69'),
  (128, '0xa6fc4c3a59528277858e5a992263016ad7a4baddbcfa0f645459b50b5fa89010', 128, 140, '0xb295e48f2c34dd51d2525ffee6ba223d45258dc7'),
  (131, '0xeed3eda565eff593c7d2c9e102ef23b4fbc41b304418cdbd8d7c9534e4488cab', 12, 12, '0x746b93146c51b075c93b25447c2fa00ce3435652'),
  (132, '1857a7f9812d6762b956f8e1af9e33716a9d3579d1bb2748327277dc2c39d8ae', 3, 1, 'bc1q2ztt4r9pc8ktd7ys7ullspmwawpzuxk9wsu5v7'),
  (134, 'b585fb085574cfbed5733da191766624b426ef900a0e9282bf9a04a07384de57', 20, 5, 'T6SPhxoVkMBGBgvdPtzZqr3vw4ercWzkB5'),
  (136, '0xb2d697518d2368c3d809d94a3007d4991fca2a266475d2d9a9892510353066c8', 12, 0, '0xb84b52621c89b9cfd69a7942b052bb7d76f4374e'),
  (138, '363d471c704782d6745e750f22e1b966f7f6b361c6f05b258cae5680004f0442', 3, 2, 'bc1qyv0lxe7qg2u5zya0kxusmg2yhf0rkguy5pxkm2'),
  (139, '330f86fd2c58b2252cb044714fd635d0544b7eb802a490e1155d7d1b077dbbb4', 32, 30, 'c3yGTxMCEaQt5iYfH64WDNRedWsNYsdEyUb7kRk6mGdY'),
  (140, '0xfd39bb602f6e3cf9300f803af07972fb9aec1f624610f5747e3be1db72db3bb6', 128, 125, '0xafe39e64abf751bdff92362b515f1823a65ba3d2');

INSERT INTO `Saque` (`id_movimentacao`, `endereco_destino`, `status_aprovacao`, `aprovado_em`, `motivo_rejeicao`, `tx_hash_rede`) VALUES
  (83, '0xdc7427a7fe002d16bc278366c8706323c235db4b', 'APROVADO', '2026-09-13 10:12:38', NULL, '0x3cbdab51a38759f6e3e331a78ead75cb26490c9f1ae3572be4fd4a83357c83f2'),
  (85, '1S991rNaihgpYch6twaZCWDuA44y7qszGiJUsxXvfxAJKiN4', 'APROVADO', '2026-09-14 10:21:09', NULL, '807118fd433b4371531997ce4cad8e855caaf2fd4df99d9c491f088ff62abdce'),
  (86, 'TTSiqokj2ey1M9P6gN6gJBqZLGUi7BEu9K', 'APROVADO', '2026-09-14 12:21:19', 'FALHA_REDE', 'f16e27dbee947ab3b9ab17301be131c472a7d91945067e3b6777d28fe5689236'),
  (90, '0xe4569f0546f75094e080174f9f580478c919c8ae', 'APROVADO', '2026-09-16 03:50:44', 'TIMEOUT', NULL),
  (91, '0x5cf9356a2f4fa2cdad21e78cd2006c87b99c568b', 'REJEITADO', NULL, 'APROVACAO_NEGADA', NULL),
  (92, '16iHUYFKzTeBWyNfPBWp4NM5SvE722QyWHm6JB3kt4h1c9v1', 'APROVADO', '2026-09-17 04:03:42', NULL, 'bd749b18d4405289deaa0782c23e86bf2a50a1f3c9d7c8c1f41d3ef6b05e5bba'),
  (93, 'bc1qh2uzwrprk2gd4nc2lan76ly82wr32kpujjutsj', 'APROVADO', '2026-09-17 09:28:02', NULL, 'acad38ed4b63fc3f2cc1e3f89c20b47ec8b60e75a938cdf3f15043a33fcad1b6'),
  (94, 'addr1qndhsez79ljdpy6u7crnnnqx7nxrjhngxpfq888nd5fy3a0lnzr4k', 'APROVADO', '2026-09-18 00:37:43', NULL, '41b342c1276b07e243c0946ba5869da4235ef653707a497849f17fcf6a4d4843'),
  (99, 'Te7n1uykiTtVPw6wDqQWuUKwbxKesku7Sr', 'REJEITADO', NULL, 'SALDO_INSUFICIENTE', NULL),
  (100, 'cosmos1tq8dauj26tplqc9xfezk5yfw4hxslzgp9jgvld', 'APROVADO', '2026-09-23 00:54:02', NULL, 'd02499e70fe868d2b9e8ada0667571f22e5ffc23ff16dd73cca9c2d8ba9b14af'),
  (112, 'tz13N8T8zEv2w9uyYVZUEo1qJdEWGrWKKmgM', 'REJEITADO', NULL, 'SALDO_INSUFICIENTE', NULL),
  (116, '0xc578369a8d0ac08dc3b2fb6ed8fc28b7d7ceb2e7', 'APROVADO', '2026-10-04 12:34:11', NULL, '0x8910678e88143433c2330ab975d39cc899231ea890ee985f5c78b65cc1f11446'),
  (117, 'bc1q57u02kuhlyx2967cf0yvsy4p9x0r6jed84fd75', 'APROVADO', '2026-10-04 16:05:08', NULL, 'c1d8317bdbd2f601cab408eeb25c1011dd07f451c826a66f6207e4485c1da19d'),
  (118, 'WcU37ww1AMt1SEAMsaFFYW3MsQTPuLEyiPrh2yMTWLHf', 'APROVADO', '2026-10-04 20:24:35', NULL, '986ce6358e468d2515fdcc67b267b70ab03fbf2f7957e5f6035badd85b520fb9'),
  (120, 'bc1q42nr92uxr6zrfsncf20wmnswv9ha6rm6mlw0u4', 'APROVADO', '2026-10-05 08:49:20', NULL, '1916cdaef653ff22b23c8e5e0f56949b7adf7db7e19f7be04d681b81e0296046'),
  (121, 'UMPFusbmAPj82B3EhRJvpy8tHtRiMHgbDY2ck582DEBQ', 'APROVADO', '2026-10-06 11:46:50', NULL, 'a6d005b8f1e385b61d774830afdbb103ce2e64acdaed109926666ef709c92013'),
  (122, '0x1590d7827a0f1656576ec7a9419222a9359c389e', 'APROVADO', '2026-10-06 18:53:43', 'FALHA_REDE', '0xb4bd7d0ecd01e494d8cf331bb0d337fd5fdecd7b8a306cb37d4250019f6cf588'),
  (123, 'TJy69MKtEwNcdu1bTLsh36qxZYNzejvn6f', 'REJEITADO', NULL, 'APROVACAO_NEGADA', NULL),
  (124, '0x8f91db5209d9688dd05670a3d80dd72b8a8b35e5', 'APROVADO', '2026-10-08 02:42:17', 'FALHA_REDE', '0x66b4bb9b031a2802aaecab8ddee7ea732931fdaa9c9ac9ac7cc85c6e6bd5d991'),
  (125, '0x3e654f3fc854e436e69a6b483da8b9b9c723320b', 'APROVADO', '2026-10-08 08:57:03', NULL, '0x0cad06ee772e6439b8841a63198e4bd17b5209bd73a7e3cdf4c0706a7a7026f4'),
  (129, 'bc1qze3n3x7wtkpuqsh8e2kmrkfkwqtd3hk0l385dj', 'APROVADO', '2026-10-09 09:27:00', NULL, '64a4734933647096ed711cd599d96387990150219a92f829b256262cbc3547a3'),
  (130, '0xf8bde1151a52f9bc2e1ef61921c5a2f59b8732c4', 'APROVADO', '2026-10-09 14:04:00', NULL, '0x174972cbca5dcff8ba19f172d0b1812aad6e48a4e556414fc512753b7d42cafa'),
  (133, 'TMB6GusNkTeHbNr5746UJCpB1sn9QHzCnW', 'APROVADO', '2026-10-10 12:05:00', NULL, 'dcc1d0d82307ab71e9ddab4330697c5757b6e7b34e1cba58d264ee73f2f4a7c5'),
  (135, '0x357c1efa02d70c47dd20e6802b5d17e048bcc74e', 'APROVADO', '2026-10-10 13:46:00', NULL, '0x8a987ed4571b7aeb9232e67ac26bf37ec89a53ad30f8ca55055165e60639eb9e'),
  (137, '0xcba03d5133e120402b78c613033064fef19301b8', 'APROVADO', '2026-10-11 13:04:00', NULL, '0x23bc84d517f93485d481b314023a85bf989363f6dc285a4a69010575d2c134a0'),
  (141, 'bc1qqa4dkefafsqw97d0s7hd2qnqdfjq5ahhkpvaqa', 'PENDENTE', NULL, NULL, NULL),
  (142, 'TKBeXhaa1SASdQ7VB1FetWsr5nueTrbJ8v', 'PENDENTE', NULL, NULL, NULL);

INSERT INTO `ReservaSaldo` (`id_reserva`, `id_saque`, `id_conta`, `valor`, `criada_em`, `liberada_em`, `motivo_liberacao`) VALUES
  (1, 83, 63, 51.04000000, '2026-09-13 10:12:38', '2026-09-13 12:14:38', 'CONFIRMADA'),
  (2, 85, 90, 96.76000000, '2026-09-14 10:21:09', '2026-09-14 13:19:09', 'CONFIRMADA'),
  (3, 86, 48, 1308.80000000, '2026-09-14 12:21:19', '2026-09-14 12:41:19', 'FALHA'),
  (4, 90, 82, 3757.60000000, '2026-09-16 03:50:44', '2026-09-17 05:50:44', 'TIMEOUT'),
  (5, 92, 43, 600.40000000, '2026-09-17 04:03:42', '2026-09-17 07:41:42', 'CONFIRMADA'),
  (6, 93, 105, 0.01517200, '2026-09-17 09:28:02', '2026-09-17 10:40:02', 'CONFIRMADA'),
  (7, 94, 120, 563.60000000, '2026-09-18 00:37:43', '2026-09-18 02:49:43', 'CONFIRMADA'),
  (8, 100, 53, 39.39200000, '2026-09-23 00:54:02', '2026-09-23 01:34:02', 'CONFIRMADA'),
  (9, 116, 117, 1.67362000, '2026-10-04 12:34:11', '2026-10-04 15:03:11', 'CONFIRMADA'),
  (10, 117, 50, 0.01071600, '2026-10-04 16:05:08', '2026-10-04 19:42:08', 'CONFIRMADA'),
  (11, 118, 74, 64.17640000, '2026-10-04 20:24:35', '2026-10-04 20:47:35', 'CONFIRMADA'),
  (12, 120, 84, 0.00260800, '2026-10-05 08:49:20', '2026-10-05 11:01:20', 'CONFIRMADA'),
  (13, 121, 96, 15.81600000, '2026-10-06 11:46:50', '2026-10-06 13:24:50', 'CONFIRMADA'),
  (14, 122, 71, 5928.00000000, '2026-10-06 18:53:43', '2026-10-06 20:18:43', 'FALHA'),
  (15, 124, 55, 6180.00000000, '2026-10-08 02:42:17', '2026-10-08 04:05:17', 'FALHA'),
  (16, 125, 106, 1.18734000, '2026-10-08 08:57:03', '2026-10-08 09:34:03', 'CONFIRMADA'),
  (17, 129, 41, 0.02417360, '2026-10-09 09:27:00', NULL, NULL),
  (18, 130, 95, 2.37480000, '2026-10-09 14:04:00', NULL, NULL),
  (19, 133, 48, 1308.80000000, '2026-10-10 12:05:00', NULL, NULL),
  (20, 135, 113, 1073.60000000, '2026-10-10 13:46:00', NULL, NULL),
  (21, 137, 66, 0.38596000, '2026-10-11 13:04:00', NULL, NULL);

INSERT INTO `SnapshotReserva` (`id_snapshot`, `id_ativo`, `capturado_em`, `total_devido_clientes`, `total_on_chain`, `merkle_root`, `status`) VALUES
  (1, 1, '2026-09-30 23:59:59', 0.82739800, 0.83980897, '35b7d48d6d1953d4932a9a320ad4f458668f392427b2ef055159f01915f88f9f', 'PUBLICADO'),
  (2, 2, '2026-09-30 23:59:59', 25.54870000, 25.88083310, 'aff05014df2d1d5f51924be75c9477cae8d6456811f872ba877fe3d984590ef7', 'PUBLICADO'),
  (3, 3, '2026-09-30 23:59:59', 275.31100000, 276.96286600, '5d78f2c0b6bd96182cc1613a2b0f76ee182f6b179bc270c7d2a613638304816e', 'PUBLICADO'),
  (4, 4, '2026-09-30 23:59:59', 60976.50000000, 61647.24150000, 'f39e758a5f71da737635e24377a20f7b865fa14b9bffee4a5f0b9effc3ee0f0b', 'PUBLICADO'),
  (5, 5, '2026-09-30 23:59:59', 24844.00000000, 25142.12800000, '173fb946a968b9c36807cac93b883abedc9f0b327d0108bba59eeae4149bf73d', 'PUBLICADO'),
  (6, 6, '2026-09-30 23:59:59', 53.92300000, 54.67792200, 'fe2eeda01c6fefac06eb8443e8654651b38f8920df2645e7e725427de0b4d118', 'PUBLICADO'),
  (7, 7, '2026-09-30 23:59:59', 406.56000000, 412.25184000, 'd7bd7cc06f3352ed2834a04967a6d114efa0fd0f074dd693e35f428826ff6ec1', 'PUBLICADO'),
  (8, 8, '2026-09-30 23:59:59', 3249.00000000, 3278.24100000, 'f6c3ab768658209978071a8b37c8a067b70131829cb6d279fe9f773667c87255', 'PUBLICADO'),
  (9, 9, '2026-09-30 23:59:59', 20832.00000000, 21040.32000000, 'ed8c2d8f99a8faa239bc59f18ee487719ff1a456329348fadfa52e69b8707b1f', 'PUBLICADO'),
  (10, 10, '2026-09-30 23:59:59', 17324.40000000, 17445.67080000, '06589ad490a0364daac3c80c6ba04813ebe617ca642184b4dda9d87a5f5671fa', 'PUBLICADO'),
  (11, 11, '2026-09-30 23:59:59', 236.77000000, 240.08478000, 'a33b8974a88502d3cc21e7b611ba666ae8135470bc33ab7432353bcd31a19983', 'PUBLICADO'),
  (12, 12, '2026-09-30 23:59:59', 27973.00000000, 28364.62200000, 'a181afa82874d13f9aee3e1993522c3e08c298d1b10df15cc92d3610e95aa000', 'PUBLICADO'),
  (13, 13, '2026-09-30 23:59:59', 32005.40000000, 32069.41080000, '4e32939a3ef360804e93d2c7fde71af0243a16ed35a01fd0596282fc7d2d0944', 'PUBLICADO'),
  (14, 14, '2026-09-30 23:59:59', 1045.74000000, 1057.24314000, '68d6fa9a98ce8565d813dd5d890e0769b388e8e00f42c26e65d33a741688bfec', 'PUBLICADO'),
  (15, 15, '2026-09-30 23:59:59', 29613.00000000, 29938.74300000, 'f3210c71c23f197b5939607e4f3de8d0290195bb19077923d92e84f303b520f0', 'PUBLICADO'),
  (16, 16, '2026-09-30 23:59:59', 104230.00000000, 105376.53000000, 'f3e38199a5e815d4ed02f558088620832a2d4958a067540f0572cddbc0cda03a', 'PUBLICADO'),
  (17, 17, '2026-09-30 23:59:59', 1191.98800000, 1197.94794000, '42082674654586e112fceb128fb530e1815cd7a27a2b24a82d3123b997f3f265', 'PUBLICADO'),
  (18, 18, '2026-09-30 23:59:59', 2452.40000000, 2474.47160000, 'e15814a7457e39d3a792f314807e4cac322fe3f8490b0514a8a898765ea2a492', 'PUBLICADO'),
  (19, 19, '2026-09-30 23:59:59', 153720.00000000, 154181.16000000, '4c300409c955f02c8e01fafc6045cd457fea9512338992eb453282f89dccc08b', 'PUBLICADO'),
  (20, 20, '2026-09-30 23:59:59', 6805.80000000, 6873.85800000, '3aba809efe18a558cdf46d520d14d397abbcf001e46bcd6993760ee9d2fbf9f6', 'PUBLICADO'),
  (21, 1, '2026-10-11 23:59:59', 0.81407400, 0.81570215, 'de1d776f297ea0a29b9a77cffbb0ee2f44f7b1c44e49b368973072f13c06ef60', 'PUBLICADO'),
  (22, 2, '2026-10-11 23:59:59', 24.88544000, 25.05963808, 'f68d6ee38bd6460d6a90ecd55d4a4261b8a2788641cb7bb1832638966eb1a4e0', 'PUBLICADO'),
  (23, 3, '2026-10-11 23:59:59', 213.79860000, 216.79178040, '0c31a99f4bb3157a900df754ea8c793c255545f9eff5033446d23488439e9a4f', 'PUBLICADO'),
  (24, 4, '2026-10-11 23:59:59', 60976.50000000, 61220.40600000, '9bdbf6d9fad139dd0cfac2a1c9afb3a323d4cdb5c426cb3a3094ed8a2e890566', 'PUBLICADO'),
  (25, 5, '2026-10-11 23:59:59', 31495.00000000, 31841.44500000, 'a37688f39bccfb8c4b3bddac3735e0cfa59f456f878ed3373db0184968faa886', 'PUBLICADO'),
  (26, 6, '2026-10-11 23:59:59', 63.84300000, 64.35374400, '8e2e2fec8508926458e8d816e93089fad2cda06304b00d7d585255637502fc4c', 'PUBLICADO'),
  (27, 7, '2026-10-11 23:59:59', 406.56000000, 411.03216000, '3444a18f4afaceba36a94235e0226cf8fc578ba75b45fbda5c1ccc88347e2e92', 'PUBLICADO'),
  (28, 8, '2026-10-11 23:59:59', 3249.00000000, 3271.74300000, '77d6108b0ff5271e26deb5672c6ff735407dd557dbb7c8f5bdb397be5a945d44', 'RASCUNHO'),
  (29, 9, '2026-10-11 23:59:59', 22562.00000000, 22787.62000000, 'e573182895aa58aa9329a0ca935f081aedefc6f0db972c20a5cc9fd10f0b8de4', 'PUBLICADO'),
  (30, 10, '2026-10-11 23:59:59', 17324.40000000, 17445.67080000, 'af81af52068aa0f5ad15541880f8f80006f2437016ee58cf800bf1a9719a45d0', 'PUBLICADO'),
  (31, 11, '2026-10-11 23:59:59', 236.77000000, 237.71708000, '239746a35d6af20f6032f830bee936a2a2cd4b1c278817cbae2b4ef019417f09', 'PUBLICADO'),
  (32, 12, '2026-10-11 23:59:59', 27973.00000000, 27077.86400000, '997197090c93634690cb65611f191f227540ab5991dd192de205e01bab255ec6', 'RASCUNHO'),
  (33, 13, '2026-10-11 23:59:59', 32005.40000000, 32325.45400000, '4eb2f156df6f216b40477cbfe93b852c33fb2d19e42900b717df9ebfa9417d24', 'PUBLICADO'),
  (34, 14, '2026-10-11 23:59:59', 1045.74000000, 1048.87722000, '76592e654b71a9c26d8f9a0704d8e254bc37c7a3b4abeb28ff63c5891f22dd33', 'PUBLICADO'),
  (35, 15, '2026-10-11 23:59:59', 29613.00000000, 29672.22600000, '743fa4d64fff8c091370e9ae5f3c4097504a06f4eabe432c7a50f763e36760f4', 'PUBLICADO'),
  (36, 16, '2026-10-11 23:59:59', 104230.00000000, 104438.46000000, '85dabe59664ea3971b5cc596435d3266f644a5b6a435ae6a13cb6beb156c3864', 'PUBLICADO'),
  (37, 17, '2026-10-11 23:59:59', 1258.46800000, 1276.08655200, '06477135e0f1c1a41e3563316714bbe6d6c661f67da2657f798534f2d2a82d1f', 'PUBLICADO'),
  (38, 18, '2026-10-11 23:59:59', 2452.40000000, 2457.30480000, '66f44ee4dcb3fda70241dc6292930bbbdd6db54ddfcbdf5e88fb29ef9b1de2a2', 'RASCUNHO'),
  (39, 19, '2026-10-11 23:59:59', 153720.00000000, 154642.32000000, '75096dd5214c290728024959c58e71e9b7c313da66903b38a6fb41a9a66f2ae7', 'PUBLICADO'),
  (40, 20, '2026-10-11 23:59:59', 6805.80000000, 6860.24640000, '2bf7334053ca6c1098ca0cb839784552e2d7115804d88f1705598756a9f3fe68', 'PUBLICADO');

INSERT INTO `FolhaProva` (`id_folha`, `id_snapshot`, `id_cliente`, `saldo_devido`, `hash_folha`) VALUES
  (1, 1, 1, 0.06714900, '970ee4f8834284bc29628f5f1a89708b084baf5def1db2e3f8c37b263d441490'),
  (2, 1, 2, 0.17377000, '3484354a2c8ccb3568caf8c852ef0f40962903624fe300db7ae4e18fcd37c4ea'),
  (3, 1, 4, 0.02679000, 'e876986a861aebd11b5aa9bec438ba75b630c7f40f4019154c1440ed7a05fa53'),
  (4, 1, 5, 0.04317000, 'b7bf3599fe48b119c9e961549b198269b3592fe0938be6d79d996f4aa8de2231'),
  (5, 1, 6, 0.04460000, 'efd4323abdbbb768a6974b92a3baf8c2bb00e5daa700db20c96c3af33c97886a'),
  (6, 1, 8, 0.06602000, 'db1ff22c351bd3dc7eb0870c5f62d6ba1ff53f67f9e15a6a515bd12c32f77e78'),
  (7, 1, 9, 0.06326000, '36bf2df43b1a3e356c1be2452e2fe17b2a420f077a09f91c1d9c566cd4c8dd3d'),
  (8, 1, 10, 0.01401300, '3e3bb5d08ab74d4a6f2309bb0f61cb9273ea049154f738aba12c1f37be738c29'),
  (9, 1, 12, 0.16020000, '16b552eca0e79665ad55085f0d0a72ab9931c29f0dcb743c0bcfa7179d10349d'),
  (10, 1, 13, 0.00652000, 'd77ee693d671ecad6edbcc155b63a9948f06bfe5b9c8da6b5f82d04ca655b9c8'),
  (11, 1, 14, 0.00777700, '0c685077993c6f8288877e093fa5968b50ed815f7dc45b04bfdbe768a606e9c9'),
  (12, 1, 16, 0.07608000, '40e6c8cc364cf79d06b4ef66b93cd29ffca3441d6c19cf52be882a50e4e278f5'),
  (13, 1, 17, 0.02793100, 'ea49a24c7448418015c81cbda55a291ea1ddc1e5de96174c46e79860e9f89c9e'),
  (14, 1, 18, 0.02275800, 'b9044f03a9052fecab3d659bad7cd01cf10bfb527f60a3a92382f4bc100f8db0'),
  (15, 1, 20, 0.02736000, '220ded0e1cc7f95e153109dad64361beb065eb5b3eba4843ff3cb8aafd00eabc'),
  (16, 2, 2, 0.30065000, '10926e1d3cd9505226d8be0fbbfaebafecbbf0043b1a85d28f87ae611dfcb324'),
  (17, 2, 4, 0.97425000, '5e9c9dca1ed4d8ee695efaa9989b18617dcb50009e326ed5f184e31170453dff'),
  (18, 2, 6, 3.25350000, '5cc94a3ae59aa6a800979463429cfb6388cc4e29cf695c071e21e09b379417fc'),
  (19, 2, 8, 0.96490000, 'ec3fb7b3b8255e3be448174816135bce407d6d29055b19d51fe39dff62976064'),
  (20, 2, 9, 0.60290000, 'b116e191168be74cf79d810ec0854c152fb50104f8bc659e1830eeed2c9f54c1'),
  (21, 2, 10, 2.12600000, '72bff9154886d34d6de8ab6440dd607fb18e92938a77c548bc65f19bdd519d6f'),
  (22, 2, 12, 0.66630000, '2f865c0c581a47e5c96ddc76b935ddc50f073615a0dafb5880bd2db4636f40b3'),
  (23, 2, 14, 1.89100000, '81f1424cecc76f522714c83bf43156d30361e0f3d7e95d464225dddae1b20308'),
  (24, 2, 16, 5.93700000, 'd25ae842af7333d552d391cbd3e29f28caa1641957ce78df681ecf2f7436f2eb'),
  (25, 2, 17, 0.57080000, '8c9aa0ae21fdf493e8bf3e4a2078485075f03e03535f85ec19a3e75da18f2d64'),
  (26, 2, 18, 0.71540000, 'da31e384a8f029dbf1e5b4229694f5a59260bdcbc21844588fc7066388087899'),
  (27, 2, 19, 1.10900000, '4f6dff75c413856ee278072bcd0205295cf85a43bb20dbea208035655c211991'),
  (28, 2, 20, 6.43700000, '02c827be771b18942baf0cb451336447fe29e60a9664bbe7b8f44fd2865ef7a0'),
  (29, 3, 1, 8.71800000, '7b76b14a2b84c337cb0bed63fa65a55875ae18a4ce9dd3410a93a8481a80f9bb'),
  (30, 3, 3, 63.31000000, '21266d097034298e5870391d54a9f3e08e6f7b3aa3148ecb6128014641ec2fae'),
  (31, 3, 6, 4.36200000, '02f880b0c6bdce9b56767428580b0de93dcb33ece003b3c51dfbafbf7efc3b57'),
  (32, 3, 10, 141.96100000, '1824627b5e7f8fc3ae096268e9ff718317d4ab994faeaa07058ce7ccba68dbdf'),
  (33, 3, 11, 17.42000000, 'b6961b06500dfd522531fe384818c5a3b024155739d0881ffd5f5fc898963ca0'),
  (34, 3, 16, 39.54000000, '9679bed2e1165433b79620b2034dc093d89091cd74b74943ab1c1cd6ce24eb18'),
  (35, 4, 3, 3272.00000000, '4b27698d20c7cd70012abf9c476311235697c273f8ca2231495b72b2706b2808'),
  (36, 4, 4, 3697.00000000, 'dd403fcf37592b3c0558a501d9365fbbf5c8df8f9a998ded5204b79d34c876e4'),
  (37, 4, 6, 13660.00000000, '8ad444ca04d8f74db138ff913678b70968fca7db1be7b4f54d2209b9fa394c45'),
  (38, 4, 9, 858.70000000, 'fc8a034166b888ecc0eaffcfae803d642d1403a599036f93497544729bf03fb9'),
  (39, 4, 11, 1359.00000000, 'e542ba696d0e7553a17237d573424b91db17970fb0ebdc2e829d6ac23a4afd7e'),
  (40, 4, 12, 7359.00000000, 'c896bee982edfc3aeba9142f812fb16a5a3b453f759ba427f1d301778845c943'),
  (41, 4, 15, 651.80000000, '6513fa68359640c7428c394e2bc330f0efaf1b27b8beac6942727b1c5074b412'),
  (42, 4, 16, 1765.60000000, '263cd3121a83c5a1d7c0277288e025d0c13392f0597cd0237b5e6153c9104184'),
  (43, 4, 17, 16871.40000000, '86e3ec892502a9050e779a1d87ab610ab6cc12b7dee0f64f50ad2ffedddf2935'),
  (44, 4, 18, 4188.00000000, '551c6f7db5ed0ec55e86447e8ddba12f4a221e3818a52fdf60a72d71f6243320'),
  (45, 4, 19, 4508.00000000, 'e425e059137270e6fe063e93909ae9bf67d89d84ed4fac6f332dcebeb9635f63'),
  (46, 4, 20, 2786.00000000, '759f01b7c403cfeff02a3339d6725728be0b13f6fdb3280db5754352ae801467'),
  (47, 5, 5, 15450.00000000, 'aacdcab7e96b1d2ca722e81bbef5eb77c8e936cf2b6e2bfe17d839894da133b0'),
  (48, 5, 12, 9394.00000000, '440cd0e269f2b083a30cc64d9749f3f12808b8ba97a8e1c2296b51570aa98d94'),
  (49, 6, 6, 38.57000000, 'bf57fd7452a79684588edd1333d33be1f84088706d1aaba7d76e1cf7085cabcf'),
  (50, 6, 13, 15.35300000, 'a7ffb3399e003a3fa270e5c7f0c435f0b65b10026741b9ce3d302186112b64e2'),
  (51, 7, 7, 76.56000000, '9de2e2cd044513a498d16c4abde9de035d68534883c9dee544e62eff1ccecd57'),
  (52, 7, 14, 330.00000000, '535ce3f7843123428c57a7fdd987f850ce09dba13d31c7cf4ec7f7a4aa5b1e5d'),
  (53, 8, 8, 1612.00000000, '25caf864860520cc52914748a13f767d81e8108866f623a8d99feb2c1a3812c6'),
  (54, 8, 15, 1637.00000000, 'c89182eb5a056de796c69acc46810d6a0a2f127618c480d0f53d532e9068165c'),
  (55, 9, 9, 14820.00000000, '88c34f773d00ad0c89e10d4884f8cd7cd452d09fe2257b526efa454bbe769bf2'),
  (56, 9, 16, 6012.00000000, '72804893a3dec5463ecfa8d8251e110cb3ca8490e486add208b99da4f3635dff'),
  (57, 10, 10, 822.40000000, 'c9796b9cc500bfad24cad2f89512fcded322f979fac9dbdb55f4f3e019c9cb72'),
  (58, 10, 17, 1338.00000000, '665b8379b77ca577370b4b844fb2defdde72cd7d1ceb615dded543b853eb5ce3'),
  (59, 10, 18, 1350.00000000, 'c00e2a0186428b8ae4333ed80e7f3b6dfaa96e4a876524b09142f7e022e5dd90'),
  (60, 10, 19, 2684.00000000, '10a7cbeee9f8f98d0e8231b46d2ebe691a1609ce23c8e3a1a43de939a3cf2fb9'),
  (61, 10, 20, 11130.00000000, 'fb7f220238c0d38c8fdb5e7c983115da9d63e4f0a4f093c71caf943dc2eaf0aa'),
  (62, 11, 11, 204.10000000, 'ee090b9be170e2b0228688ab8a64ac01d2a5ac2d286b0b67ed8e9dc9395f8088'),
  (63, 11, 18, 32.67000000, '6f2b7dd881292f593d302c52ac47b3f8dd8bd130f8faf2af8791eeca8b420dff'),
  (64, 12, 12, 4186.00000000, 'ec8bd7dd2a6a309dedbc056d1e54b788cb8dc6d3f3e7a9f97142e55bc83e5e3a'),
  (65, 12, 19, 23787.00000000, 'ae16706aa93d7d39ea29f56a0811a794d12e946048a7b7cbfa9d174c4e56104e'),
  (66, 13, 13, 31160.00000000, 'ebfe2404582c31e9851d4fca257e37c7d2315a8832d91fd53aa0a8ba8cc2cb99'),
  (67, 13, 20, 845.40000000, '3ff894f78363189cb1847df284f4e069b119429b19b9cbdb0036626b4e4fb983'),
  (68, 14, 1, 900.60000000, 'a0c5a0c9c5abdedfccae2fd5b7534e3a3b76d23f2ac72dfa5cba24b79ddc3aec'),
  (69, 14, 14, 145.14000000, '94f9c957ce925e693c78f6995b94a494c93d24aedb9bb77cd480beb3cee867bf'),
  (70, 15, 2, 24290.00000000, 'edcbd8f22279f4c02001b0918b9ca97d1e5fa42d69c83cab5e4749f82246be8d'),
  (71, 15, 15, 5323.00000000, '759ed716a2e6ee445b4d1aa89b632f114c21252bcf79e173222a515e83c7ef72'),
  (72, 16, 3, 31630.00000000, '4b0dfbef123829b3be6f6e3fd2c7741a0538c271718cf5e77b4c4fcb149bacea'),
  (73, 16, 16, 72600.00000000, '54e60f337f1f892bc13cd98f13b0c83a8ee4f5a392bb4d6af941e645f5e24084'),
  (74, 17, 4, 59.08800000, '7c9849cd2306dc6d65026fb4f332f02cd11dfa3796c2cd43bd566717b4262df9'),
  (75, 17, 17, 1132.90000000, 'ab00bf3fd51851933991f3d08c8c31e99aa6b29e2360909c7940b46181e142d1'),
  (76, 18, 5, 2116.00000000, '9b5a401c3ef8778cb8c5bca5cae42af18d8e51e1f690fb7fa2d34fbf63bcb125'),
  (77, 18, 18, 336.40000000, '519730048a99cddec6dedda0039f7b5f82823534b80947551cfb83cfdb97add8'),
  (78, 19, 6, 24220.00000000, 'df32c08485392c3a8d654a8eaea5561acbb5ad41b93cdab98c68adaa971a98b7'),
  (79, 19, 19, 129500.00000000, 'afbb1d68db07686d2af8734f6364a93d7d3f7ed0d2f8e3efc79bae590dc59b1d'),
  (80, 20, 7, 5896.00000000, 'f6075986637f415de027e131e9cd435776338ab1cdfbfacbb34b638873c9f18c'),
  (81, 20, 20, 909.80000000, '7e659efaa4c095dd764606bf99d3d508ea323a73cf6689aca92eb8f3aa98c0af'),
  (82, 21, 1, 0.06043400, 'e34a2e24564fcec1a22701743667b37d97a6f811d38277ea3155b07e0db111f0'),
  (83, 21, 2, 0.17377000, 'fa0a75b11d573432cd342f73f7e82b3004f02ef7767cb9a0432cc472f59d69f5'),
  (84, 21, 4, 0.01607400, '39aad93b8d52180c9e998c15a094c2b8f22af33a55c3e90a228374a4f3757b45'),
  (85, 21, 5, 0.04988500, 'a32887a2fbe0cd3945a3e1c4e73d313ab6225f7aedc8168158a9e83d56e2ecee'),
  (86, 21, 6, 0.04460000, 'c94446f66e049419434c2f411691a8fc47c95b0d974c536ddfa1457a29fcbc01'),
  (87, 21, 8, 0.06602000, '52d6d4da1b679f0baaf73484daa9950be02d4fde22b1557dae18c9e9535f9600'),
  (88, 21, 9, 0.06326000, '10bfbe6b199aaf1aeddf01a6dc8e3bb918d40f64e17311358face105c4317e27'),
  (89, 21, 10, 0.01401300, '9b0e2c3b7886c8cee66302859d22931fd9b19f9bcc7b00551ac96747c69117e7'),
  (90, 21, 12, 0.16020000, '46214123206c3f74de7a968947e198885f279e78606dbd0729caa1ecf0f688b4'),
  (91, 21, 13, 0.00391200, '9d362295e22e0e48d0a271aecc6160e843ce7ae1f7fabc973f739d73a123cae3'),
  (92, 21, 14, 0.00777700, '1f283ff236883517564db041a708d30318ae2e986a925a4df5fc8554889e9c06'),
  (93, 21, 16, 0.07608000, '0dbe8dc5914657127ddafc9a694178743ddcaaab3feba1a08d7d70d54e534a2e'),
  (94, 21, 17, 0.02793100, '7b08d6cffc87c382c9c3278200b08b9a902350fc0cc9f7166d3965ac6f904597'),
  (95, 21, 18, 0.02275800, '4d7858c9d77cc4ac6be585c0d5d12ac4df75f2325ac25e0a4aa215d00bc21f74'),
  (96, 21, 20, 0.02736000, '8f11760d698d88935b4658c465f65d3cd98cd4401bd5d349327dd437f8990c67'),
  (97, 22, 2, 0.30065000, 'de6872944dd2a64a49326f6016260119f82b6493553829fa26081414655f1bd8'),
  (98, 22, 4, 0.97425000, '2845c389b13071c7dd8f3e768e3d8676ac19938391477096093510f502634ab0'),
  (99, 22, 6, 4.13260000, '27aec553b94fec609020fe5b7cc674a23631f2c6a9104ae631b7cac6ca1e3e23'),
  (100, 22, 8, 0.96490000, 'b28c9b0c09cb6690993faddd87f3169a17f6f60e175cb6023e4e127ab540b5b4'),
  (101, 22, 9, 0.60290000, '3714d6f41e4c0ef66f7e5d16dd0d85c2bc72ddcf696d2b3c188a7e7e72b65ba4'),
  (102, 22, 10, 2.41900000, '0adb7bc2840e3687b89be3127493092eed17056cfc573093ab2482ff58dc504f'),
  (103, 22, 12, 0.66630000, '9570399a03a6abf618f006923e58cbf563bfe14425dfe669a5830f692899fb74'),
  (104, 22, 14, 1.89100000, '71b52f76cb388ec1846d3c0801e56a4dd4480f6a56734370bd90f7a218e64d3e'),
  (105, 22, 16, 5.93700000, 'f6ccd1209b25351ca2bd1f118cb907a56a1590795d42ef29f9a663247c445db7'),
  (106, 22, 17, 0.57080000, '03447572f912d886440f2c08fcee01af518718014a09f85a90b4f427c8fad653'),
  (107, 22, 18, 1.78101000, 'ca81d400118d8211306f6946fa5b4e81be9452ada45b85778dfee5d837940ef9'),
  (108, 22, 19, 1.25550000, 'a528bf0054520bf2583610d3e32b83a615a2a842ae5a887c23af982d01d708fd'),
  (109, 22, 20, 3.38953000, 'dd6297a15d9fcf1d95a996880989b5c88a0d1da9bbe8e720a58f965da885b438'),
  (110, 23, 1, 8.71800000, '7276fe5644c44e8b25d8d582bc11b9ce189d252e80abd46b65599930c1947a58'),
  (111, 23, 3, 63.31000000, '06e7ebc1d3e9f56f76050221c6945f30e3ecbca00d2a1de850a1b2f5746efec3'),
  (112, 23, 6, 4.36200000, 'daa4dfbc9d2a766d400e793214f277b4d4f8484b709d12c8672c8db8f9dc502c'),
  (113, 23, 10, 96.26460000, '809d91771aa44395184fdd52df6009579549106c05edd42e30f6bbc375543c5e'),
  (114, 23, 11, 17.42000000, '6c9d37715ea7c17b68d4033836bfb559cc07b6732aa6d85256619429c7d25974'),
  (115, 23, 16, 23.72400000, '8e448b51bb8d42e398c33cf9bb2f8bda614e2fb3c7be732ea359533f72de39de'),
  (116, 24, 3, 3272.00000000, 'b7a7f8a1a9e081c6fd073ae3d3874f984957390e83f944bad00456a9ba45aa8e'),
  (117, 24, 4, 3697.00000000, 'c0dd830826f6da44cd1a9779ecf78cd5c6f5c1e8120fa8c0ca989ad1456e12ef'),
  (118, 24, 6, 13660.00000000, 'c4cd8e5bf1601809bbdc17bd1a7a3b23cc2dfabb4eec6cf96fb7716e8794294e'),
  (119, 24, 9, 858.70000000, 'e3a145e8593255c2fc535f0f26d15da33dfc40aeae7534cd35efb43e77d31c8f'),
  (120, 24, 11, 1359.00000000, '7df45ab2876d8beb213e5f147a36263d5d7e499fc9c18603a2af3c7b7c04b777'),
  (121, 24, 12, 7359.00000000, 'ed0099e9a82d74219c95dd6a46503f9664277d59d69e8aa9d14c3eb9e4f86e9f'),
  (122, 24, 15, 651.80000000, 'f8818fe20399c1659b56323f1fddec8e72e5a429811fde762d6dd20dd67f5fa2'),
  (123, 24, 16, 1765.60000000, 'ba08fe0809ccef593b93cb42d7bc86399a072162e57b21acbd91c911688e6b86'),
  (124, 24, 17, 16871.40000000, '74d54034b9d23a8a0592cf3f13bafb55f520d9495296540570b510349115a35f'),
  (125, 24, 18, 4188.00000000, '8c2a1b752faca28009c15c36b6bb741c8e85499bb6bcb053205d73860d07e92f'),
  (126, 24, 19, 4508.00000000, '071f2d90bfbc960d1bfa640e831519b8316ab206055c74d780ed809ff207a308'),
  (127, 24, 20, 2786.00000000, '2939464b3f3ac97298fa560209c0b33f7f7b1f63c81f362e3043d3a53ffefcd0'),
  (128, 25, 5, 22101.00000000, '05ae7d6b14abc56ce620f9e43d07790b6715e3f23139ef9f488ab822df238019'),
  (129, 25, 12, 9394.00000000, 'bf9fc2049f3f517edaf73208a8e5587cabc9c19877152a0972fcd3975bd22bf1'),
  (130, 26, 6, 38.57000000, 'd918089815782b90f7ab62e78af77e25a1885c485f230f0c4a20f2b329cf9c20'),
  (131, 26, 13, 25.27300000, '730b268fe67905e3a102cdcaf6dc7583502e0b7ca7d61a55439d10fff49ee14d'),
  (132, 27, 7, 76.56000000, '3d03b9614a08368899710883e2f49e8521fc22ee815da99bcf9e2a7d72456336'),
  (133, 27, 14, 330.00000000, 'ade8d5d37c12d78da238cdcfd19042e783e13820963488cd13a8d5696f7df289'),
  (134, 28, 8, 1612.00000000, 'e955e7703a791e8987896bf3e2546e6e9776641dd7e549e10a0522090009ffa2'),
  (135, 28, 15, 1637.00000000, '839f7a6550ee11ece78cb8a1616f1f6fb0678a52d5773527e90f82910c072e8f'),
  (136, 29, 9, 14820.00000000, 'b84f1f8985f75e446f4676e007bc64c8b0ad94c73c61935065de450d6bfcee80'),
  (137, 29, 16, 7742.00000000, '7e291c3d40384c1f79afe34da4788f3fdf800aa2bed76536f576024736c89a6a'),
  (138, 30, 10, 822.40000000, '982fcf50313c7e5d7c63a2d648ebb55df89399a979f1c20321fa83ea37507e77'),
  (139, 30, 17, 1338.00000000, '8ce2f96a50cae64edd034dcfcb7059a29fcab7dec668fb97054f407bbbefd016'),
  (140, 30, 18, 1350.00000000, '5a566884e81e6cc3d1bcc73168302303c2732e28fa529c22502a1993e1aeb1a5'),
  (141, 30, 19, 2684.00000000, 'c1a732cbd396d1f11686e9be5f06715058888708684c25300bc5abd781341fd4'),
  (142, 30, 20, 11130.00000000, '1b6391edb2ca12751e9b128308a59329c8f62919f55d074d97d1db686d01d404'),
  (143, 31, 11, 204.10000000, 'f83cf15ea7f944ce50a006df0270f31bfc5bfa393b760abed56b9e733ef0d6a7'),
  (144, 31, 18, 32.67000000, 'f5a8dc1eedab4491903cb8e46f22cfd7dd906c5e6a42c50e16425e938d325eb1'),
  (145, 32, 12, 4186.00000000, 'b58715898b5fa940f8816b30d24be08a32761b60c4f9ae7fe5902cc7fb76f45c'),
  (146, 32, 19, 23787.00000000, '6c428cdfdd5b49aaa0c07a218361ea21b626b11598c0ba2c30593fc7e8f44bd3'),
  (147, 33, 13, 31160.00000000, '8be74246d3f1f18ac1333fd85d6a47ba8706616edb68fd78759c098f29c29f18'),
  (148, 33, 20, 845.40000000, '0be12414e5370bef544f1dad8c4d4f4952c726bbb85109d3b240772bf1beed36'),
  (149, 34, 1, 900.60000000, '0dd5f71de92d01612b354e98cbf6c4ddbdb1902eec6071df203245b4f942eef5'),
  (150, 34, 14, 145.14000000, 'fac8628f41439f40413e1ea342fe49ee3720075f8e6db48b8374802ff9a29ba2'),
  (151, 35, 2, 24290.00000000, 'de7a635710b897d97f102e78a216074ac45d524280828b799a33fe0b8ee3f3a1'),
  (152, 35, 15, 5323.00000000, 'a6bbfa496b20668ad3d890245c7121093518ef04c700d06c0b335e1380ab4ff4'),
  (153, 36, 3, 31630.00000000, '509e94cd4cfcaf21fe498503900406e3d3b494c5712dc37f84250773a51df189'),
  (154, 36, 16, 72600.00000000, '05efbc834889a35ddbd03e626e6527f15122cb64ba041178b02836a8395bef5d'),
  (155, 37, 4, 59.08800000, '4fc47e54426a6a92bf85f40e75ee0dad61229f5597134e408854285dfc82654b'),
  (156, 37, 17, 1199.38000000, 'f6b565d1ca97d263d3e4a3a8f2a8ab2046bd16c312609a5aa8df106a3c58c2f0'),
  (157, 38, 5, 2116.00000000, '0f3f86d89c9012e9a13c6ea2511b2cf20d04fd462aeac16f258f4bee742c1843'),
  (158, 38, 18, 336.40000000, 'edb388d6220e4d27de25468980fe89f9c1e8efc3a07ad4db438882eb58403c4a'),
  (159, 39, 6, 24220.00000000, '40e598046ab36b062d1f4927fefc59e54dfab52dbdb497ed045e420475ccd2e7'),
  (160, 39, 19, 129500.00000000, 'f7f02f4e8ee153f41283f7e5bd6936b938936537436c655a3da97583602dba34'),
  (161, 40, 7, 5896.00000000, 'd18b3d9df0ad6444d4413c458bbacf4f835daa522c73745901d114765bd755b6'),
  (162, 40, 20, 909.80000000, '5cf9066c416c1b4d0449e693369f0496b0b225d24fcdcccf60b9ac974bd74bea');


-- ===== PARTE 2: CONSULTAS =====

-- Consultas obrigatórias da Parte 2: 10 JOIN, 5 GROUP BY + HAVING, 5 subconsultas.
-- Executado depois da carga.
USE sledger;

-- J01 -> Carteira de cada cliente: em quais ativos e redes ele possui conta.

SELECT cl.nome AS cliente, a.simbolo AS ativo, rb.nome AS rede, co.id_conta, co.status
FROM Cliente cl
JOIN Conta co ON co.id_cliente = cl.id_cliente
JOIN Ativo a ON a.id_ativo = co.id_ativo
JOIN RedeBlockchain rb ON rb.id_rede = a.id_rede
WHERE co.tipo = 'CLIENTE'
ORDER BY cl.nome, a.simbolo;

-- J02 -> Depósitos confirmados: quem depositou, quanto, e com quantas confirmações.

SELECT m.id_movimentacao, cl.nome AS cliente, a.simbolo, m.valor, d.confirmacoes_atuais, d.confirmacoes_minimas, t.ocorrida_em AS creditado_em
FROM Movimentacao m
JOIN Deposito d ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
JOIN Transacao t ON m.id_transacao = t.id_transacao
WHERE m.status = 'CONFIRMADA'
ORDER BY t.ocorrida_em DESC;

-- J03 -> Esteira de saques: situação na rede x situação da aprovação.

SELECT m.id_movimentacao, cl.nome AS cliente, a.simbolo, m.valor, m.solicitada_em, s.status_aprovacao, m.status AS status_rede, s.motivo_rejeicao
FROM Movimentacao m
JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
JOIN Cliente cl ON cl.id_cliente = m.id_cliente
JOIN Ativo a ON a.id_ativo = m.id_ativo
ORDER BY m.solicitada_em;

-- J04 -> Reservas de saldo: qual saque e qual cliente originaram cada bloqueio.

SELECT r.id_reserva, r.id_saque, cl.nome AS cliente, a.simbolo, r.valor, r.criada_em, r.liberada_em, r.motivo_liberacao
FROM ReservaSaldo r
JOIN Saque s ON s.id_movimentacao = r.id_saque
JOIN Movimentacao m ON m.id_movimentacao = s.id_movimentacao
JOIN Cliente cl ON cl.id_cliente = m.id_cliente
JOIN Ativo a ON a.id_ativo = m.id_ativo
ORDER BY r.criada_em;

-- J05 -> Razão contábil: lançamentos de cada transação com o tipo de conta afetada.

SELECT t.id_transacao, t.ocorrida_em, t.descricao, l.tipo, l.valor, co.tipo AS tipo_conta, a.simbolo
FROM Transacao t
JOIN Lancamento l ON l.id_transacao = t.id_transacao
JOIN Conta co ON co.id_conta = l.id_conta
JOIN Ativo a ON a.id_ativo = co.id_ativo
ORDER BY t.ocorrida_em, t.id_transacao, l.id_lancamento;

-- J06 -> Endereços públicos das carteiras HOT/COLD por ativo e rede.

SELECT a.simbolo, rb.nome AS rede, co.tipo AS carteira, e.tipo AS uso, e.endereco
FROM EnderecoCarteira e
JOIN Conta co ON co.id_conta = e.id_conta
JOIN Ativo a ON a.id_ativo = co.id_ativo
JOIN RedeBlockchain rb ON rb.id_rede = a.id_rede
ORDER BY a.simbolo, co.tipo, e.tipo;

-- J07 -> Snapshots de prova de reservas publicados, com ativo e rede.

SELECT sr.id_snapshot, sr.capturado_em, a.simbolo, rb.nome AS rede, sr.total_devido_clientes, sr.total_on_chain
FROM SnapshotReserva sr
JOIN Ativo a ON a.id_ativo = sr.id_ativo
JOIN RedeBlockchain rb ON rb.id_rede = a.id_rede
WHERE sr.status = 'PUBLICADO'
ORDER BY sr.capturado_em, a.simbolo;

-- J08 -> Folhas de prova: saldo de cada cliente em cada snapshot.

SELECT sr.capturado_em, a.simbolo, cl.nome AS cliente, f.saldo_devido, f.hash_folha
FROM FolhaProva f
JOIN SnapshotReserva sr ON sr.id_snapshot = f.id_snapshot
JOIN Cliente cl ON cl.id_cliente = f.id_cliente
JOIN Ativo a ON a.id_ativo = sr.id_ativo
ORDER BY sr.capturado_em, a.simbolo, cl.nome;

-- J09 -> Contas dormentes: contas de cliente sem nenhum lançamento desde 01/10/2026.

SELECT cl.nome AS cliente, a.simbolo, co.id_conta
FROM Conta co
JOIN Cliente cl ON cl.id_cliente = co.id_cliente
JOIN Ativo a ON a.id_ativo = co.id_ativo
LEFT JOIN (
  SELECT DISTINCT l.id_conta
  FROM Lancamento l
  JOIN Transacao t ON t.id_transacao = l.id_transacao
  WHERE t.ocorrida_em >= '2026-10-01'
) AS recente ON recente.id_conta = co.id_conta
WHERE co.tipo = 'CLIENTE' AND recente.id_conta IS NULL
ORDER BY cl.nome, a.simbolo;

-- J10 -> Transferências internas: remetente e destinatário de cada transferência.
-- Auto-junção de Lancamento: o débito e o crédito da mesma transação.

SELECT t.id_transacao, t.ocorrida_em, a.simbolo, deb.valor, remetente.nome AS remetente, destinatario.nome AS destinatario, t.status
FROM Transacao t
JOIN Lancamento deb ON deb.id_transacao = t.id_transacao AND deb.tipo = 'DEBITO'
JOIN Lancamento cre ON cre.id_transacao = t.id_transacao AND cre.tipo = 'CREDITO'
JOIN Conta cd ON cd.id_conta = deb.id_conta AND cd.tipo = 'CLIENTE'
JOIN Conta cc ON cc.id_conta = cre.id_conta AND cc.tipo = 'CLIENTE'
JOIN Cliente remetente ON remetente.id_cliente = cd.id_cliente
JOIN Cliente destinatario ON destinatario.id_cliente = cc.id_cliente
JOIN Ativo a ON a.id_ativo = cd.id_ativo
ORDER BY t.ocorrida_em;

-- G01 -> Ativos com mais de 10.000 USD em depósitos confirmados.

SELECT a.simbolo, COUNT(*) AS qtd_depositos, SUM(m.valor) AS volume_unidades, ROUND(SUM(m.valor * a.preco_usd), 2) AS volume_usd
FROM Movimentacao m
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE m.tipo_mov = 'DEPOSITO' AND m.status = 'CONFIRMADA'
GROUP BY a.id_ativo, a.simbolo
HAVING SUM(m.valor * a.preco_usd) > 10000
ORDER BY volume_usd DESC;

-- G02 -> Clientes recorrentes: cinco ou mais depósitos confirmados.

SELECT cl.nome AS cliente, COUNT(*) AS qtd_depositos, MIN(m.solicitada_em) AS primeiro, MAX(m.solicitada_em) AS ultimo
FROM Cliente cl
JOIN Movimentacao m ON m.id_cliente = cl.id_cliente
WHERE m.tipo_mov = 'DEPOSITO' AND m.status = 'CONFIRMADA'
GROUP BY cl.id_cliente, cl.nome
HAVING COUNT(*) >= 5
ORDER BY qtd_depositos DESC, cl.nome;

-- G03 -> Redes "lentas": tempo médio entre a detecção do depósito e o crédito no ledger acima de 45 min.

SELECT rb.nome AS rede, rb.confirmacoes_padrao, COUNT(*) AS depositos, ROUND(AVG(TIMESTAMPDIFF(MINUTE, m.solicitada_em, t.ocorrida_em)), 1) AS minutos_medios
FROM Movimentacao m
JOIN Transacao t ON t.id_transacao = m.id_transacao
JOIN Ativo a ON a.id_ativo = m.id_ativo
JOIN RedeBlockchain rb ON rb.id_rede = a.id_rede
WHERE m.tipo_mov = 'DEPOSITO'
GROUP BY rb.id_rede, rb.nome, rb.confirmacoes_padrao
HAVING AVG(TIMESTAMPDIFF(MINUTE, m.solicitada_em, t.ocorrida_em)) > 45
ORDER BY minutos_medios DESC;

-- G04 -> Concentração: ativos cujo saldo total devido aos clientes passa de 5.000 USD.

SELECT a.simbolo, COUNT(*) AS contas, SUM(s.saldo_contabil) AS devido_unidades, ROUND(SUM(s.saldo_contabil * a.preco_usd), 2) AS devido_usd
FROM vw_saldo_conta s
JOIN Ativo a ON a.id_ativo = s.id_ativo
WHERE s.tipo_conta = 'CLIENTE'
GROUP BY a.id_ativo, a.simbolo
HAVING SUM(s.saldo_contabil * a.preco_usd) > 5000
ORDER BY devido_usd DESC;

-- G05 -> Picos operacionais: dias com dez ou mais movimentações on-chain solicitadas.

SELECT DATE(m.solicitada_em) AS dia, COUNT(*) AS movimentacoes, SUM(m.tipo_mov = 'DEPOSITO') AS depositos, SUM(m.tipo_mov = 'SAQUE') AS saques
FROM Movimentacao m
GROUP BY DATE(m.solicitada_em)
HAVING COUNT(*) >= 10
ORDER BY dia;

-- S01 -> Exists: clientes com saque aprovado aguardando a rede.

SELECT cl.nome AS cliente, cl.email
FROM Cliente cl
WHERE EXISTS (
  SELECT 1
  FROM Movimentacao m
  JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
  WHERE m.id_cliente = cl.id_cliente
    AND m.status = 'PENDENTE' AND s.status_aprovacao = 'APROVADO'
)
ORDER BY cl.nome;

-- S02 -> Subconsulta de linha única: folhas da prova de reservas mais recente do BTC.

SELECT cl.nome AS cliente, a.simbolo, sr.capturado_em, f.saldo_devido, LEFT(f.hash_folha, 16) AS hash_folha_inicio
FROM FolhaProva f
JOIN SnapshotReserva sr ON sr.id_snapshot = f.id_snapshot
JOIN Cliente cl ON cl.id_cliente = f.id_cliente
JOIN Ativo a ON a.id_ativo = sr.id_ativo
WHERE (sr.id_ativo, sr.capturado_em) = (
  SELECT sr2.id_ativo, MAX(sr2.capturado_em)
  FROM SnapshotReserva sr2
  JOIN Ativo a2 ON a2.id_ativo = sr2.id_ativo
  WHERE a2.simbolo = 'BTC'
  GROUP BY sr2.id_ativo
)
ORDER BY f.saldo_devido DESC;

-- S03 -> Subconsulta correlacionada: depósitos acima de 1,5 vez a média dos depósitos do mesmo ativo.

SELECT m.id_movimentacao, cl.nome AS cliente, a.simbolo, m.valor, (
  SELECT ROUND(AVG(m2.valor), 8)
  FROM Movimentacao m2
  WHERE m2.id_ativo = m.id_ativo AND m2.tipo_mov = 'DEPOSITO' AND m2.status = 'CONFIRMADA'
) AS media_ativo
FROM Movimentacao m
JOIN Cliente cl ON cl.id_cliente = m.id_cliente
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE m.tipo_mov = 'DEPOSITO' AND m.status = 'CONFIRMADA'
  AND m.valor > 1.5 * (
    SELECT AVG(m2.valor)
    FROM Movimentacao m2
    WHERE m2.id_ativo = m.id_ativo AND m2.tipo_mov = 'DEPOSITO' AND m2.status = 'CONFIRMADA'
  )
ORDER BY a.simbolo, m.valor DESC;

-- S04 -> Ativos cujo snapshot mais recente ainda não foi publicado.

SELECT a.simbolo, a.nome
FROM Ativo a
WHERE a.id_ativo IN (
  SELECT sr.id_ativo
  FROM SnapshotReserva sr
  WHERE sr.status = 'RASCUNHO'
    AND sr.capturado_em = (
      SELECT MAX(sr2.capturado_em)
      FROM SnapshotReserva sr2
      WHERE sr2.id_ativo = sr.id_ativo
    )
)
ORDER BY a.simbolo;

-- S05 -> Segmentação dos clientes por patrimônio em custódia.

SELECT pc.faixa, COUNT(*) AS clientes, ROUND(SUM(pc.total_usd), 2) AS total_usd, ROUND(AVG(pc.total_usd), 2) AS media_usd
FROM (
  SELECT s.id_cliente,
         SUM(s.saldo_contabil * a.preco_usd) AS total_usd,
         CASE WHEN SUM(s.saldo_contabil * a.preco_usd) >= 30000 THEN '3. US$ 30 mil ou mais'
              WHEN SUM(s.saldo_contabil * a.preco_usd) >= 10000 THEN '2. US$ 10 mil a 30 mil'
              ELSE '1. abaixo de US$ 10 mil' END AS faixa
  FROM vw_saldo_conta s
  JOIN Ativo a ON a.id_ativo = s.id_ativo
  WHERE s.tipo_conta = 'CLIENTE'
  GROUP BY s.id_cliente
) AS pc
GROUP BY pc.faixa
ORDER BY pc.faixa;


-- ===== PARTE 2: VIEWS =====

USE sledger;
-- V1: saldo derivado por conta (criada na Parte 2, melhoria M7) -> ver seção I.4.2 do relatório
-- As demais views encapsulam consultas da Parte 2 para os perfis da Parte 3.

CREATE OR REPLACE VIEW vw_fila_depositos_pendentes AS
SELECT m.id_movimentacao, cl.nome AS cliente, a.simbolo, m.valor, m.solicitada_em,
       d.confirmacoes_atuais, d.confirmacoes_minimas
FROM Movimentacao m
JOIN Deposito d ON d.id_movimentacao = m.id_movimentacao
JOIN Cliente cl ON cl.id_cliente = m.id_cliente
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE m.status = 'PENDENTE';

CREATE OR REPLACE VIEW vw_reservas_ativas AS
SELECT r.id_reserva, r.id_saque, cl.nome AS cliente, a.simbolo, r.valor, r.criada_em
FROM ReservaSaldo r
JOIN Movimentacao m ON m.id_movimentacao = r.id_saque
JOIN Cliente cl ON cl.id_cliente = m.id_cliente
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE r.liberada_em IS NULL;

CREATE OR REPLACE VIEW vw_cobertura_snapshot AS
SELECT sr.id_snapshot, a.simbolo, sr.capturado_em, sr.total_devido_clientes, sr.total_on_chain,
       ROUND(100 * sr.total_on_chain / sr.total_devido_clientes, 2) AS cobertura_pct, sr.status
FROM SnapshotReserva sr
JOIN Ativo a ON a.id_ativo = sr.id_ativo;

CREATE OR REPLACE VIEW vw_posicao_cliente_usd AS
SELECT s.id_cliente, cl.nome, a.simbolo, s.saldo_disponivel,
       ROUND(s.saldo_disponivel * a.preco_usd, 2) AS disponivel_usd
FROM vw_saldo_conta s
JOIN Cliente cl ON cl.id_cliente = s.id_cliente
JOIN Ativo a ON a.id_ativo = s.id_ativo
WHERE s.tipo_conta = 'CLIENTE';


-- ===== PARTE 2: UPDATE/DELETE =====

-- 3 UPDATEs e 1 DELETE. Nenhum comando altera o ledger (Transacao/Lancamento).
USE sledger;

-- U01 -> Compliance: suspender clientes com saque negado na análise de aprovação.

SELECT cl.id_cliente, cl.nome, cl.status
FROM Cliente cl
WHERE cl.id_cliente IN (
  SELECT m.id_cliente
  FROM Movimentacao m
  JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
  WHERE s.motivo_rejeicao = 'APROVACAO_NEGADA'
);
UPDATE Cliente
SET status = 'SUSPENSO'
WHERE status = 'ATIVO'
  AND id_cliente IN (
    SELECT m.id_cliente
    FROM Movimentacao m
    JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
    WHERE s.motivo_rejeicao = 'APROVACAO_NEGADA'
  );
SELECT ROW_COUNT() AS linhas_afetadas;
SELECT cl.id_cliente, cl.nome, cl.status
FROM Cliente cl
WHERE cl.id_cliente IN (
  SELECT m.id_cliente
  FROM Movimentacao m
  JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
  WHERE s.motivo_rejeicao = 'APROVACAO_NEGADA'
);

-- U02 -> Monitor de rede: registrar um novo bloco observado para os depósitos pendentes.

SELECT m.id_movimentacao, a.simbolo, d.confirmacoes_atuais, d.confirmacoes_minimas
FROM Deposito d
JOIN Movimentacao m ON m.id_movimentacao = d.id_movimentacao
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE m.status = 'PENDENTE';
UPDATE Deposito d
JOIN Movimentacao m ON m.id_movimentacao = d.id_movimentacao
SET d.confirmacoes_atuais = d.confirmacoes_atuais + 1
WHERE m.status = 'PENDENTE'
  AND d.confirmacoes_atuais + 1 < d.confirmacoes_minimas;
SELECT ROW_COUNT() AS linhas_afetadas;
SELECT m.id_movimentacao, a.simbolo, d.confirmacoes_atuais, d.confirmacoes_minimas
FROM Deposito d
JOIN Movimentacao m ON m.id_movimentacao = d.id_movimentacao
JOIN Ativo a ON a.id_ativo = m.id_ativo
WHERE m.status = 'PENDENTE';

-- U03 -> Compliance: publicar os snapshots em rascunho que fecharam com cobertura total.

SELECT sr.id_snapshot, a.simbolo, sr.total_devido_clientes, sr.total_on_chain, sr.status
FROM SnapshotReserva sr
JOIN Ativo a ON a.id_ativo = sr.id_ativo
WHERE sr.status = 'RASCUNHO';
UPDATE SnapshotReserva
SET status = 'PUBLICADO'
WHERE status = 'RASCUNHO'
  AND total_on_chain >= total_devido_clientes;
SELECT ROW_COUNT() AS linhas_afetadas;
SELECT sr.id_snapshot, a.simbolo, sr.total_devido_clientes, sr.total_on_chain, sr.status
FROM SnapshotReserva sr
JOIN Ativo a ON a.id_ativo = sr.id_ativo
WHERE sr.capturado_em = (SELECT MAX(capturado_em) FROM SnapshotReserva)
  AND a.simbolo IN ('ARB', 'DOGE', 'NEAR');

-- D01 -> Remover a rede de testes cadastrada por engano.

SELECT rb.id_rede, rb.nome, (SELECT COUNT(*) FROM Ativo a WHERE a.id_rede = rb.id_rede) AS ativos
FROM RedeBlockchain rb
WHERE rb.nome LIKE '%testnet%';
DELETE FROM RedeBlockchain
WHERE nome = 'Ethereum Sepolia (testnet)'
  AND NOT EXISTS (SELECT 1 FROM Ativo a WHERE a.id_rede = RedeBlockchain.id_rede);
SELECT ROW_COUNT() AS linhas_afetadas;
SELECT COUNT(*) AS redes_restantes FROM RedeBlockchain;


-- ===== PARTE 2: CONSULTAS DO PROFESSOR =====

-- As 10 consultas do professor (SLEDGER.pdf).
-- Troque @documento, @inicio, @fim e @data_snapshot para consultar outro cliente ou período.
USE sledger;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

-- Valores dos parâmetros: documentos dos clientes, início e fim das transações e datas de snapshot.
SELECT documento, nome
FROM Cliente
ORDER BY nome;

SELECT MIN(ocorrida_em) AS inicio, MAX(ocorrida_em) AS fim
FROM Transacao;

SELECT DISTINCT DATE(capturado_em) AS data_snapshot
FROM SnapshotReserva
ORDER BY data_snapshot;

SET @documento = '15881399803'; -- CPF da cliente Ana Beatriz Moreira
SET @inicio = '2026-09-10 00:00:00'; -- período do extrato (P02): início inclusivo
SET @fim = '2026-10-11 00:00:00'; -- fim exclusivo
SET @data_snapshot = '2026-10-11'; -- data do snapshot (P03 e P04)
SET @data_referencia = '2026-10-13 00:00:00'; -- "hoje" fixo da base simulada (P05 e P07)

-- P01 -> Saldo disponível: para um cliente (CPF/CNPJ), saldo em cada ativo, total em USD e última atualização.

SELECT IF(GROUPING(simbolo), 'TOTAL', simbolo) AS ativo,
       IF(GROUPING(simbolo), NULL, SUM(saldo_contabil)) AS saldo_contabil,
       IF(GROUPING(simbolo), NULL, SUM(reserva_ativa)) AS reservado,
       IF(GROUPING(simbolo), NULL, SUM(saldo_disponivel)) AS saldo_disponivel,
       IF(GROUPING(simbolo), NULL, MAX(preco_usd)) AS cotacao_usd,
       ROUND(SUM(saldo_disponivel * preco_usd), 2) AS disponivel_usd,
       MAX(atualizado_em) AS ultima_atualizacao
FROM (
  SELECT a.simbolo, s.saldo_contabil, s.reserva_ativa, s.saldo_disponivel, a.preco_usd,
         GREATEST(COALESCE(s.ultimo_lancamento, '1000-01-01'),
                  COALESCE((SELECT MAX(COALESCE(r.liberada_em, r.criada_em))
                            FROM ReservaSaldo r
                            WHERE r.id_conta = s.id_conta), '1000-01-01')) AS atualizado_em
  FROM Cliente cl
  JOIN vw_saldo_conta s ON cl.id_cliente = s.id_cliente
  JOIN Ativo a ON s.id_ativo = a.id_ativo
  WHERE cl.documento = @documento
) AS posicao
GROUP BY simbolo WITH ROLLUP;

-- P02 -> Extrato de período: cliente e período, com depósitos, saques, transferências, saldo inicial e final.

WITH lanc AS (
  SELECT a.simbolo, t.id_transacao, t.ocorrida_em, t.status AS status_transacao,
         CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END AS valor,
         CASE WHEN m.tipo_mov IS NOT NULL THEN m.tipo_mov
              WHEN t.referencia_externa LIKE 'EST-%' THEN 'ESTORNO'
              WHEN l.tipo = 'CREDITO' THEN 'TRANSF. RECEBIDA'
              ELSE 'TRANSF. ENVIADA' END AS operacao,
         SUM(CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END)
           OVER (PARTITION BY a.simbolo ORDER BY t.ocorrida_em, t.id_transacao) AS saldo_apos
  FROM Cliente cl
  JOIN Conta co ON cl.id_cliente = co.id_cliente
  JOIN Ativo a ON co.id_ativo = a.id_ativo
  JOIN Lancamento l ON co.id_conta = l.id_conta
  JOIN Transacao t ON l.id_transacao = t.id_transacao
  LEFT JOIN Movimentacao m ON t.id_transacao = m.id_transacao
  WHERE cl.documento = @documento AND t.ocorrida_em < @fim
)
SELECT simbolo AS ativo, data, operacao, valor, saldo
FROM (
  SELECT simbolo, CAST(@inicio AS DATETIME) AS data, 0 AS ordem, 'SALDO INICIAL' AS operacao,
         NULL AS valor, SUM(IF(ocorrida_em < @inicio, valor, 0)) AS saldo
  FROM lanc
  GROUP BY simbolo
  UNION ALL
  SELECT simbolo, ocorrida_em, 1, operacao, valor, saldo_apos
  FROM lanc
  WHERE ocorrida_em >= @inicio
  UNION ALL
  SELECT simbolo, CAST(@fim AS DATETIME) - INTERVAL 1 SECOND, 2, 'SALDO FINAL', NULL, SUM(valor)
  FROM lanc
  GROUP BY simbolo
) AS extrato
ORDER BY ativo, ordem, data;

-- P03 -> Devido vs on-chain: por snapshot, total devido aos clientes, saldo verificado em blockchain e a diferença.

SELECT sr.id_snapshot, sr.capturado_em, a.simbolo, sr.total_devido_clientes, sr.total_on_chain,
       sr.total_on_chain - sr.total_devido_clientes AS diferenca,
       ROUND((sr.total_on_chain - sr.total_devido_clientes) * a.preco_usd, 2) AS diferenca_usd,
       ROUND(100 * sr.total_on_chain / sr.total_devido_clientes, 2) AS cobertura_pct,
       (SELECT SUM(f.saldo_devido) FROM FolhaProva f WHERE f.id_snapshot = sr.id_snapshot)
       AS soma_folhas,
       IF(sr.total_on_chain >= sr.total_devido_clientes, 'SOLVENTE', 'DÉFICIT') AS situacao,
       sr.status
FROM SnapshotReserva sr
JOIN Ativo a ON sr.id_ativo = a.id_ativo
WHERE DATE(sr.capturado_em) = @data_snapshot
ORDER BY cobertura_pct;

-- P04 -> Folha do cliente: cliente e data do snapshot, quanto a custodiante deve e o hash para validação.

SELECT cl.nome AS cliente, a.simbolo, sr.capturado_em, f.saldo_devido,
       ROUND(f.saldo_devido * a.preco_usd, 2) AS saldo_devido_usd, f.hash_folha, sr.merkle_root,
       (SELECT COUNT(*) FROM FolhaProva f2 WHERE f2.id_snapshot = sr.id_snapshot)
       AS folhas_na_arvore,
       sr.status AS status_snapshot
FROM Cliente cl
JOIN FolhaProva f ON cl.id_cliente = f.id_cliente
JOIN SnapshotReserva sr ON f.id_snapshot = sr.id_snapshot
JOIN Ativo a ON sr.id_ativo = a.id_ativo
WHERE cl.documento = @documento
  AND DATE(sr.capturado_em) = @data_snapshot
ORDER BY a.simbolo;

-- P05 -> Depósitos pendentes: transações blockchain não confirmadas, com cliente, ativo, valor, status e dias.

SELECT cl.nome AS cliente, cl.documento, a.simbolo, rb.nome AS rede, m.valor,
       ROUND(m.valor * a.preco_usd, 2) AS valor_usd, m.status,
       CONCAT(d.confirmacoes_atuais, '/', d.confirmacoes_minimas) AS confirmacoes,
       m.solicitada_em AS detectado_em, DATEDIFF(@data_referencia, m.solicitada_em) AS dias_pendente,
       d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;

-- P06 -> Saques rejeitados: status FALHA ou REJEITADO, com cliente, data, valor e motivo (saldo ou aprovação).

SELECT cl.nome AS cliente, m.solicitada_em AS data_pedido, a.simbolo, m.valor,
       m.status AS status_rede, s.status_aprovacao,
       CASE s.motivo_rejeicao
         WHEN 'SALDO_INSUFICIENTE' THEN 'Saldo insuficiente'
         WHEN 'APROVACAO_NEGADA' THEN 'Aprovação negada (compliance)'
         WHEN 'FALHA_REDE' THEN 'Falha na transmissão à rede'
         WHEN 'TIMEOUT' THEN 'Sem confirmação no prazo (timeout)'
       END AS motivo,
       (SELECT COALESCE(SUM(CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END), 0)
        FROM Lancamento l
        JOIN Transacao t ON l.id_transacao = t.id_transacao
        WHERE l.id_conta = m.id_conta AND t.ocorrida_em <= m.solicitada_em)
     - (SELECT COALESCE(SUM(r.valor), 0)
        FROM ReservaSaldo r
        WHERE r.id_conta = m.id_conta AND r.criada_em <= m.solicitada_em
          AND (r.liberada_em IS NULL OR r.liberada_em > m.solicitada_em))
       AS disponivel_no_pedido
FROM Movimentacao m
JOIN Saque s ON m.id_movimentacao = s.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
WHERE m.status = 'FALHA' OR s.status_aprovacao = 'REJEITADO'
ORDER BY m.solicitada_em;

-- P07 -> Transações não confirmadas: bloqueios pendentes, com cliente, valor, data da solicitação e tempo aguardando.

SELECT cl.nome AS cliente, a.simbolo, m.valor, COALESCE(r.valor, 0) AS valor_bloqueado, m.solicitada_em,
       CASE WHEN r.id_reserva IS NULL THEN 'Aguardando aprovação (sem bloqueio)'
            ELSE 'Bloqueado: aguardando confirmação on-chain' END AS etapa,
       CONCAT(TIMESTAMPDIFF(DAY, m.solicitada_em, @data_referencia), 'd ',
              MOD(TIMESTAMPDIFF(HOUR, m.solicitada_em, @data_referencia), 24), 'h') AS tempo_aguardando
FROM Movimentacao m
JOIN Saque s ON m.id_movimentacao = s.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
LEFT JOIN ReservaSaldo r ON s.id_movimentacao = r.id_saque AND r.liberada_em IS NULL
WHERE m.status = 'PENDENTE'
ORDER BY m.solicitada_em;

-- P08 -> Partida dobrada: transações sem 2 ou mais lançamentos, ou com soma diferente de zero.

SELECT t.id_transacao, t.ocorrida_em, t.descricao,
       COUNT(l.id_lancamento) AS qtd_lancamentos,
       COALESCE(SUM(CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END), 0) AS soma,
       CASE WHEN COUNT(l.id_lancamento) < 2 THEN 'Menos de 2 lançamentos'
            ELSE 'Soma diferente de zero' END AS problema
FROM Transacao t
LEFT JOIN Lancamento l ON t.id_transacao = l.id_transacao
GROUP BY t.id_transacao, t.ocorrida_em, t.descricao
HAVING COUNT(l.id_lancamento) < 2 OR soma <> 0;

-- P08b -> Prova de que a P08 detecta erro: insere uma transação desbalanceada e desfaz com ROLLBACK.

START TRANSACTION;
INSERT INTO Transacao (id_transacao, ocorrida_em, descricao, referencia_externa)
VALUES (9999, NOW(), 'TESTE: lançamento sem contrapartida', 'TESTE-P08');
INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (9999, 41, 'CREDITO', 1);
SELECT t.id_transacao, t.descricao, COUNT(l.id_lancamento) AS qtd_lancamentos,
       COALESCE(SUM(CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END), 0) AS soma
FROM Transacao t
LEFT JOIN Lancamento l ON t.id_transacao = l.id_transacao
GROUP BY t.id_transacao, t.descricao
HAVING COUNT(l.id_lancamento) < 2 OR soma <> 0;
ROLLBACK;

-- P09 -> Histórico do cliente: CPF/CNPJ, com todas as transações, movimentações on-chain e provas.

SELECT h.data, h.origem, h.ativo, h.descricao, h.valor, h.status, h.referencia
FROM (
  SELECT t.ocorrida_em AS data, 'LEDGER' AS origem, a.simbolo AS ativo, t.descricao,
         CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END AS valor,
         t.status, t.referencia_externa AS referencia
  FROM Cliente cl
  JOIN Conta co ON cl.id_cliente = co.id_cliente
  JOIN Ativo a ON co.id_ativo = a.id_ativo
  JOIN Lancamento l ON co.id_conta = l.id_conta
  JOIN Transacao t ON l.id_transacao = t.id_transacao
  WHERE cl.documento = @documento
  UNION ALL
  SELECT m.solicitada_em, 'ON-CHAIN', a.simbolo,
         CONCAT(m.tipo_mov, IF(m.tipo_mov = 'SAQUE', CONCAT(' (aprovação: ', s.status_aprovacao, ')'), '')),
         m.valor, m.status, COALESCE(d.tx_hash_rede, s.tx_hash_rede)
  FROM Cliente cl
  JOIN Movimentacao m ON cl.id_cliente = m.id_cliente
  JOIN Ativo a ON m.id_ativo = a.id_ativo
  LEFT JOIN Deposito d ON m.id_movimentacao = d.id_movimentacao
  LEFT JOIN Saque s ON m.id_movimentacao = s.id_movimentacao
  WHERE cl.documento = @documento
  UNION ALL
  SELECT sr.capturado_em, 'PROVA', a.simbolo, 'Folha de prova de reservas',
         f.saldo_devido, sr.status, f.hash_folha
  FROM Cliente cl
  JOIN FolhaProva f ON cl.id_cliente = f.id_cliente
  JOIN SnapshotReserva sr ON f.id_snapshot = sr.id_snapshot
  JOIN Ativo a ON sr.id_ativo = a.id_ativo
  WHERE cl.documento = @documento
) AS h
ORDER BY h.data, h.origem;

-- P10 -> Dashboard de custódia: total sob custódia, clientes ativos, movimentações diárias, saques pendentes e solvência.

WITH ref AS (
  SELECT DATE(MAX(solicitada_em)) AS dia
  FROM Movimentacao
),
ultimo_snapshot AS (
  SELECT sr.*, a.simbolo, a.preco_usd
  FROM SnapshotReserva sr
  JOIN Ativo a ON sr.id_ativo = a.id_ativo
  WHERE sr.capturado_em = (
    SELECT MAX(x.capturado_em)
    FROM SnapshotReserva x
    WHERE x.id_ativo = sr.id_ativo
  )
)
SELECT 'Total sob custódia (devido a clientes, USD)' AS indicador,
       FORMAT((SELECT SUM(s.saldo_contabil * a.preco_usd)
               FROM vw_saldo_conta s
               JOIN Ativo a ON s.id_ativo = a.id_ativo
               WHERE s.tipo_conta = 'CLIENTE'), 2) AS valor
UNION ALL
SELECT 'Saldo nas carteiras HOT + COLD (ledger, USD)',
       FORMAT((SELECT -SUM(s.saldo_contabil * a.preco_usd)
               FROM vw_saldo_conta s
               JOIN Ativo a ON s.id_ativo = a.id_ativo
               WHERE s.tipo_conta IN ('HOT', 'COLD')), 2)
UNION ALL
SELECT 'Clientes ativos', CAST((SELECT COUNT(*) FROM Cliente WHERE status = 'ATIVO') AS CHAR)
UNION ALL
SELECT CONCAT('Movimentações em ', DATE_FORMAT((SELECT dia FROM ref), '%d/%m/%Y'), ' (último dia com atividade)'),
       CAST((SELECT COUNT(*) FROM Movimentacao WHERE DATE(solicitada_em) = (SELECT dia FROM ref)) AS CHAR)
UNION ALL
SELECT 'Média diária de movimentações (30 dias)',
       FORMAT((SELECT COUNT(*) / 30
               FROM Movimentacao
               WHERE solicitada_em >= (SELECT dia FROM ref) - INTERVAL 29 DAY), 1)
UNION ALL
SELECT 'Saques pendentes (quantidade / USD)',
       (SELECT CONCAT(COUNT(*), ' / ', FORMAT(COALESCE(SUM(m.valor * a.preco_usd), 0), 2))
        FROM Movimentacao m
        JOIN Ativo a ON m.id_ativo = a.id_ativo
        WHERE m.tipo_mov = 'SAQUE' AND m.status = 'PENDENTE')
UNION ALL
SELECT 'Depósitos aguardando confirmação',
       CAST((SELECT COUNT(*) FROM Movimentacao WHERE tipo_mov = 'DEPOSITO' AND status = 'PENDENTE') AS CHAR)
UNION ALL
SELECT 'Cobertura de reservas (on-chain / devido, USD)',
       (SELECT CONCAT(FORMAT(100 * SUM(total_on_chain * preco_usd) / SUM(total_devido_clientes * preco_usd), 2), '%')
        FROM ultimo_snapshot)
UNION ALL
SELECT 'Status de solvência',
       (SELECT IF(COUNT(*) = 0, 'SOLVENTE em todos os ativos',
                  CONCAT('DÉFICIT em ', COUNT(*), ' ativo(s): ', GROUP_CONCAT(simbolo ORDER BY simbolo)))
        FROM ultimo_snapshot
        WHERE total_on_chain < total_devido_clientes);


-- ===== PARTE 2: VALIDAÇÃO =====

-- Validação da base. V00 mostra a contagem por tabela (todas >= 20);
-- V01 a V11 procuram inconsistências e devem retornar ZERO linhas.
USE `sledger`;

-- V00 | Registros por tabela.
SELECT 'RedeBlockchain' AS tabela, COUNT(*) AS registros FROM RedeBlockchain
UNION ALL SELECT 'Ativo', COUNT(*) FROM Ativo
UNION ALL SELECT 'Cliente', COUNT(*) FROM Cliente
UNION ALL SELECT 'Conta', COUNT(*) FROM Conta
UNION ALL SELECT 'EnderecoCarteira', COUNT(*) FROM EnderecoCarteira
UNION ALL SELECT 'Transacao', COUNT(*) FROM Transacao
UNION ALL SELECT 'Lancamento', COUNT(*) FROM Lancamento
UNION ALL SELECT 'Movimentacao', COUNT(*) FROM Movimentacao
UNION ALL SELECT 'Deposito', COUNT(*) FROM Deposito
UNION ALL SELECT 'Saque', COUNT(*) FROM Saque
UNION ALL SELECT 'ReservaSaldo', COUNT(*) FROM ReservaSaldo
UNION ALL SELECT 'SnapshotReserva', COUNT(*) FROM SnapshotReserva
UNION ALL SELECT 'FolhaProva', COUNT(*) FROM FolhaProva;

-- V01 | Herança ISA: cada movimentação tem exatamente o subtipo indicado em tipo_mov.
SELECT m.id_movimentacao, m.tipo_mov
FROM Movimentacao m
LEFT JOIN Deposito d ON d.id_movimentacao = m.id_movimentacao
LEFT JOIN Saque s ON s.id_movimentacao = m.id_movimentacao
WHERE (m.tipo_mov = 'DEPOSITO' AND (d.id_movimentacao IS NULL OR s.id_movimentacao IS NOT NULL))
   OR (m.tipo_mov = 'SAQUE' AND (s.id_movimentacao IS NULL OR d.id_movimentacao IS NOT NULL));

-- V02 | Movimentação aponta para conta de outro cliente/ativo ou que não é CLIENTE.
SELECT m.id_movimentacao, m.id_cliente, m.id_ativo, m.id_conta
FROM Movimentacao m
JOIN Conta co ON co.id_conta = m.id_conta
WHERE co.id_cliente <> m.id_cliente OR co.id_ativo <> m.id_ativo OR co.tipo <> 'CLIENTE';

-- V03 | Só movimentação confirmada gera transação contábil (e toda confirmada gera).
SELECT id_movimentacao, status, id_transacao FROM Movimentacao
WHERE (status = 'CONFIRMADA') <> (id_transacao IS NOT NULL);

-- V04 | Depósito confirmado sem atingir o mínimo de confirmações.
SELECT m.id_movimentacao, d.confirmacoes_atuais, d.confirmacoes_minimas
FROM Movimentacao m
JOIN Deposito d ON d.id_movimentacao = m.id_movimentacao
WHERE m.status = 'CONFIRMADA' AND d.confirmacoes_atuais < d.confirmacoes_minimas;

-- V05 | Reserva ativa só para saque aprovado e pendente, na conta do próprio saque.
SELECT r.id_reserva, r.id_saque, m.status, s.status_aprovacao
FROM ReservaSaldo r
JOIN Saque s ON s.id_movimentacao = r.id_saque
JOIN Movimentacao m ON m.id_movimentacao = s.id_movimentacao
WHERE (r.liberada_em IS NULL AND (m.status <> 'PENDENTE' OR s.status_aprovacao <> 'APROVADO'))
   OR r.id_conta <> m.id_conta;

-- V06 | No máximo uma reserva ativa por saque.
SELECT id_saque, COUNT(*) AS reservas_ativas
FROM ReservaSaldo WHERE liberada_em IS NULL
GROUP BY id_saque HAVING COUNT(*) > 1;

-- V07 | Saldo de cliente negativo, ou disponível negativo depois das reservas.
SELECT id_conta, saldo_contabil, saldo_disponivel
FROM vw_saldo_conta
WHERE tipo_conta = 'CLIENTE' AND (saldo_contabil < 0 OR saldo_disponivel < 0);

-- V08 | Uma transação contábil não mistura ativos (unidades diferentes).
SELECT l.id_transacao, COUNT(DISTINCT co.id_ativo) AS qtd_ativos
FROM Lancamento l
JOIN Conta co ON co.id_conta = l.id_conta
GROUP BY l.id_transacao
HAVING COUNT(DISTINCT co.id_ativo) > 1;

-- V09 | Soma das folhas diferente do total devido do snapshot.
SELECT sr.id_snapshot, sr.total_devido_clientes, SUM(f.saldo_devido) AS soma_folhas
FROM SnapshotReserva sr
JOIN FolhaProva f ON f.id_snapshot = sr.id_snapshot
GROUP BY sr.id_snapshot, sr.total_devido_clientes
HAVING sr.total_devido_clientes <> SUM(f.saldo_devido);

-- V10 | Total devido do snapshot diferente do ledger no instante da captura.
SELECT sr.id_snapshot, sr.total_devido_clientes, x.total_ledger
FROM SnapshotReserva sr
JOIN (
  SELECT sr2.id_snapshot,
         SUM(CASE WHEN l.tipo = 'CREDITO' THEN l.valor ELSE -l.valor END) AS total_ledger
  FROM SnapshotReserva sr2
  JOIN Conta co ON co.id_ativo = sr2.id_ativo AND co.tipo = 'CLIENTE'
  JOIN Lancamento l ON l.id_conta = co.id_conta
  JOIN Transacao t ON t.id_transacao = l.id_transacao AND t.ocorrida_em <= sr2.capturado_em
  GROUP BY sr2.id_snapshot
) x ON x.id_snapshot = sr.id_snapshot
WHERE sr.total_devido_clientes <> x.total_ledger;

-- V11 | Folha de cliente que não tem conta no ativo do snapshot.
SELECT f.id_folha, f.id_cliente, sr.id_ativo
FROM FolhaProva f
JOIN SnapshotReserva sr ON sr.id_snapshot = f.id_snapshot
WHERE NOT EXISTS (
  SELECT 1 FROM Conta co
  WHERE co.id_cliente = f.id_cliente AND co.id_ativo = sr.id_ativo AND co.tipo = 'CLIENTE'
);


-- ===== PARTE 3 =====

-- Sledger, PjBL Parte 3 (RA3): controle de acesso, transações e otimização.
-- Rodar em MySQL 8+ como root, depois das Partes 1 e 2 deste arquivo.
-- As senhas abaixo são de exemplo para o laboratório; em produção cada uma seria trocada.

USE `sledger`;

-- =====================================================================
-- 8.1 Perfis de acesso (DCL) com papéis (ROLE) do MySQL 8
-- Cada perfil é um papel; o usuário recebe o papel. Trocar a pessoa = trocar o usuário,
-- sem mexer nos privilégios.
-- =====================================================================

DROP USER IF EXISTS 'analista'@'localhost', 'operador'@'localhost', 'compliance'@'localhost', 'auditor'@'localhost', 'dba'@'localhost';
DROP ROLE IF EXISTS 'r_analista', 'r_operador', 'r_compliance', 'r_auditor', 'r_dba';

CREATE ROLE 'r_analista', 'r_operador', 'r_compliance', 'r_auditor', 'r_dba';

-- Perfil 1: Analista_Custodia. Só leitura, para relatórios de volume e saldo.
-- LGPD: lê o nome e o status do cliente, mas não o CPF/CNPJ nem o e-mail (privilégio por coluna).
GRANT SELECT ON sledger.Movimentacao   TO 'r_analista';
GRANT SELECT ON sledger.Deposito       TO 'r_analista';
GRANT SELECT ON sledger.Saque          TO 'r_analista';
GRANT SELECT ON sledger.Ativo          TO 'r_analista';
GRANT SELECT ON sledger.RedeBlockchain TO 'r_analista';
GRANT SELECT ON sledger.Conta          TO 'r_analista';
GRANT SELECT ON sledger.vw_saldo_conta TO 'r_analista';
GRANT SELECT ON sledger.vw_posicao_cliente_usd TO 'r_analista';
GRANT SELECT (id_cliente, nome, status) ON sledger.Cliente TO 'r_analista';

-- Perfil 2: Operador_Tesouraria. Registra depósitos e saques, atualiza confirmações e status.
-- Não grava no razão diretamente: lançamentos só pela procedure sp_transferencia_interna (seção 9.2),
-- que garante a partida dobrada. Sem DELETE: nada do histórico some.
GRANT SELECT ON sledger.* TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.Movimentacao TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.Deposito     TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.ReservaSaldo TO 'r_operador';
-- No saque, o operador só grava as colunas operacionais; o status de aprovação nasce PENDENTE (DEFAULT).
GRANT INSERT (id_movimentacao, endereco_destino, tx_hash_rede) ON sledger.Saque TO 'r_operador';
GRANT UPDATE (endereco_destino, tx_hash_rede, status_aprovacao, aprovado_em, motivo_rejeicao) ON sledger.Saque TO 'r_operador';

-- Perfil 3: Compliance. Lê tudo, aprova ou rejeita saques e publica a prova de reservas.
GRANT SELECT ON sledger.* TO 'r_compliance';
GRANT UPDATE (status_aprovacao, aprovado_em, motivo_rejeicao) ON sledger.Saque TO 'r_compliance';
GRANT UPDATE (status) ON sledger.SnapshotReserva TO 'r_compliance';

-- Perfil 4: Auditor_Reservas. Leitura de tudo para a prova de reservas e auditoria externa.
GRANT SELECT ON sledger.* TO 'r_auditor';

-- Perfil 5: DBA_Administrador. Manutenção, backup e concessão de acessos no schema sledger,
-- mais os privilégios globais mínimos para o backup (mysqldump) e para ajustar o binlog.
GRANT ALL PRIVILEGES ON sledger.* TO 'r_dba' WITH GRANT OPTION;
GRANT RELOAD, PROCESS, REPLICATION CLIENT, BACKUP_ADMIN, BINLOG_ADMIN, SYSTEM_VARIABLES_ADMIN ON *.* TO 'r_dba';

CREATE USER 'analista'@'localhost' IDENTIFIED BY 'TROQUE_ESTA_SENHA_1' DEFAULT ROLE 'r_analista';
CREATE USER 'operador'@'localhost' IDENTIFIED BY 'TROQUE_ESTA_SENHA_2' DEFAULT ROLE 'r_operador';
CREATE USER 'compliance'@'localhost' IDENTIFIED BY 'TROQUE_ESTA_SENHA_3' DEFAULT ROLE 'r_compliance';
CREATE USER 'auditor'@'localhost'  IDENTIFIED BY 'TROQUE_ESTA_SENHA_4'  DEFAULT ROLE 'r_auditor';
CREATE USER 'dba'@'localhost'      IDENTIFIED BY 'TROQUE_ESTA_SENHA_5'      DEFAULT ROLE 'r_dba';
GRANT 'r_analista' TO 'analista'@'localhost';
GRANT 'r_operador' TO 'operador'@'localhost';
GRANT 'r_compliance' TO 'compliance'@'localhost';
GRANT 'r_auditor'  TO 'auditor'@'localhost';
GRANT 'r_dba'      TO 'dba'@'localhost';
SET DEFAULT ROLE ALL TO 'analista'@'localhost', 'operador'@'localhost', 'compliance'@'localhost', 'auditor'@'localhost', 'dba'@'localhost';

-- Conferência
SHOW GRANTS FOR 'r_analista';
SHOW GRANTS FOR 'r_operador';
SHOW GRANTS FOR 'r_compliance';

-- Testes de acesso: rodar no cliente mysql, conectado como cada usuário (arquivos de teste no relatório, seção 8.1/8.2).
-- Os ERROR 1142/1143 são o resultado esperado.

-- =====================================================================
-- 8.2 Revogação: o operador perde o direito de aprovar saques
-- Cenário: a auditoria achou saques registrados e aprovados pelo mesmo operador. Quem registra
-- o pedido não pode aprová-lo (separação de funções, "quatro olhos"); a aprovação fica só com o compliance.
-- O operador continua podendo corrigir o endereço e gravar o hash da rede.
-- =====================================================================

REVOKE UPDATE (status_aprovacao, aprovado_em, motivo_rejeicao) ON sledger.Saque FROM 'r_operador';
SHOW GRANTS FOR 'r_operador';

-- =====================================================================
-- 9.1 Transação com sucesso: transferência interna entre dois clientes
-- Uma transferência é 1 Transacao + 1 débito + 1 crédito (partidas dobradas).
-- Se só parte for gravada, o razão desequilibra: dinheiro some ou nasce do nada.
-- =====================================================================

SET @ativo   = (SELECT id_ativo FROM Ativo WHERE simbolo = 'USDT' LIMIT 1);
-- origem e destino: contas ativas de clientes ativos (cliente suspenso não movimenta)
SET @origem  = (SELECT s.id_conta FROM vw_saldo_conta s
                JOIN Conta co ON co.id_conta = s.id_conta
                JOIN Cliente cl ON cl.id_cliente = s.id_cliente
                WHERE s.tipo_conta = 'CLIENTE' AND s.id_ativo = @ativo
                  AND co.status = 'ATIVA' AND cl.status = 'ATIVO'
                ORDER BY s.saldo_disponivel DESC, s.id_conta LIMIT 1);
SET @destino = (SELECT co.id_conta FROM Conta co
                JOIN Cliente cl ON cl.id_cliente = co.id_cliente
                WHERE co.tipo = 'CLIENTE' AND co.id_ativo = @ativo AND co.id_conta <> @origem
                  AND co.status = 'ATIVA' AND cl.status = 'ATIVO'
                ORDER BY co.id_conta LIMIT 1);
SET @valor   = 100.00;

SELECT id_conta, saldo_contabil, saldo_disponivel FROM vw_saldo_conta WHERE id_conta IN (@origem, @destino);

START TRANSACTION;
  -- trava as duas contas para que nenhum saque concorrente use o mesmo saldo
  SELECT id_conta FROM Conta WHERE id_conta IN (@origem, @destino) FOR UPDATE;
  INSERT INTO Transacao (descricao, status) VALUES ('Transferência interna P3-9.1', 'CONFIRMADA');
  SET @tx = LAST_INSERT_ID();
  INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (@tx, @origem,  'DEBITO',  @valor);
  INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (@tx, @destino, 'CREDITO', @valor);
COMMIT;

SELECT id_conta, saldo_contabil, saldo_disponivel FROM vw_saldo_conta WHERE id_conta IN (@origem, @destino);
SELECT id_transacao, tipo, id_conta, valor FROM Lancamento WHERE id_transacao = @tx;

-- =====================================================================
-- 9.2 Transação com falha: a mesma transferência, valor acima do saldo
-- A procedure grava a transação e os dois lançamentos e só então confere a regra
-- "saldo disponível nunca negativo". Se a regra falhar, SIGNAL gera erro, o handler
-- faz ROLLBACK e nada do que foi inserido fica no banco.
-- =====================================================================

DROP PROCEDURE IF EXISTS sp_transferencia_interna;
DELIMITER //
CREATE PROCEDURE sp_transferencia_interna(IN p_origem INT, IN p_destino INT, IN p_valor DECIMAL(20,8))
BEGIN
  DECLARE v_tx INT;
  DECLARE v_disponivel DECIMAL(20,8);
  DECLARE v_travadas INT;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
    SELECT COUNT(*) INTO v_travadas FROM Conta WHERE id_conta IN (p_origem, p_destino) FOR UPDATE;
    INSERT INTO Transacao (descricao, status) VALUES ('Transferência interna (procedure)', 'CONFIRMADA');
    SET v_tx = LAST_INSERT_ID();
    INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (v_tx, p_origem,  'DEBITO',  p_valor);
    INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (v_tx, p_destino, 'CREDITO', p_valor);

    SELECT saldo_disponivel INTO v_disponivel FROM vw_saldo_conta WHERE id_conta = p_origem;
    IF v_disponivel < 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo insuficiente: transferência desfeita';
    END IF;
  COMMIT;
END //
DELIMITER ;

GRANT EXECUTE ON PROCEDURE sledger.sp_transferencia_interna TO 'r_operador';

-- Estado antes: saldos das duas contas e total de transações e lançamentos
SELECT s.id_conta, s.saldo_disponivel,
       (SELECT COUNT(*) FROM Transacao) AS transacoes, (SELECT COUNT(*) FROM Lancamento) AS lancamentos
FROM vw_saldo_conta s WHERE s.id_conta IN (@origem, @destino);

-- Falha esperada: ERROR 1644 (45000) Saldo insuficiente: transferência desfeita.
-- Chamada direta (rodada sozinha no Workbench para o print do erro):
--   CALL sp_transferencia_interna(@origem, @destino, 99999999);
-- No script, a mesma chamada roda dentro de sp_teste_falha, que captura o erro, mostra o código e a
-- mensagem e deixa o script continuar.
DROP PROCEDURE IF EXISTS sp_teste_falha;
DELIMITER //
CREATE PROCEDURE sp_teste_falha(IN p_origem INT, IN p_destino INT, IN p_valor DECIMAL(20,8))
BEGIN
  DECLARE v_num INT DEFAULT 0;
  DECLARE v_msg VARCHAR(255) DEFAULT 'sem erro';
  DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
    GET DIAGNOSTICS CONDITION 1 v_num = MYSQL_ERRNO, v_msg = MESSAGE_TEXT;
  CALL sp_transferencia_interna(p_origem, p_destino, p_valor);
  SELECT v_num AS erro, v_msg AS mensagem;
END //
DELIMITER ;
CALL sp_teste_falha(@origem, @destino, 99999999);

-- Estado depois: contagens e saldos iguais aos de antes
SELECT s.id_conta, s.saldo_disponivel,
       (SELECT COUNT(*) FROM Transacao) AS transacoes, (SELECT COUNT(*) FROM Lancamento) AS lancamentos
FROM vw_saldo_conta s WHERE s.id_conta IN (@origem, @destino);

-- =====================================================================
-- 10.1 Índice: consulta P05 (depósitos pendentes, JOIN de 5 tabelas), exatamente como na seção 7
-- (usa @data_referencia, definida antes da P01). FORMAT=TRADITIONAL mostra o plano em tabela;
-- o mesmo plano em árvore sai com EXPLAIN FORMAT=TREE.
-- O filtro é m.status = 'PENDENTE'. O índice idx_mov_tipo_status (tipo_mov, status)
-- da Parte 2 não serve, porque a consulta não filtra tipo_mov (primeira coluna).
-- =====================================================================

-- estatísticas atualizadas antes de comparar os planos
ANALYZE TABLE Movimentacao, Deposito, Cliente, Ativo, RedeBlockchain;

EXPLAIN FORMAT=TRADITIONAL
SELECT cl.nome AS cliente, cl.documento, a.simbolo, rb.nome AS rede, m.valor,
       ROUND(m.valor * a.preco_usd, 2) AS valor_usd, m.status,
       CONCAT(d.confirmacoes_atuais, '/', d.confirmacoes_minimas) AS confirmacoes,
       m.solicitada_em AS detectado_em, DATEDIFF(@data_referencia, m.solicitada_em) AS dias_pendente,
       d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;

CREATE INDEX idx_mov_status_data ON Movimentacao (status, solicitada_em);
ANALYZE TABLE Movimentacao;

EXPLAIN FORMAT=TRADITIONAL
SELECT cl.nome AS cliente, cl.documento, a.simbolo, rb.nome AS rede, m.valor,
       ROUND(m.valor * a.preco_usd, 2) AS valor_usd, m.status,
       CONCAT(d.confirmacoes_atuais, '/', d.confirmacoes_minimas) AS confirmacoes,
       m.solicitada_em AS detectado_em, DATEDIFF(@data_referencia, m.solicitada_em) AS dias_pendente,
       d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl ON m.id_cliente = cl.id_cliente
JOIN Ativo a ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;

-- =====================================================================
-- 10.2 Log binário (conferência das variáveis usadas no plano de backup)
-- =====================================================================

SET PERSIST binlog_expire_logs_seconds = 1209600;  -- retenção de 14 dias, conforme o plano

SHOW VARIABLES WHERE Variable_name IN
  ('log_bin', 'binlog_format', 'sync_binlog', 'binlog_expire_logs_seconds', 'innodb_flush_log_at_trx_commit');
