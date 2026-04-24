# sqs

Repositorio del flujo de pago asíncrono. Contiene las 3 lambdas que procesan el pago a través de colas SQS, la tabla DynamoDB y los roles IAM.

## ¿Qué despliega?

- **DynamoDB** tabla `payment` con `traceId` como partition key
- **SQS** — 3 colas principales y sus DLQs:
  - `start-payment-sqs`
  - `check-balance-sqs`
  - `transaction-sqs`
- **IAM** roles y políticas para las lambdas
- **Lambda start-payment** — Crea el registro en DynamoDB con status `INITIAL` y envía a `check-balance-sqs`
- **Lambda check-balance** — Verifica el saldo de la tarjeta, actualiza a `IN_PROGRESS` y envía a `transaction-sqs`
- **Lambda transaction** — Ejecuta el cobro en el API de transacciones y actualiza a `FINISH`

## Requisitos

- Terraform >= 1.3.0
- Python 3.11
- No depende de otros repositorios — puede desplegarse segundo

## Instalar dependencias de las lambdas

```cmd
cd src/start_payment
pip install -r requirements.txt -t .

cd ../check_balance
pip install -r requirements.txt -t .

cd ../transaction
pip install -r requirements.txt -t .
```

## Cómo desplegar

```bash
cd terraform
terraform init
terraform apply -var-file="terraform.tfvars"
```

## Variables requeridas en terraform.tfvars

```hcl
aws_region          = "us-east-1"
project_name        = "parcial2"
environment         = "dev"
dynamodb_table_name = "payment"

first_corte_api_url       = "<url_api_transacciones>"
first_corte_cards_api_url = "<url_api_cards>"
```

## Estados de una transacción

| Estado | Descripción |
|--------|-------------|
| `INITIAL` | Transacción creada, esperando procesamiento |
| `IN_PROGRESS` | Verificando saldo |
| `FINISH` | Cobro exitoso |
| `FAILED` | Error en el proceso (saldo insuficiente u otro) |

## Flujo completo

```
start-payment-sqs
  → Lambda start-payment (INITIAL)
  → check-balance-sqs
  → Lambda check-balance (IN_PROGRESS)
  → transaction-sqs
  → Lambda transaction (FINISH / FAILED)
```