---
name: openalex-vectorcomp
description: Embed and rank a literature corpus with openalexVectorComp — turn titles and abstracts of a Parquet corpus into embeddings (local TEI server, Hugging Face, OpenAI or the OpenAI Batch API), measure how close each work is to a set of reference (known relevant) papers by cosine distance or a reference-area (ridge) model, convert distances to scores and calibrate a cut-off threshold from labelled works. Use when the user asks to embed a corpus, run embed_corpus(), set up an embedding backend or API key, compute semantic similarity to seed papers, score or rank works for screening, pick a relevance threshold, plot embeddings, or run the openalexVectorComp demo.
---

# openalexVectorComp: embeddings, distances and relevance scores

openalexVectorComp works in a **project folder**. The corpus to rank and the
reference works (known relevant papers) are Parquet datasets in subfolders, with
the columns `id`, `title`, `abstract`. Every step writes Parquet below the same
project folder, streaming in batches, so large corpora do not need to fit in memory.

## 1. Choose a backend

```r
library(openalexVectorComp)
be <- backend_config(provider = "tei", base_url = "http://localhost:3000")  # local TEI server
be <- backend_config(provider = "hf")      # Hugging Face, default model BAAI/bge-small-en-v1.5
be <- backend_config(provider = "openai")  # default model text-embedding-3-small
be <- backend_specter2_tei(port = 8080L)   # local TEI serving SPECTER2 (vignette specter2-setup)
backend_info(be)                           # provider, model_id, dim, max_batch_size
```

Other arguments: `model`, `max_batch_size`, `timeout` (60 s), `retries` (3).
A TEI server is started outside R, e.g.
`text-embeddings-router --model-id BAAI/bge-small-en-v1.5 --port 3000`
(vignette `tei-server-operations`).

## 2. API key (hf, openai)

The bearer token is read with openalexEcosystemCore from the keyring entry named by
the `api_key` setting (default `API_embedding`):

```r
keyring::key_set("API_embedding")
openalexEcosystemCore::eco_set("openalexVectorComp", api_key = "API_openai_ipbes")  # other entry
```

On CI or servers: `R_KEYRING_BACKEND=env` and an environment variable named like the
entry. `OVC_API_TOKEN` is no longer read.

## 3. Embed corpus and reference works

```r
embed_corpus(project_folder = "my_project", backend = be,
             corpus_name = "corpus", label = "corpus")
embed_corpus(project_folder = "my_project", backend = be,
             corpus_name = "reference_corpus", label = "reference")
```

- `corpus_name`: folder below `project_folder` (default `"corpus"`); `label`
  (default `corpus_name`) names the partition the later steps refer to.
- Text is title + cleaned abstract from `clean_abstract_for_embedding()`
  (`mode = "lenient"`, works without abstract keep their title). Change with
  `cleaner_args = list(mode = "strict", no_abstract_policy = "discard")` or your own
  `text_preprocessor` (vignette `abstract-cleaning`).
- `overwrite = FALSE` skips rows whose `id` + `text_hash` are already embedded, so a
  re-run only embeds new or changed works; `overwrite = TRUE` deletes the model's
  embeddings first.
- `dry_run = TRUE` writes `project_folder/<corpus_name>_dryrun.parquet` and calls no API.
- `save_text = FALSE` stores only `text_hash`, not the cleaned text.

Large OpenAI jobs: the asynchronous Batch API instead of `embed_corpus()`
(vignette `openai-batch-async`):

```r
be <- backend_config(provider = "openai")
batch_submit_openai(project_folder = "my_project", backend = be, label = "corpus")
batch_status_openai(project_folder = "my_project", label = "corpus")
batch_collect_openai(project_folder = "my_project", backend = be, label = "corpus")
```

## 4. Distances and scores

Cosine distance of every corpus work to every reference work and to the reference
centroid:

```r
d <- distance_reference_cosine(project_folder = "my_project",
       embeddings_dir = "model_id=BAAI_bge-small-en-v1.5",
       corpus_label = "corpus", reference_label = "reference")
score_reference_cosine(distance_parquet = d, method = "linear")  # or "exponential", alpha
```

Reference-area (ridge) model: centroid + regularised covariance of the reference
embeddings, Mahalanobis-style `area_distance` per corpus work:

```r
d <- distance_ridge(project_folder = "my_project",
                    reference_label = "reference", corpus_label = "corpus")
s <- score_ridge(distance_parquet = d, alpha = 0.5)   # relevance_score = exp(-alpha * d)
```

`distance_ridge()` fits and saves `project_folder/ridge_fit.rds` unless `fit_path`
points to a fit made earlier with `fit_ridge(embeddings, reference_label, output)`.

## 5. Threshold

With a Parquet dataset of labelled works (`id`, `label` 0/1):

```r
best <- calibrate_threshold(scores_parquet = s, score_col = "relevance_score",
                            labels_parquet = "my_project/labels",
                            metric = "precision_at_recall", recall_min = 0.95)
best$th
```

Default `metric = "f1"`; `recall_min` only counts for `"precision_at_recall"`.

## Output layout (below `project_folder`)

```
embeddings/model_id=<model>/embed_model.yaml
embeddings/model_id=<model>/label=<label>/batch=<n>/...
distance_reference_cosine/model_id=…/corpus_label=…/reference_label=…/pairwise-cosine.parquet
score_reference_cosine/…            (same partitions)
distance_ridge/model_id=…/corpus_label=…/reference_label=…/
score_ridge/…                       (same partitions)
ridge_fit.rds
openai_batch/model_id=…/label=…/    (batch work files)
```

`model_id` is the model name with `/` replaced by `_`. The model is recorded in
`embed_model.yaml` (`backend_read()` / `backend_save()`).

## Explore and demo

- `plot_embeddings_pca(embeddings, labels)`, `plot_embeddings_umap(…)`.
- `run_demo_openalex(demo_dir = …, render = FALSE)` builds a demo project with
  fixtures and a Quarto analysis; `run_demo_openai()` the same with OpenAI batch
  embeddings, finished later with `demo_finalize_openai_batch()`.

## Pitfalls

- Compare only embeddings of **one model**. `distance_reference_cosine()` defaults to
  `embeddings_dir = "model_id=BAAI_bge-small-en-v1.5"`; set it for any other model.
  `distance_ridge()` picks the model folder only when there is exactly one.
- Corpus and reference works must be embedded with distinct `label`s.
- `distance_reference_cosine()` builds the full matrix in memory; `max_cells`
  (5e7) stops it on very large corpus × reference sizes. Use the ridge model then.
- Scores rank works; they do not replace screening. Report the model, the reference
  set and the threshold criterion.

## Related skills

- `openalex-screen-relevance`: the screening workflow this package serves.
- `openalex-build-corpus`, `openalex-snowball-search`: get the corpus and
  reference works.
- `openalex-ecosystemcore`: settings and the `API_embedding` keyring entry.
