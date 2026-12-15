# Embed texts via configured backend

Uses the configured backend adapter to embed a character vector of
texts. For authenticated providers, the token is the key in the keyring
entry named by the `api_key` setting (default `"API_embedding"`; add the
key with `keyring::key_set("API_embedding")` or point the setting to
another entry with
`openalexEcosystemCore::eco_set("openalexVectorComp", api_key = "<entry>")`),
read with
[`openalexEcosystemCore::eco_key()`](https://rdrr.io/pkg/openalexEcosystemCore/man/eco_key.html).
The adapter sends it as a bearer token.

## Usage

``` r
backend_embed_texts(texts, backend = backend_config())
```

## Arguments

- texts:

  Character vector of input texts.

- backend:

  Backend configuration from
  [`backend_config()`](https://openalexpro.github.io/openalexVectorComp/reference/backend_config.md).

## Value

Numeric matrix with one row per text and columns `V1..Vd`.
