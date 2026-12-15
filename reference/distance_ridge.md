# Compute corpus distance to a reference embedding area

Fits (or loads) a reference-area model from `reference_label` embeddings
and computes squared Mahalanobis distance for rows in `corpus_label`.

## Usage

``` r
distance_ridge(
  project_folder,
  reference_label = "reference",
  corpus_label = "corpus",
  fit_path = NULL,
  batch_size = 1e+05,
  regularization = 1e-06,
  verbose = TRUE,
  embeddings_dir = NULL
)
```

## Arguments

- project_folder:

  Project root containing `embeddings/`.

- reference_label:

  Label partition used to fit the reference area. Defaults to
  `"reference"`.

- corpus_label:

  Label partition to score. Defaults to `"corpus"`.

- fit_path:

  Optional path to an existing reference-area fit (`.rds`). If `NULL`, a
  new fit is created at `project_folder/ridge_fit.rds`.

- batch_size:

  Approximate number of rows per Arrow scan batch.

- regularization:

  Diagonal covariance regularization added before inversion.

- verbose:

  Logical; print progress messages.

- embeddings_dir:

  Model subfolder under `project_folder/embeddings`, e.g.
  `"model_id=BAAI_bge-small-en-v1.5"`. `NULL` (default) uses the only
  model there; with several models it must be given.

## Value

Invisibly the model output directory under
`project_folder/distance_ridge/model_id=<...>/corpus_label=<...>/reference_label=<...>/`.
