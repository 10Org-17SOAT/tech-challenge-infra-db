# tech-challenge-infra-db

Infraestrutura do banco de dados gerenciado provisionada com Terraform — Tech Challenge FIAP (SOAT 17), Fase 3.

> Este é o README inicial (Marco 1 da Fase 3). A versão completa, com execução, deploy, diagramas e documentação da API, será entregue na [#201](https://github.com/10Org-17SOAT/tech-challenge-17soat/issues/201).

## Propósito

Provisionar, como código, o banco PostgreSQL gerenciado usado pela aplicação
principal e pela função de autenticação.

## Escopo

**É responsabilidade deste repositório:**

- Instância RDS PostgreSQL e sua configuração (parâmetros, backup, criptografia)
- Acesso de rede ao banco (sub-redes e security groups)
- Geração e entrega das credenciais de acesso
- Outputs consumidos pelos outros repositórios (endpoint e credenciais)
- Pipeline de CI/CD da infraestrutura

**Não é responsabilidade deste repositório:**

- Schema, migrações e dados (ficam com a aplicação, em `tech-challenge-17soat`)
- Rede base e cluster (`tech-challenge-infra-k8s`)
- Função de autenticação (`tech-challenge-lambda`)

## Tecnologias previstas

- Terraform
- AWS RDS (PostgreSQL)
- GitHub Actions

## Repositórios do projeto

A solução da Fase 3 está dividida em quatro repositórios, cada um com uma responsabilidade:

| Repositório | Responsabilidade |
|---|---|
| [`tech-challenge-lambda`](https://github.com/10Org-17SOAT/tech-challenge-lambda) | Função serverless de autenticação, em Go: recebe o CPF, consulta o cliente no banco e devolve um JWT |
| [`tech-challenge-infra-k8s`](https://github.com/10Org-17SOAT/tech-challenge-infra-k8s) | Terraform da infraestrutura do cluster: rede (VPC, sub-redes) e cluster EKS |
| [`tech-challenge-infra-db`](https://github.com/10Org-17SOAT/tech-challenge-infra-db) | Terraform do banco gerenciado: instância RDS PostgreSQL, acesso de rede, parâmetros, credenciais e backup |
| [`tech-challenge-17soat`](https://github.com/10Org-17SOAT/tech-challenge-17soat) | Aplicação principal (API NestJS): código, schema e migrações do banco, imagem Docker e manifests Kubernetes |

Dependências previstas entre eles:

```text
infra-k8s ──(VPC, sub-redes)───────────▶ infra-db
infra-k8s ──(cluster EKS)──────────────▶ aplicação
infra-db  ──(endpoint, credenciais)────▶ aplicação, lambda
lambda    ──(JWT do cliente)───────────▶ chamadas às rotas protegidas da aplicação
```

## Fluxo de branches

Os quatro repositórios seguem o mesmo fluxo:

- `develop`: integração; toda mudança entra por Pull Request a partir de uma branch de feature
- `staging`: homologação
- `main`: produção, protegida; só recebe mudanças por Pull Request

## Status

Em construção. Próximas entregas:

- [#173](https://github.com/10Org-17SOAT/tech-challenge-17soat/issues/173) provisionar o banco gerenciado
- [#174](https://github.com/10Org-17SOAT/tech-challenge-17soat/issues/174) validar rede, permissões, secrets e conectividade
- [#175](https://github.com/10Org-17SOAT/tech-challenge-17soat/issues/175) documentar outputs e instruções de provisionamento
- [#200](https://github.com/10Org-17SOAT/tech-challenge-17soat/issues/200) modelo ER e justificativa da escolha do banco
