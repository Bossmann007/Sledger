-- Sledger, PjBL Parte 3 (RA3): controle de acesso, transações e otimização.
-- Rodar em MySQL 8+ como root, depois de 01-ddl.sql, 02-melhorias.sql e 03-dados.sql da Parte 2.
-- As senhas abaixo são de exemplo para o laboratório; em produção cada uma seria trocada.

USE `sledger`;

-- =====================================================================
-- 8.1 Perfis de acesso (DCL) com papéis (ROLE) do MySQL 8
-- Cada perfil é um papel; o usuário recebe o papel. Trocar a pessoa = trocar o usuário,
-- sem mexer nos privilégios.
-- =====================================================================

DROP USER IF EXISTS 'analista'@'localhost', 'operador'@'localhost', 'auditor'@'localhost', 'dba'@'localhost';
DROP ROLE IF EXISTS 'r_analista', 'r_operador', 'r_auditor', 'r_dba';

CREATE ROLE 'r_analista', 'r_operador', 'r_auditor', 'r_dba';

-- Perfil 1: Analista_Custodia. Só leitura, para relatórios de volume e saldo.
-- LGPD: lê o nome e o status do cliente, mas não o CPF/CNPJ nem o e-mail (privilégio por coluna).
GRANT SELECT ON sledger.Movimentacao   TO 'r_analista';
GRANT SELECT ON sledger.Deposito       TO 'r_analista';
GRANT SELECT ON sledger.Saque          TO 'r_analista';
GRANT SELECT ON sledger.Ativo          TO 'r_analista';
GRANT SELECT ON sledger.RedeBlockchain TO 'r_analista';
GRANT SELECT ON sledger.Conta          TO 'r_analista';
GRANT SELECT ON sledger.vw_saldo_conta TO 'r_analista';
GRANT SELECT (id_cliente, nome, status) ON sledger.Cliente TO 'r_analista';

-- Perfil 2: Operador_Tesouraria. Registra depósitos e saques, atualiza confirmações e status.
-- Não grava no razão diretamente: lançamentos só pela procedure sp_transferencia_interna (seção 9.2),
-- que garante a partida dobrada. Sem DELETE: nada do histórico some.
GRANT SELECT ON sledger.* TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.Movimentacao TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.Deposito     TO 'r_operador';
GRANT INSERT, UPDATE ON sledger.ReservaSaldo TO 'r_operador';
GRANT INSERT ON sledger.Saque TO 'r_operador';
GRANT UPDATE (endereco_destino, tx_hash_rede, status_aprovacao, aprovado_em, motivo_rejeicao) ON sledger.Saque TO 'r_operador';

-- Perfil 3: Auditor_Reservas. Leitura de tudo para a prova de reservas e auditoria externa.
GRANT SELECT ON sledger.* TO 'r_auditor';

-- Perfil 4: DBA_Administrador. Manutenção, backup e concessão de acessos.
GRANT ALL PRIVILEGES ON sledger.* TO 'r_dba' WITH GRANT OPTION;

CREATE USER 'analista'@'localhost' IDENTIFIED BY 'TROQUE_ESTA_SENHA_1' DEFAULT ROLE 'r_analista';
CREATE USER 'operador'@'localhost' IDENTIFIED BY 'TROQUE_ESTA_SENHA_2' DEFAULT ROLE 'r_operador';
CREATE USER 'auditor'@'localhost'  IDENTIFIED BY 'TROQUE_ESTA_SENHA_4'  DEFAULT ROLE 'r_auditor';
CREATE USER 'dba'@'localhost'      IDENTIFIED BY 'TROQUE_ESTA_SENHA_5'      DEFAULT ROLE 'r_dba';
GRANT 'r_analista' TO 'analista'@'localhost';
GRANT 'r_operador' TO 'operador'@'localhost';
GRANT 'r_auditor'  TO 'auditor'@'localhost';
GRANT 'r_dba'      TO 'dba'@'localhost';
SET DEFAULT ROLE ALL TO 'analista'@'localhost', 'operador'@'localhost', 'auditor'@'localhost', 'dba'@'localhost';

-- Conferência
SHOW GRANTS FOR 'r_analista';
SHOW GRANTS FOR 'r_operador';
SHOW GRANTS FOR 'operador'@'localhost' USING 'r_operador';

-- =====================================================================
-- 8.2 Revogação: o operador perde o direito de aprovar saques
-- Cenário: a auditoria achou saques registrados e aprovados pelo mesmo operador. Quem registra
-- o pedido não pode aprová-lo (separação de funções, "quatro olhos"); a aprovação passa ao DBA/compliance.
-- O operador continua podendo corrigir o endereço e gravar o hash da rede.
-- =====================================================================

REVOKE UPDATE (status_aprovacao, aprovado_em, motivo_rejeicao) ON sledger.Saque FROM 'r_operador';
SHOW GRANTS FOR 'r_operador';
-- Prova (logado como operador): o primeiro dá ERROR 1143, o segundo continua permitido.
--   UPDATE Saque SET status_aprovacao = 'APROVADO', aprovado_em = NOW() WHERE id_movimentacao = 83;
--   UPDATE Saque SET tx_hash_rede = tx_hash_rede WHERE id_movimentacao = 83;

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

-- Estado antes
SELECT COUNT(*) AS transacoes_antes, (SELECT COUNT(*) FROM Lancamento) AS lancamentos_antes FROM Transacao;
SELECT id_conta, saldo_disponivel FROM vw_saldo_conta WHERE id_conta IN (@origem, @destino);

-- Falha esperada: ERROR 1644 (45000) Saldo insuficiente: transferência desfeita
-- (no Workbench, rode esta linha sozinha e depois as conferências abaixo)
CALL sp_transferencia_interna(@origem, @destino, 99999999);

-- Estado depois: contagens e saldos iguais aos de antes
SELECT COUNT(*) AS transacoes_depois, (SELECT COUNT(*) FROM Lancamento) AS lancamentos_depois FROM Transacao;
SELECT id_conta, saldo_disponivel FROM vw_saldo_conta WHERE id_conta IN (@origem, @destino);

-- =====================================================================
-- 10.1 Índice: consulta P05 (depósitos pendentes, JOIN de 5 tabelas)
-- O filtro é m.status = 'PENDENTE'. O índice idx_mov_tipo_status (tipo_mov, status)
-- da Parte 2 não serve, porque a consulta não filtra tipo_mov (primeira coluna).
-- =====================================================================

-- estatísticas atualizadas antes de comparar os planos
ANALYZE TABLE Movimentacao, Deposito, Cliente, Ativo, RedeBlockchain;

EXPLAIN FORMAT=TREE
SELECT cl.nome AS cliente, a.simbolo, rb.nome AS rede, m.valor, m.status,
       m.solicitada_em, DATEDIFF(CURDATE(), m.solicitada_em) AS dias_pendente, d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d        ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl        ON m.id_cliente = cl.id_cliente
JOIN Ativo a           ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;

CREATE INDEX idx_mov_status_data ON Movimentacao (status, solicitada_em);
ANALYZE TABLE Movimentacao;

EXPLAIN FORMAT=TREE
SELECT cl.nome AS cliente, a.simbolo, rb.nome AS rede, m.valor, m.status,
       m.solicitada_em, DATEDIFF(CURDATE(), m.solicitada_em) AS dias_pendente, d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d        ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl        ON m.id_cliente = cl.id_cliente
JOIN Ativo a           ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;

-- =====================================================================
-- 10.2 Log binário (conferência das variáveis usadas no plano de backup)
-- =====================================================================

SET PERSIST binlog_expire_logs_seconds = 1209600;  -- retenção de 14 dias, conforme o plano

SHOW VARIABLES WHERE Variable_name IN
  ('log_bin', 'binlog_format', 'sync_binlog', 'binlog_expire_logs_seconds', 'innodb_flush_log_at_trx_commit');
