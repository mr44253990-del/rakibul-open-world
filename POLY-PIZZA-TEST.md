# Poly Pizza API Key Test

Date: 2026-11-27
Result: **VALID** ✅

## Correct usage (found via the official Poly Pizza MCP server source)

- Base URL: `https://api.poly.pizza/v1.1`
- Header: `x-auth-token: <key>` (NOT `Authorization:` and NOT `x-api-key:` — both of those return 401)
- Search endpoint: `GET /v1.1/search/<keyword>` (also `/v1.1/search?q=<keyword>`)

## Tests performed

| Test | Endpoint | Header | Status | Result |
|---|---|---|---|---|
| 1 | `GET /v1.1/search/tree` | `Authorization: <key>` | 401 | `{"error":"You need an API key to do that dingus"}` — wrong header name |
| 2 | `GET /v1.1/search?q=tree&limit=5` | `x-api-key: <key>` | 401 | Same error — wrong header name |
| 3 | `GET /v1.1/search/tree` | `x-api-key: <key>` | 401 | Same error — wrong header name |
| 4 | `GET /v1.1/search/tree` | `x-auth-token: <key>` | **200** | Works |
| 5 | `GET /v1.1/search/house` | `x-auth-token: <key>` | **200** | Works |

## What the key returned

- Search `tree`: **total 300 models**, 32 results on the first page.
  - 1st: "Tree" (ID `6Yjt8nIwLsD`), Licence CC-BY 3.0, Creator Marc Solà, 932 triangles, not animated.
  - 2nd: "Trees", CC0 1.0. 3rd: "Pine Trees", CC0 1.0.
- Search `house`: **total 134 models**, 32 results on the first page.
  - 1st: "Farm house", CC-BY 3.0.

## Conclusion

The API key is **valid and working**. Use header `x-auth-token` with base URL `https://api.poly.pizza/v1.1`. The key itself is not stored in this file or anywhere in the project — it was supplied by the user only for this test.

Note: Poly Pizza models are per-model CC0 / CC-BY licensed — check each model's `Licence` field and credit the creator where CC-BY requires it.
