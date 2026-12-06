<!-- ENZO-PORTFOLIO-BRAND -->
<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:111111,100:D97706&height=165&section=header&text=Sledger&fontSize=42&fontColor=ffffff&animation=fadeIn&fontAlignY=35&desc=Double-entry%20digital-asset%20custody%20and%20proof-of-reserves%20project.&descAlignY=57&descSize=14" alt="Sledger" />
</p>

<p align="center"><strong>MySQL · Data Modeling · FinTech</strong></p>

---

# Sledger — Arquitetura de Banco de Dados (PUCPR)

Sistema de custódia de criptomoedas com partida dobrada e prova de reservas — projeto PjBL completo, **Partes 1, 2 e 3**.

## Integrantes

Projeto em dupla.

## Partes do projeto

| Parte | Conteúdo | Pasta |
|---|---|---|
| 1 | Modelagem: minimundo, modelo conceitual, justificativas, ADRs, diagrama ER e DDL | [`docs/`](docs/) e [`sql/`](sql/) |
| 2 | DDL corrigido, melhorias M1–M7, carga simulada, validação e testes (MySQL 8) | [`parte2/`](parte2/) |
| 3 | Controle de acesso (perfis e papéis), transações, índice com `EXPLAIN` e plano de backup | [`parte3/`](parte3/) |

## Como rodar

Em um MySQL 8 local, como `root`. Cada parte tem a sua própria ordem de execução no `README.md` da pasta.

1. **Parte 1**: `mysql -u root -p < sql/01-ddl.sql` (schema `Sledger`) e depois `sql/02-verificacao.sql`. No MySQL Workbench: **File → Open SQL Script** → `sql/01-ddl.sql` → Execute.
2. **Parte 2**: os scripts de [`parte2/`](parte2/), na ordem do [`parte2/README.md`](parte2/README.md) (schema `sys2`).
3. **Parte 3**: um único script, [`parte3/Sledger-PjBL-Final.sql`](parte3/Sledger-PjBL-Final.sql), que roda do zero no schema `sledger`: `mysql -u root < parte3/Sledger-PjBL-Final.sql`. Ele já refaz as Partes 1 e 2 (sem as consultas e alterações da Parte 2), então não precisa rodar os passos 1 e 2 antes. `parte3/09-parte3.sql` e `parte3/parte3-relatorio.md` são o trecho entregue da Parte 3 e não são para executar. Antes, troque as senhas placeholder dos usuários (ver [`parte3/README.md`](parte3/README.md)).

## Entrega da Parte 1 (`docs/` + `sql/`)

| Arquivo | Conteúdo |
|---------|----------|
| [`docs/00-declaracao-uso-ia.md`](docs/00-declaracao-uso-ia.md) | Declaração PUCPR 274/2024 (incluir no PDF) |
| [`docs/01-minimundo.md`](docs/01-minimundo.md) | Minimundo |
| [`docs/02-modelo-conceitual.md`](docs/02-modelo-conceitual.md) | Modelo conceitual + print do ER |
| [`docs/03-justificativas-tecnicas.md`](docs/03-justificativas-tecnicas.md) | Justificativas (PK, FK, normalização) |
| [`docs/err/`](docs/err/) | Diagrama ER (Workbench `.mwb` + PDF) |
| [`docs/adr/`](docs/adr/) | Decisões de modelagem (ADRs 0001–0004) |
| [`sql/01-ddl.sql`](sql/01-ddl.sql) | DDL MySQL 8 |
| [`sql/02-verificacao.sql`](sql/02-verificacao.sql) | Consultas de evidência: partida dobrada, saldo e prova de reservas |

## Decisões principais

1. Saldo derivado — sem coluna em `Conta`
2. Lançamento contábil só após confirmação on-chain
3. Reserva temporária em `ReservaSaldo`
4. Modelo custodial; herança Movimentação → Depósito \| Saque

<!-- ENZO-PORTFOLIO-BRAND-FOOTER -->
<p align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:111111,100:D97706&height=85&section=footer" alt="Footer" />
</p>
