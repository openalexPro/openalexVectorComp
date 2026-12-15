# Inspect OpenAI batch state for a label

Inspect OpenAI batch state for a label

## Usage

``` r
batch_status_openai(project_folder, label = "corpus", refresh_remote = TRUE)
```

## Arguments

- project_folder:

  Project root directory.

- label:

  Embedding label.

- refresh_remote:

  Logical; if `TRUE`, refresh non-terminal job statuses from OpenAI
  before returning.

## Value

A data frame with one row per tracked job.
