# Plans and billing

`BILLING_MODE` decides whether plans exist:

| | |
|---|---|
| `off` (default) | No limits. `GET /v1/billing` answers `{mode: "off"}` and the app hides the page |
| `demo` | Plans, limits and invoices, with a checkout that **takes no money** |

Turning it on applies the limits to existing accounts as well.

## Plans

| | Free | Pro | Trial |
|---|---|---|---|
| Seats | 3 | as many as paid for | unlimited |
| Boards | 5 | unlimited | unlimited |
| Lasts | | one month or year | 14 days, once per account |

Viewers and guests do not use a seat. Prices come from `BILLING_PRICE_MONTH`
and `BILLING_PRICE_YEAR`: per seat, in the minor unit of `BILLING_CURRENCY`.
The defaults are placeholders.

Pro is prepaid and does not renew by itself. When it ends the account is on
Free again. Nothing is removed: limits only refuse *adding* people or boards,
with 402 `plan_limit_seats` or `plan_limit_boards` and the `limit`.

## Endpoints

Account admins only.

| | |
|---|---|
| `GET /v1/billing` | Plan, usage, prices and invoices |
| `POST /v1/billing/trial` | Start the trial |
| `POST /v1/billing/checkout` | `{seats, interval: month\|year}`: invoice for the next period. Renewing early extends the current one and keeps its seats |
| `POST /v1/billing/seats` | `{seats}`, the new total: invoice for the rest of the period |
| `POST /v1/billing/invoices/:id/pay-demo` | Demo only: mark an invoice paid |

A new checkout cancels the previous unpaid invoice.

## Adding a payment provider

1. Add a mode for it beside `demo` in `config/env.ts`, and return the provider's
   payment link with the invoice.
2. In its webhook, verify the signature, amount and currency, then call
   `BillingService.settle`. It may be called more than once for an invoice.
