# Contract: Exchange-Rate Service

**Feature**: Personal Budget Tracking (MoneyFlo)
**Date**: 2026-12-05
**Type**: External HTTPS API used by the iOS app

## Provider

**Frankfurter** (ECB reference rates), accessed over HTTPS. No API key, no account, no billing. Only currency identifiers are sent.

## Endpoint

```
GET https://api.frankfurter.app/latest
```

Query parameters:

| Parameter | Required | Example | Notes |
|-----------|----------|---------|-------|
| `from` | yes | `CAD` | Base currency: one of INR, CAD, EUR |
| `to` | yes | `INR,EUR` | Comma-separated quote currencies |

The host responds with an HTTP 301 to `api.frankfurter.dev`; `URLSession` follows redirects automatically. The app may use the final URL directly.

## Response

`200 OK`, `application/json`:

```json
{
  "amount": 1.0,
  "base": "CAD",
  "date": "2026-12-04",
  "rates": {
    "EUR": 0.64885,
    "INR": 65.164
  }
}
```

| Field | Type | Meaning |
|-------|------|---------|
| `amount` | number | Always 1 for this endpoint |
| `base` | string | Source currency code |
| `date` | string (ISO date) | Rate effective date |
| `rates` | object | Quote currency → rate |

Verified on 2026-12-05. Rates update on ECB working days.

## Client requirements

1. Convert JSON numeric rates to `Decimal` via string parsing where possible; never use binary floating point for money.
2. Cache the latest successful rate per pair with its effective date, source, and fetch timestamp.
3. Treat rates older than one day as stale and refresh opportunistically; never block an entry on a refresh.
4. Manual override (per member) takes precedence for new entries until changed. Overrides never modify already-locked entries.
5. Store the rate, source, and timestamp on every transaction/transfer at save (locked rate).
6. On network failure, timeout, or malformed response: fall back to the last-known rate marked stale, or prompt for a manual rate in the same entry flow.
7. Timeout ≤ 10 seconds; one retry with backoff; throttle to at most one refresh per pair per hour per device unless the member explicitly refreshes.
8. Never include transaction amounts, account names, balances, or member identifiers in requests. Only currency codes.

## Internal provider contract

```swift
protocol ExchangeRateProviding {
    func rate(from: CurrencyCode, to: CurrencyCode) async throws -> ExchangeRateQuote
}

struct ExchangeRateQuote {
    let from: CurrencyCode
    let to: CurrencyCode
    let rate: Decimal
    let source: RateSource   // .automatic or .manual
    let effectiveDate: Date?
    let fetchedAt: Date
}
```

- Errors: `.network`, `.invalidResponse`, `.unsupportedPair`, `.noRateAvailable`.
- The service must be injectable for tests (stub provider) and must not expose Firebase or UI types.
- Manual overrides are stored in the member profile and surfaced by the service as a quote with `source == .manual`.

## Fallback provider (optional, not required for v1)

`open.er-api.com/v6/latest/{base}` was verified reachable and returns a compatible rates map. It is documented only as a future swap candidate behind the same protocol; v1 ships Frankfurter only.
