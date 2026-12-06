# Sledger — Parte 3 (RA3)

Controle de acesso (perfis e papéis), transações, otimização com índice e plano de backup, em **MySQL 8** (InnoDB).

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `Sledger-PjBL-Final.sql` | Script completo das Partes 1, 2 (inclui consultas, alterações e consultas do professor) e 3, na ordem certa, para rodar **do zero** no schema `sledger` |
| `09-parte3.sql` | Só a Parte 3: papéis e usuários (DCL), transferência com `START TRANSACTION`, stored procedure com `ROLLBACK`, índice `idx_mov_status_data` e `EXPLAIN` antes e depois, retenção do binlog |
| `parte3-relatorio.md` | Relatório da Parte 3 com justificativas, testes e saídas |

## Ordem de execução

Em um MySQL 8 local, como `root`:

```bash
mysql -u root < Sledger-PjBL-Final.sql
```

É o único comando necessário. O script apaga e recria o schema `sledger`, roda a falha proposital da seção 9.2 (`ERROR 1644`) dentro de uma procedure que a captura e segue até o fim. Testado em MySQL 26.10 (Community), sem nenhuma linha em `stderr`.

Efeitos fora do schema: o script recria os usuários `analista`, `operador`, `compliance`, `auditor` e `dba` (`@localhost`) e os papéis `r_*`, e grava `binlog_expire_logs_seconds` com `SET PERSIST`. Rode em uma instância de laboratório.

## Senhas

As senhas dos usuários de laboratório foram trocadas por placeholders (`TROQUE_ESTA_SENHA_1` a `TROQUE_ESTA_SENHA_5`). **Troque todas antes de rodar em qualquer servidor que não seja descartável.**

## Diferenças entre os arquivos

- `09-parte3.sql` e `parte3-relatorio.md` descrevem **4 perfis** (analista, operador, auditor, DBA). `Sledger-PjBL-Final.sql` é a versão mais recente e tem **5**: acrescenta `compliance`, `GRANT` por coluna em `Saque` e os privilégios globais do DBA para backup.
- `09-parte3.sql` usa o schema `sledger`; os scripts da pasta [`../parte2/`](../parte2/) criam `sys2` (o relatório também fala em `sys2`). Por isso `09-parte3.sql` **não roda logo depois** de `parte2/01-ddl.sql` a `03-dados.sql` (`ERROR 1049: Unknown database 'sledger'`). Use `Sledger-PjBL-Final.sql`.
- Em macOS e Windows (`lower_case_table_names` 1 ou 2), o `DROP SCHEMA sledger` do script também apaga um schema `Sledger`, como o da Parte 1 (`../sql/01-ddl.sql`).
