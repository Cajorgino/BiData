# Business Rules — Arcade Analytics

Documented defaults for implementation (per approved architecture).

## Initial Charge vs Recharge

- **Enunciado:** "The first purchase a customer makes is considered an Initial Charge while the following purchases are considered Recharges."
- **Scope (implementado):** Primeira `SALE` por **(LocationId, CustomerId)** — alinhado aos KPIs por local do Report 1; ordenação por `Timestamp`, desempate `ProductName`, `ProductValue`.
- **Initial:** `SaleRank = 1` → `ChargeType = 'INITIAL'`.
- **Recharge:** `SaleRank > 1` → `ChargeType = 'RECHARGE'`.
- Packages (Gold/Silver/Bronze) follow the same temporal rule; they are not upsell-eligible.

## Visit & Returning Customer

- **Visit day:** Customer has at least one `SALE` or `PLAY` at the location on that calendar date.
- **Returning Customer Rate (period):**
  - Denominator: distinct customers with `VisitFlag = 1` in the filtered period at the location.
  - Numerator: customers with visits on calendar day **D** and **D+1**, both days within the period.

## Report 1 — Averages (denominators)

| KPI | Numerator | Denominator |
|-----|-----------|-------------|
| Avg Plays per Customer | Total Plays | Distinct customers with ≥1 PLAY in period |
| Avg Spend per Customer | Total Spend (SALE) | Distinct customers with ≥1 SALE in period |
| Avg Initial Charge per Customer | Initial spend in period | Distinct customers with an INITIAL sale **in** period |
| Avg Recharge per Customer | Recharge spend in period | Distinct customers with ≥1 RECHARGE in period |
| Avg Recharge per Sale | Recharge spend in period | Count of RECHARGE sales in period |
| Recharge Rate | Customers with ≥1 recharge in period | Customers with ≥1 sale in period |

## Period Grain

- **D:** `PeriodStartDate` = calendar date.
- **W:** Monday–Sunday; `PeriodStartDate` = Monday (`DATEFIRST 1`).
- **M:** `PeriodStartDate` = first day of month.

## Upsell (Report 2)

- **Pares oficiais:** Card $20→Offer $25 (+$5), Card $40→Offer $50 (+$10), Card $70→Offer $90 (+$20), Card $90→Offer $130 (+$40).
- **Eligible sale (conversão):** transação com produto **Card** ou **Offer** do par (decisão de upsell); Packages ficam fora.
- **Upsell chosen:** transação com produto **Offer**.
- **Conversion Rate:** `UpsellChosenSaleCount / EligibleSaleCount` (transações, não clientes).
- **Uplift:** From `dw.DimUpsellPair.UpliftAmount` when Offer purchased.
- **Non-Upsell spend:** All sale amount where product is not an Offer upsell product.
