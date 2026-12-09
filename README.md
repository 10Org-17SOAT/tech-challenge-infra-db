# tech-challenge-infra-db

Infraestrutura de banco de dados gerenciado provisionada com Terraform - Tech Challenge FIAP

PostgreSQL no RDS, privado, sem rota para a internet, só com TLS (`rds.force_ssl`) e com a porta 5432 aberta apenas para o security group do nó K3s.

## Dependências

A VPC (`<project_name>-vpc`) e o security group do nó K3s (`<project_name>-k3s-sg`) **não** são criados aqui. Eles são procurados por nome (`network.tf`), então:

- a stack de rede precisa ter sido aplicada antes desta;
- as duas stacks precisam usar o mesmo `project_name` e a mesma região.

## Uso

```bash
cp terraform.tfvars.example terraform.tfvars    # ou use -var-file=production.tfvars
terraform init -backend-config=backend.hcl      # bucket e região do state (arquivo ignorado pelo Git)
terraform plan -var-file=production.tfvars
terraform apply -var-file=production.tfvars
```

O state fica no mesmo bucket S3 da aplicação, na chave `tech-challenge-soat/database.tfstate`. Ele guarda a senha do banco em texto puro, por isso o backend é cifrado e não existe state local.

## Outputs

São o contrato com o repositório da aplicação: `db_host`, `db_port`, `db_name`, `db_username`, `db_password` (sensível) e `db_security_group_id`. Renomear ou remover um deles quebra o deploy da aplicação.

```bash
terraform output -raw db_password
```

## CI

`.github/workflows/ci.yml` roda em todo PR e push para `develop` e `main`:

| Verificação | O que pega |
|---|---|
| `terraform fmt -check -recursive` | Formatação fora do padrão |
| `terraform init -backend=false` + `validate` | Sintaxe, referências e tipos inválidos, sem precisar de credenciais |
| Plan guard | Garante que `.github/scripts/terraform-plan-guard.sh` continua recusando planos com delete ou replace |

Não há `plan` em PR: o plan precisa de credenciais e do state real.

## Deploy

`.github/workflows/deploy.yml` roda quando o CI passa em um push na `main`, ou à mão pela aba Actions (só a partir da `main`): `plan` → plan guard → `apply`. Ele não cria o banco duas vezes: aplica o mesmo state, então um commit sem mudança de infra termina em `No changes`.

Configuração no GitHub (Settings → Environments → `production`, com a regra de branch restrita à `main`):

| Tipo | Nome | Valor |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | Credenciais do usuário IAM do CI |
| Variable | `TF_STATE_BUCKET` | Bucket do state (o mesmo do repo da aplicação) |
| Variable | `AWS_REGION` | `us-east-2` |

Ordem entre repositórios: a rede (VPC e security group do K3s) é aplicada antes deste repo, e o deploy da aplicação depois, porque ele lê os outputs daqui.

## Migração do state (uma vez)

O banco nasceu no repositório da aplicação (`tech-challenge-17soat/infra`). Para que este repositório passe a ser dono dele **sem recriar nada na AWS**, os recursos são movidos de um state para o outro por `scripts/migrate-state.sh`. Quem sobe o ambiente do zero não precisa disso.

Ordem:

1. **Merge, na `main` da aplicação, do PR que remove o `database.tf`.** O deploy dela vai falhar no plan guard (o plano mostra os deletes do banco), e é isso que se quer: nada é destruído e nada mais é aplicado até a migração.
2. **Rodar o script**, sem nenhum dos dois pipelines em andamento:
   ```bash
   export TF_STATE_BUCKET=<bucket> AWS_REGION=us-east-2
   scripts/migrate-state.sh ../tech-challenge-17soat
   ```
   Ele mostra o que vai para cada state e só envia depois de você digitar `yes`. Guarda um backup do state da aplicação num diretório temporário (apague depois: contém a senha).
3. **`terraform plan -var-file=production.tfvars` aqui**: não pode haver mudança em recurso, só os outputs sendo adicionados.
4. **Merge deste repositório na `main`.** O deploy aplica e grava os outputs.
5. **Rodar de novo o deploy da aplicação** (Actions → *CD - Deploy K8s*). O plano dela fica sem deletes e ela lê os dados do banco do state novo.

Se algo der errado antes do passo 2 enviar os states, nada mudou. Depois dele, o backup permite voltar com `terraform state push`.

## Mudanças destrutivas

Destruir ou recriar o RDS perde dados. O plan guard recusa qualquer plano com `delete`, e essas mudanças são sempre feitas à mão, de propósito. Para destruir o banco: `db_deletion_protection = false`, `apply`, e só então `destroy`. Um snapshot final é mantido.
