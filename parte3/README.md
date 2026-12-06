# Sledger — Parte 3 (RA3)

Controle de acesso (perfis e papéis), transações, otimização com índice e plano de backup, em **MySQL 8** (InnoDB).

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `Sledger-PjBL-Final.sql` | **O script a executar.** Partes 1, 2 e 3 em um só arquivo, para rodar **do zero** no schema `sledger`: DDL, melhorias, carga, views, validação e Parte 3. Não inclui as consultas, as alterações (`UPDATE`/`DELETE`) e as consultas do professor da Parte 2 |
| `09-parte3.sql` | Trecho da Parte 3 como foi entregue: papéis e usuários (DCL), transferência com `START TRANSACTION`, stored procedure com `ROLLBACK`, índice `idx_mov_status_data` e `EXPLAIN` antes e depois, retenção do binlog. **Não é para executar sozinho**: aponta para o nome do banco da entrega (`sledger`) e supõe o schema já criado |
| `parte3-relatorio.md` | Relatório da Parte 3 como foi entregue, com justificativas, testes e saídas (fala em `sys2`) |

## Ordem de execução

Em um MySQL 8 local, como `root`, um único comando:

```bash
mysql -u root < Sledger-PjBL-Final.sql
```

O script apaga e recria o schema `sledger`, roda a falha proposital da seção 9.2 (`ERROR 1644`) dentro de uma procedure que a captura e segue até o fim. Testado em MySQL 26.10 (Community), sem nenhuma linha em `stderr`. Não rode `09-parte3.sql` depois dos scripts de [`../parte2/`](../parte2/): eles criam `sys2`, e o `09-parte3.sql` falha com `ERROR 1049: Unknown database 'sledger'`.

Efeitos fora do schema: o script recria os usuários `analista`, `operador`, `compliance`, `auditor` e `dba` (`@localhost`) e os papéis `r_*`, e grava `binlog_expire_logs_seconds` com `SET PERSIST`. Rode em uma instância de laboratório.

## Senhas

As senhas dos usuários de laboratório foram trocadas por placeholders (`TROQUE_ESTA_SENHA_1` a `TROQUE_ESTA_SENHA_5`). **Troque todas antes de rodar em qualquer servidor que não seja descartável.**

## Diferenças entre os arquivos

- `09-parte3.sql` e `parte3-relatorio.md` são o trecho entregue e descrevem **4 perfis** (analista, operador, auditor, DBA). `Sledger-PjBL-Final.sql` é a versão mais recente e tem **5**: acrescenta `compliance`, `GRANT` por coluna em `Saque` e os privilégios globais do DBA para backup.
- O banco se chama `sledger` em `Sledger-PjBL-Final.sql` e `09-parte3.sql`, e `sys2` em [`../parte2/`](../parte2/) e no relatório.
- Em macOS e Windows (`lower_case_table_names` 1 ou 2), o `DROP SCHEMA sledger` do script também apaga um schema `Sledger`, como o da Parte 1 (`../sql/01-ddl.sql`).
