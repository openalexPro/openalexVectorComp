# Create and optionally run an OpenAI-based demo project via Quarto

Uses the same demo structure as
[`run_demo_openalex()`](https://openalexpro.github.io/openalexVectorComp/reference/run_demo_openalex.md),
but configures an OpenAI backend. The key is used for the duration of
the call, including the Quarto render.

## Usage

``` r
run_demo_openai(
  api_key = openalexEcosystemCore::eco_key("openalexVectorComp"),
  demo_dir = file.path(getwd(), "demos", "openai"),
  render = TRUE,
  model = "text-embedding-3-small",
  max_corpus = 100,
  max_reference = 10,
  overwrite = FALSE,
  quarto_file = "openai_demo_analysis.qmd",
  verbose = TRUE
)
```

## Arguments

- api_key:

  OpenAI API key. Defaults to the key in the keyring entry named by the
  `api_key` setting (default `"API_embedding"`), read with
  [`openalexEcosystemCore::eco_key()`](https://rdrr.io/pkg/openalexEcosystemCore/man/eco_key.html).
  Must be a non-empty string.

- demo_dir:

  Demo workspace directory. Defaults to
  `file.path(getwd(), "demos", "openai")`.

- render:

  Logical; if `TRUE` (default), run `quarto render` on the copied
  template.

- model:

  OpenAI embedding model id. Defaults to `"text-embedding-3-small"`.

- max_corpus:

  Maximum number of corpus fixture rows to copy.

- max_reference:

  Maximum number of reference fixture rows to copy.

- overwrite:

  Logical; if `FALSE` (default), stop when demo-managed files already
  exist. If `TRUE`, refresh demo-managed files.

- quarto_file:

  Name of the analysis file created in `demo_dir`.

- verbose:

  Logical; print progress messages.

## Value

Invisibly returns a list with project paths and render status.
