# Parte 3: Controle de Acesso, Transações e Otimização (RA3)

Sistema: **Sledger**, custodiante de criptoativos com razão contábil de partidas dobradas (schema `sys2`, MySQL 8).
Todo o SQL desta parte está em `09-parte3.sql` e roda depois dos scripts da Parte 2 (`01-ddl.sql`, `02-melhorias.sql`, `03-dados.sql`).

## 8 Segurança e Controle de Acesso

Os perfis são **papéis** (`CREATE ROLE`) do MySQL 8. O privilégio é dado ao papel e o papel ao usuário; quando um funcionário sai, remove-se o usuário e o perfil continua igual. Cada perfil recebe só o que a sua função exige (privilégio mínimo).

### 8.1 Criação de Usuários e Perfis de Acesso (DCL)

**Perfil 1: Analista_Custodia** (`r_analista` → `analista@localhost`)

```sql
GRANT SELECT ON sys2.Movimentacao   TO 'r_analista';
GRANT SELECT ON sys2.Deposito       TO 'r_analista';
GRANT SELECT ON sys2.Saque          TO 'r_analista';
GRANT SELECT ON sys2.Ativo          TO 'r_analista';
GRANT SELECT ON sys2.RedeBlockchain TO 'r_analista';
GRANT SELECT ON sys2.Conta          TO 'r_analista';
GRANT SELECT ON sys2.vw_saldo_conta TO 'r_analista';
GRANT SELECT (id_cliente, nome, status) ON sys2.Cliente TO 'r_analista';
```

Justificativa: o analista monta relatórios de volume, depósitos, saques e saldo, então só precisa de `SELECT`. O saldo vem pela view `vw_saldo_conta`, sem acesso direto ao razão (`Lancamento`). Pela LGPD, ele lê nome e status do cliente, mas não o CPF/CNPJ nem o e-mail: o privilégio em `Cliente` é **por coluna**.

**Perfil 2: Operador_Tesouraria** (`r_operador` → `operador@localhost`)

```sql
GRANT SELECT ON sys2.* TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.Movimentacao TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.Deposito     TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.Saque        TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.ReservaSaldo TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.Transacao    TO 'r_operador';
GRANT INSERT, UPDATE ON sys2.Lancamento   TO 'r_operador';
```

Justificativa: o operador registra depósitos e saques, atualiza o status deles (confirmações da rede, aprovação) e grava as transações e os lançamentos. Não recebe `DELETE`: em uma custodiante nenhum registro financeiro pode sumir.

**Perfil 3: Auditor_Reservas** (`r_auditor` → `auditor@localhost`)

```sql
GRANT SELECT ON sys2.* TO 'r_auditor';
```

Justificativa: o auditor confere a prova de reservas (`SnapshotReserva`, `FolhaProva`) contra o razão e precisa ler tudo, mas não altera nada.

**Perfil 4: DBA_Administrador** (`r_dba` → `dba@localhost`)

```sql
GRANT ALL PRIVILEGES ON sys2.* TO 'r_dba' WITH GRANT OPTION;
```

Justificativa: manutenção, índices, backup e concessão de acessos aos demais perfis.

Criação dos usuários (senhas de laboratório):

```sql
CREATE USER 'analista'@'localhost' IDENTIFIED BY '...' DEFAULT ROLE 'r_analista';
CREATE USER 'operador'@'localhost' IDENTIFIED BY '...' DEFAULT ROLE 'r_operador';
CREATE USER 'auditor'@'localhost'  IDENTIFIED BY '...' DEFAULT ROLE 'r_auditor';
CREATE USER 'dba'@'localhost'      IDENTIFIED BY '...' DEFAULT ROLE 'r_dba';
GRANT 'r_analista' TO 'analista'@'localhost';   -- idem para os outros três
SET DEFAULT ROLE ALL TO 'analista'@'localhost', 'operador'@'localhost', 'auditor'@'localhost', 'dba'@'localhost';
```

Teste, entrando como cada usuário:

| Usuário | Comando | Resultado |
|---|---|---|
| analista | `SELECT nome FROM Cliente` | permitido |
| analista | `SELECT documento FROM Cliente` | ERROR 1143: SELECT negado na coluna `documento` |
| analista | `SELECT COUNT(*) FROM Lancamento` | ERROR 1142: SELECT negado |
| operador | `DELETE FROM Movimentacao ...` | ERROR 1142: DELETE negado |
| auditor | `INSERT INTO Transacao ...` | ERROR 1142: INSERT negado |
| dba | `SELECT COUNT(*) FROM Lancamento` | permitido |

### 8.2 Simulação de Revogação de Acesso

```sql
REVOKE UPDATE ON sys2.Lancamento FROM 'r_operador';
```

Depois da revogação, `SHOW GRANTS FOR 'r_operador'` mostra `GRANT INSERT ON sys2.lancamento`, e o operador recebe:

```
UPDATE Lancamento SET valor = 1 WHERE id_lancamento = 1;
ERROR 1142 (42000): UPDATE command denied to user 'operador'@'localhost' for table 'lancamento'
```

Justificativa de segurança: a auditoria encontrou um lançamento cujo valor foi alterado depois de confirmado. No Sledger o saldo não é guardado; ele é a soma dos lançamentos (ADR 0001). Quem pode editar um lançamento pode criar ou apagar saldo sem deixar rastro. Por isso o razão passa a ser *append-only*: o operador continua inserindo lançamentos, mas um erro é corrigido com um **estorno** (nova transação com débito e crédito invertidos), e o histórico original fica preservado para a auditoria.

## 9 Controle de Transações (COMMIT/ROLLBACK)

O processo crítico é a **transferência interna** entre dois clientes do mesmo ativo. Ela grava uma `Transacao` e dois `Lancamento`s (débito na origem, crédito no destino). Os três inserts são uma unidade: se só o débito for gravado, o dinheiro some; se só o crédito, ele nasce do nada, e a soma de débitos deixa de ser igual à de créditos.

### 9.1 Simulação de Transação (Sucesso)

```sql
START TRANSACTION;
  SELECT id_conta FROM Conta WHERE id_conta IN (@origem, @destino) FOR UPDATE;
  INSERT INTO Transacao (descricao, status) VALUES ('Transferência interna P3-9.1', 'CONFIRMADA');
  SET @tx = LAST_INSERT_ID();
  INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (@tx, @origem,  'DEBITO',  @valor);
  INSERT INTO Lancamento (id_transacao, id_conta, tipo, valor) VALUES (@tx, @destino, 'CREDITO', @valor);
COMMIT;
```

`@origem` é a conta USDT de maior saldo (102), `@destino` outra conta USDT (48) e `@valor` = 100. O `SELECT ... FOR UPDATE` trava as duas contas para que um saque concorrente não use o mesmo saldo ao mesmo tempo (isolamento).

| Conta | Saldo antes | Saldo depois |
|---|---:|---:|
| 102 (origem) | 16.871,40 | 16.771,40 |
| 48 (destino) | 3.272,00 | 3.372,00 |

Lançamentos gravados na transação 136: `DEBITO 102 100.00` e `CREDITO 48 100.00`.

Justificativa: com `COMMIT` os três registros passam a valer juntos, e o razão continua equilibrado (atomicidade e consistência).

### 9.2 Simulação de Transação com Falha (Rollback)

A mesma transferência fica em uma *stored procedure*. Ela grava a transação e os dois lançamentos e só então confere a regra de negócio "saldo disponível nunca negativo". Se a regra falha, `SIGNAL` gera o erro, e o *handler* faz `ROLLBACK`:

```sql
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
END

CALL sp_transferencia_interna(@origem, @destino, 99999999);
-- ERROR 1644 (45000): Saldo insuficiente: transferência desfeita
```

| | Transações | Lançamentos | Disponível conta 102 | Disponível conta 48 |
|---|---:|---:|---:|---:|
| Antes do CALL | 136 | 272 | 16.771,40 | 2.063,20 |
| Depois do erro | 136 | 272 | 16.771,40 | 2.063,20 |

Justificativa: no momento do erro já havia uma transação e dois lançamentos inseridos. O `ROLLBACK` devolve o banco ao estado do `START TRANSACTION`, então nada parcial fica gravado e os saldos não mudam. O `RESIGNAL` repassa o erro a quem chamou, para a aplicação avisar o cliente. O operador recebe `GRANT EXECUTE` na procedure.

## 10 Otimização de Desempenho e Boas Práticas

### 10.1 Análise de Índices

**Consulta escolhida:** P05 da Parte 2, depósitos pendentes (JOIN de cinco tabelas), usada pela operação para acompanhar a fila de confirmação.

```sql
SELECT cl.nome AS cliente, a.simbolo, rb.nome AS rede, m.valor, m.status,
       m.solicitada_em, DATEDIFF(CURDATE(), m.solicitada_em) AS dias_pendente, d.tx_hash_rede
FROM Movimentacao m
JOIN Deposito d        ON m.id_movimentacao = d.id_movimentacao
JOIN Cliente cl        ON m.id_cliente = cl.id_cliente
JOIN Ativo a           ON m.id_ativo = a.id_ativo
JOIN RedeBlockchain rb ON a.id_rede = rb.id_rede
WHERE m.status = 'PENDENTE'
ORDER BY dias_pendente DESC, m.solicitada_em;
```

**Plano de execução antes (EXPLAIN):**

```
-> Sort: dias_pendente DESC, m.solicitada_em
    -> Nested loop inner join  (cost=63.3 rows=35.5)
        ...
        -> Covering index scan on a using uk_ativo_rede_simbolo  (cost=2.25 rows=20)
        -> Filter: (m.status = 'PENDENTE')  (cost=0.759 rows=1.77)
            -> Index lookup on m using fk_mov_ativo_idx (id_ativo = a.id_ativo)  (cost=0.759 rows=7.1)
```

O banco percorre todos os ativos e, para cada um, lê todas as movimentações daquele ativo (142 no total) para só então filtrar `PENDENTE`, que são 13. O índice `idx_mov_tipo_status (tipo_mov, status)` criado na Parte 2 não é usado: a consulta não filtra `tipo_mov`, que é a primeira coluna do índice (regra do prefixo à esquerda).

**Proposta de otimização:**

```sql
CREATE INDEX idx_mov_status_data ON Movimentacao (status, solicitada_em);
```

**Plano depois:**

```
-> Nested loop inner join  (cost=20.3 rows=13)
    ...
        -> Sort: dias_pendente DESC, m.solicitada_em  (cost=2.05 rows=13)
            -> Index lookup on m using idx_mov_status_data (status = 'PENDENTE')  (cost=2.05 rows=13)
```

O índice vai direto às 13 movimentações pendentes, ordena só essas 13 e depois faz as junções pela chave primária. O custo estimado caiu de 63,3 para 20,3. `status` é a primeira coluna porque é o filtro de igualdade; `solicitada_em` vem em seguida para servir à ordenação e a filtros por período ("pendentes há mais de N dias"). O ganho cresce com o volume: a fila de pendentes continua pequena enquanto o histórico de movimentações confirmadas só aumenta. O custo é um índice a mais para manter a cada `INSERT`/`UPDATE` em `Movimentacao`, aceitável porque a tabela é muito mais lida do que escrita.

### 10.2 Configuração de Backup e Log

O Sledger guarda o registro de quanto cada cliente tem em custódia; perder um lançamento é perder dinheiro de cliente. Metas: perder no máximo 5 minutos de dados (RPO) e voltar ao ar em até 2 horas (RTO).

- **Frequência e tipo:** backup **completo** semanal (domingo, 03:00) e **diferencial** diário (03:00, segunda a sábado), com o MySQL Enterprise Backup ou o Percona XtraBackup, que copiam o InnoDB a quente, sem parar o sistema. Como alternativa simples, `mysqldump --single-transaction --source-data=2 --routines --events sys2` gera um dump consistente e anota a posição do binlog. Entre um backup e outro, o binlog cobre todas as alterações.
- **Política de logs:** `log_bin` ligado, `binlog_format = ROW` (grava a linha alterada, sem ambiguidade na reaplicação), `sync_binlog = 1` e `innodb_flush_log_at_trx_commit = 1` (nenhuma transação confirmada se perde em queda de energia). Retenção de 14 dias no servidor (`binlog_expire_logs_seconds = 1209600`), que cobre dois ciclos de backup completo, e cópia dos arquivos de binlog para outro local a cada 5 minutos.
- **Recuperação pontual (Point-in-Time Recovery):** se às 14:32 alguém apaga dados por engano, restaura-se o último backup (completo + diferencial do dia) e reaplicam-se os binlogs da posição anotada no backup até um instante antes do erro: `mysqlbinlog --start-position=<posição do backup> --stop-datetime="AAAA-MM-DD 14:31:59" binlog.0000NN | mysql`. Sem o binlog, só seria possível voltar ao backup das 03:00 e todo o movimento do dia se perderia.
- **Segurança e teste:** os backups contêm dados pessoais (LGPD), então ficam criptografados, em local separado do servidor (regra 3-2-1: três cópias, duas mídias, uma fora do local), com acesso só do DBA. Um teste de restauração completo é feito todo mês em um servidor separado, com o tempo medido contra o RTO.
