make_tmp_corpus_project <- function() {
  td <- tempfile("ovc_embed_")
  dir.create(td, recursive = TRUE, showWarnings = FALSE)
  corpus_dir <- file.path(td, "corpus")
  dir.create(corpus_dir, recursive = TRUE, showWarnings = FALSE)
  corpus <- data.frame(
    id = c("W1", "W2"),
    title = c("Alpha", "Beta"),
    abstract = c("A abstract", "B abstract"),
    stringsAsFactors = FALSE
  )
  arrow::write_dataset(corpus, path = corpus_dir, format = "parquet")
  td
}

testthat::test_that("embed_texts forwards to embedding backend adapter", {
  seen <- NULL
  out <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_texts(
      texts = c("a", "b"),
      backend = list(provider = "hf")
    ),
    backend_embed_texts = function(texts, backend) {
      seen <<- list(texts = texts, backend = backend)
      matrix(c(1, 2, 3, 4), nrow = 2, byrow = TRUE)
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_equal(out, matrix(c(1, 2, 3, 4), nrow = 2, byrow = TRUE))
  testthat::expect_identical(seen$texts, c("a", "b"))
  testthat::expect_identical(seen$backend$provider, "hf")
})

testthat::test_that("HF/OpenAI/TEI adapter embedding functions handle batching", {
  hf_fun <- getFromNamespace(".embedding_embed_texts_hf", "openalexVectorComp")
  oa_fun <- getFromNamespace(
    ".embedding_embed_texts_openai",
    "openalexVectorComp"
  )
  tei_fun <- getFromNamespace(
    ".embedding_embed_texts_tei",
    "openalexVectorComp"
  )

  i <- 0L
  hf <- testthat::with_mocked_bindings(
    hf_fun(
      texts = c("a", "b", "c"),
      backend = list(
        provider = "hf",
        base_url = "https://router.huggingface.co/hf-inference",
        model = "BAAI/bge-small-en-v1.5",
        max_batch_size = 2L,
        retries = 0L
      )
    ),
    .embedding_with_retry = function(backend, fn) {
      i <<- i + 1L
      if (i == 1L) {
        list(c(1, 0), c(0, 1))
      } else {
        list(c(1, 1))
      }
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_equal(dim(hf), c(3L, 2L))
  testthat::expect_identical(colnames(hf), c("V1", "V2"))

  i <- 0L
  oa <- testthat::with_mocked_bindings(
    oa_fun(
      texts = c("a", "b", "c"),
      backend = list(
        provider = "openai",
        base_url = "https://api.openai.com/v1",
        model = "text-embedding-3-small",
        max_batch_size = 2L,
        retries = 0L
      )
    ),
    .embedding_with_retry = function(backend, fn) {
      i <<- i + 1L
      if (i == 1L) {
        list(
          data = list(
            list(embedding = c(1, 2)),
            list(embedding = c(3, 4))
          )
        )
      } else {
        list(data = list(list(embedding = c(5, 6))))
      }
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_equal(dim(oa), c(3L, 2L))
  testthat::expect_identical(colnames(oa), c("V1", "V2"))

  i <- 0L
  tei <- testthat::with_mocked_bindings(
    tei_fun(
      texts = c("a", "b", "c"),
      backend = list(
        provider = "tei",
        base_url = "http://localhost:3000",
        model = "dummy-model",
        max_batch_size = 2L,
        retries = 0L
      )
    ),
    .embedding_probe_tei = function(embed_url) {
      list(
        model = list(
          id = "dummy-model",
          requested_id = "dummy-model",
          embedding_dim = 2L
        ),
        server = list(
          max_client_batch_size = 2L,
          embed_url = "http://localhost:3000/embed"
        )
      )
    },
    .embedding_with_retry = function(backend, fn) {
      i <<- i + 1L
      if (i == 1L) {
        list(c(1, 1), c(2, 2))
      } else {
        list(c(3, 3))
      }
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_equal(dim(tei), c(3L, 2L))
  testthat::expect_identical(colnames(tei), c("V1", "V2"))
})

testthat::test_that("adapter functions error on malformed embedding payloads", {
  hf_fun <- getFromNamespace(".embedding_embed_texts_hf", "openalexVectorComp")
  oa_fun <- getFromNamespace(
    ".embedding_embed_texts_openai",
    "openalexVectorComp"
  )

  testthat::expect_error(
    testthat::with_mocked_bindings(
      hf_fun(
        texts = c("a", "b"),
        backend = list(
          provider = "hf",
          base_url = "https://router.huggingface.co/hf-inference",
          model = "BAAI/bge-small-en-v1.5",
          max_batch_size = 2L,
          retries = 0L
        )
      ),
      .embedding_with_retry = function(backend, fn) list(c(1, 2, 3)),
      .package = "openalexVectorComp"
    ),
    "Embedding count mismatch"
  )

  testthat::expect_error(
    testthat::with_mocked_bindings(
      oa_fun(
        texts = c("a"),
        backend = list(
          provider = "openai",
          base_url = "https://api.openai.com/v1",
          model = "text-embedding-3-small",
          max_batch_size = 2L,
          retries = 0L
        )
      ),
      .embedding_with_retry = function(backend, fn) list(data = NULL),
      .package = "openalexVectorComp"
    ),
    "did not contain `data`"
  )
})

testthat::test_that("OpenAI adapter accepts data.frame-shaped `data` payload", {
  oa_fun <- getFromNamespace(
    ".embedding_embed_texts_openai",
    "openalexVectorComp"
  )

  out <- testthat::with_mocked_bindings(
    oa_fun(
      texts = c("a", "b"),
      backend = list(
        provider = "openai",
        base_url = "https://api.openai.com/v1",
        model = "text-embedding-3-small",
        max_batch_size = 2L,
        retries = 0L
      )
    ),
    .embedding_with_retry = function(backend, fn) {
      list(
        data = data.frame(
          index = c(0L, 1L),
          object = c("embedding", "embedding"),
          embedding = I(list(c(1, 2), c(3, 4))),
          stringsAsFactors = FALSE
        )
      )
    },
    .package = "openalexVectorComp"
  )

  testthat::expect_equal(dim(out), c(2L, 2L))
  testthat::expect_identical(colnames(out), c("V1", "V2"))
  testthat::expect_equal(unname(out[1, ]), c(1, 2))
  testthat::expect_equal(unname(out[2, ]), c(3, 4))
})

testthat::test_that("embed_corpus respects overwrite and skip unchanged rows", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")

  model_dir <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      overwrite = FALSE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        rep(seq_along(texts), each = 2L),
        nrow = length(texts),
        byrow = TRUE,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )

  batch_files <- list.files(
    model_dir,
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  testthat::expect_length(batch_files, 1L)
  testthat::expect_true(any(grepl("label=corpus", batch_files, fixed = TRUE)))

  marker <- file.path(model_dir, "label=corpus", "to_be_deleted.txt")
  dir.create(dirname(marker), recursive = TRUE, showWarnings = FALSE)
  file.create(marker)
  testthat::expect_true(file.exists(marker))

  model_dir2 <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      overwrite = FALSE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        rep(seq_along(texts), each = 2L),
        nrow = length(texts),
        byrow = TRUE,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_identical(model_dir2, model_dir)
  batch_files_2 <- list.files(
    model_dir,
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  testthat::expect_length(batch_files_2, 1L)
  testthat::expect_true(file.exists(marker))

  model_dir3 <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      overwrite = TRUE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        rep(seq_along(texts), each = 2L),
        nrow = length(texts),
        byrow = TRUE,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_identical(model_dir3, model_dir)
  testthat::expect_false(file.exists(marker))
})

testthat::test_that("embed_corpus label partitions can coexist and overwrite is label-scoped", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")

  model_dir <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      label = "corpus",
      overwrite = FALSE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        1,
        nrow = length(texts),
        ncol = 2,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )

  testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      label = "reference",
      overwrite = FALSE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        2,
        nrow = length(texts),
        ncol = 2,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )

  corpus_files_before <- list.files(
    file.path(model_dir, "label=corpus"),
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  ref_files_before <- list.files(
    file.path(model_dir, "label=reference"),
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  testthat::expect_gt(length(corpus_files_before), 0L)
  testthat::expect_gt(length(ref_files_before), 0L)

  testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      label = "reference",
      overwrite = TRUE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        3,
        nrow = length(texts),
        ncol = 2,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )

  corpus_files_after <- list.files(
    file.path(model_dir, "label=corpus"),
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  ref_files_after <- list.files(
    file.path(model_dir, "label=reference"),
    pattern = "embeddings-.*[.]parquet$",
    recursive = TRUE,
    full.names = TRUE
  )
  testthat::expect_equal(sort(corpus_files_after), sort(corpus_files_before))
  testthat::expect_gt(length(ref_files_after), 0L)
})

testthat::test_that("embed_corpus accepts custom text_preprocessor and cleaner_args", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  seen_suffix <- NULL

  my_preprocessor <- function(df, suffix = "X") {
    text <- paste0("Title: ", df$title, " ", suffix)
    data.frame(
      id = as.character(df$id),
      text = text,
      text_hash = vapply(
        text,
        digest::digest,
        character(1),
        algo = "xxhash64",
        serialize = FALSE
      ),
      text_quality = "custom",
      stringsAsFactors = FALSE
    )
  }

  model_dir <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      overwrite = FALSE,
      text_preprocessor = function(df, suffix) {
        seen_suffix <<- suffix
        my_preprocessor(df, suffix = suffix)
      },
      cleaner_args = list(suffix = "YY"),
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        1,
        nrow = length(texts),
        ncol = 2,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )

  testthat::expect_identical(seen_suffix, "YY")
  ds <- arrow::open_dataset(
    model_dir,
    factory_options = list(exclude_invalid_files = TRUE)
  )
  testthat::expect_true("text" %in% names(ds))
  testthat::expect_true("text_quality" %in% names(ds))
  meta <- yaml::read_yaml(file.path(model_dir, "embed_model.yaml"))
  testthat::expect_true(is.list(meta$text_preprocessor))
  testthat::expect_identical(meta$text_preprocessor$name, "user_defined")

  model_dir_no_text <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      overwrite = TRUE,
      text_preprocessor = my_preprocessor,
      save_text = FALSE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      matrix(
        1,
        nrow = length(texts),
        ncol = 2,
        dimnames = list(NULL, c("V1", "V2"))
      )
    },
    .package = "openalexVectorComp"
  )
  ds_no_text <- arrow::open_dataset(
    model_dir_no_text,
    factory_options = list(exclude_invalid_files = TRUE)
  )
  testthat::expect_false("text" %in% names(ds_no_text))
})

testthat::test_that("embed_corpus validates text_preprocessor output contract", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")

  bad_missing <- function(df) {
    data.frame(id = df$id, text = "x", stringsAsFactors = FALSE)
  }
  testthat::expect_error(
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        batch_size = 2,
        text_preprocessor = bad_missing,
        verbose = FALSE
      ),
      embed_texts = function(texts, backend) {
        matrix(1, nrow = length(texts), ncol = 2)
      },
      .package = "openalexVectorComp"
    ),
    "must contain columns: .*text_hash"
  )

  bad_extra_id <- function(df) {
    data.frame(
      id = c(as.character(df$id), "NOT_IN_BATCH"),
      text = c(rep("Title: A", nrow(df)), "Title: B"),
      text_hash = c(rep("h", nrow(df)), "h2"),
      stringsAsFactors = FALSE
    )
  }
  testthat::expect_error(
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        batch_size = 2,
        text_preprocessor = bad_extra_id,
        verbose = FALSE
      ),
      embed_texts = function(texts, backend) {
        matrix(1, nrow = length(texts), ncol = 2)
      },
      .package = "openalexVectorComp"
    ),
    "returned ids not present"
  )
})

testthat::test_that("embed_corpus dry_run preprocesses but does not write embeddings", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  called <- FALSE

  model_dir <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      batch_size = 2,
      dry_run = TRUE,
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      called <<- TRUE
      stop("embed_texts should not be called in dry_run")
    },
    .package = "openalexVectorComp"
  )

  testthat::expect_false(called)
  testthat::expect_false(dir.exists(model_dir))

  preview_file <- file.path(
    proj,
    "corpus_dryrun.parquet"
  )
  testthat::expect_true(file.exists(preview_file))
  preview <- arrow::read_parquet(preview_file)
  testthat::expect_equal(nrow(preview), 2L)
  testthat::expect_true(all(
    c(
      "id",
      "title_original",
      "abstract_original",
      "cleaned_title",
      "cleaned_abstract",
      "text",
      "text_hash",
      "would_embed"
    ) %in%
      names(preview)
  ))
  testthat::expect_equal(sort(preview$id), c("W1", "W2"))
  testthat::expect_true(all(preview$would_embed))

  emb_root <- file.path(proj, "embeddings")
  if (dir.exists(emb_root)) {
    batch_files <- list.files(
      emb_root,
      pattern = "embeddings-.*[.]parquet$",
      recursive = TRUE,
      full.names = TRUE
    )
    testthat::expect_length(batch_files, 0L)
  } else {
    testthat::expect_false(dir.exists(emb_root))
  }
})

fake_embed_texts <- function(texts, backend) {
  matrix(
    1,
    nrow = length(texts),
    ncol = 2,
    dimnames = list(NULL, c("V1", "V2"))
  )
}

testthat::test_that("embed_corpus validates preprocessor, cleaner_args and model id", {
  proj <- make_tmp_corpus_project()
  testthat::expect_error(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      text_preprocessor = "x",
      verbose = FALSE
    ),
    "`text_preprocessor` must be a function"
  )
  testthat::expect_error(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      cleaner_args = "x",
      verbose = FALSE
    ),
    "`cleaner_args` must be a list"
  )
  testthat::expect_error(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = list(
        provider = "hf",
        base_url = "https://router.huggingface.co/hf-inference",
        model = NULL
      ),
      verbose = FALSE
    ),
    "Could not determine model id"
  )

  backend <- openalexVectorComp::backend_config(provider = "hf")
  run_pp <- function(pp) {
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        text_preprocessor = pp,
        verbose = FALSE
      ),
      embed_texts = fake_embed_texts,
      .package = "openalexVectorComp"
    )
  }
  testthat::expect_error(run_pp(function(df) "x"), "must return a data frame")
  testthat::expect_error(
    run_pp(function(df) {
      data.frame(id = rep(df$id[1], 2), text = "t", text_hash = c("a", "b"))
    }),
    "duplicated ids"
  )
})

testthat::test_that("embed_corpus verbose mode reports directories and progress", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  run <- function() {
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        batch_size = 1,
        verbose = TRUE
      ),
      embed_texts = fake_embed_texts,
      .package = "openalexVectorComp"
    )
  }

  msgs <- testthat::capture_messages(model_dir <- run())
  txt <- paste(msgs, collapse = "")
  testthat::expect_match(txt, "Created model output directory")
  testthat::expect_match(txt, "Wrote backend metadata")
  testthat::expect_match(txt, "Created label output directory")
  testthat::expect_match(txt, "Embedding 2 works in up to 2 shards")
  testthat::expect_match(txt, "Embedded 2 new/changed works")

  msgs2 <- testthat::capture_messages(run())
  txt2 <- paste(msgs2, collapse = "")
  testthat::expect_match(txt2, "Reusing existing model output directory")
  testthat::expect_match(txt2, "Reusing existing label output directory")

  meta <- yaml::read_yaml(file.path(model_dir, "embed_model.yaml"))
  testthat::expect_identical(
    meta$text_preprocessor$name,
    "clean_abstract_for_embedding"
  )
  testthat::expect_identical(meta$embedding_label, "corpus")
})

testthat::test_that("embed_corpus skips batches where the preprocessor keeps no rows", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  called <- FALSE
  model_dir <- testthat::with_mocked_bindings(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      text_preprocessor = function(df) {
        data.frame(id = df$id, text = "", text_hash = "h")
      },
      verbose = FALSE
    ),
    embed_texts = function(texts, backend) {
      called <<- TRUE
      fake_embed_texts(texts, backend)
    },
    .package = "openalexVectorComp"
  )
  testthat::expect_false(called)
  testthat::expect_length(
    list.files(
      model_dir,
      pattern = "embeddings-.*[.]parquet$",
      recursive = TRUE
    ),
    0L
  )
})

testthat::test_that("embed_corpus dry_run parses or reuses cleaned title/abstract", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  preview_file <- file.path(proj, "corpus_dryrun.parquet")

  parsing_pp <- function(df) {
    text <- c("Title: Alpha T\nAbstract: Alpha A", "Plain text without prefix")
    data.frame(
      id = df$id,
      text = text,
      text_hash = c("h1", "h2"),
      stringsAsFactors = FALSE
    )
  }
  msgs <- testthat::capture_messages(
    openalexVectorComp::embed_corpus(
      project_folder = proj,
      backend = backend,
      text_preprocessor = parsing_pp,
      dry_run = TRUE,
      verbose = TRUE
    )
  )
  testthat::expect_match(paste(msgs, collapse = ""), "Dry run mode")
  testthat::expect_match(
    paste(msgs, collapse = ""),
    "would embed 2 new/changed works"
  )
  prev <- arrow::read_parquet(preview_file)
  prev <- prev[order(prev$id), ]
  testthat::expect_identical(prev$cleaned_title, c("Alpha T", NA))
  testthat::expect_identical(prev$cleaned_abstract, c("Alpha A", NA))

  title_only_pp <- function(df) {
    data.frame(
      id = df$id,
      text = paste("Title:", df$title),
      text_hash = df$id,
      stringsAsFactors = FALSE
    )
  }
  openalexVectorComp::embed_corpus(
    project_folder = proj,
    backend = backend,
    text_preprocessor = title_only_pp,
    dry_run = TRUE,
    verbose = FALSE
  )
  prev2 <- arrow::read_parquet(preview_file)
  prev2 <- prev2[order(prev2$id), ]
  testthat::expect_identical(prev2$cleaned_title, c("Alpha", "Beta"))
  testthat::expect_true(all(is.na(prev2$cleaned_abstract)))

  own_cols_pp <- function(df) {
    data.frame(
      id = df$id,
      text = "x",
      text_hash = df$id,
      cleaned_title = paste0("CT-", df$id),
      cleaned_abstract = paste0("CA-", df$id),
      stringsAsFactors = FALSE
    )
  }
  # Re-running replaces the previous preview file.
  openalexVectorComp::embed_corpus(
    project_folder = proj,
    backend = backend,
    text_preprocessor = own_cols_pp,
    dry_run = TRUE,
    verbose = FALSE
  )
  prev3 <- arrow::read_parquet(preview_file)
  prev3 <- prev3[order(prev3$id), ]
  testthat::expect_identical(prev3$cleaned_title, c("CT-W1", "CT-W2"))
  testthat::expect_identical(prev3$cleaned_abstract, c("CA-W1", "CA-W2"))
})

testthat::test_that("embed_corpus does not re-embed unchanged rows when overwrite = FALSE", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  n_embedded <- 0L
  run <- function() {
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        verbose = FALSE
      ),
      embed_texts = function(texts, backend) {
        n_embedded <<- n_embedded + length(texts)
        fake_embed_texts(texts, backend)
      },
      .package = "openalexVectorComp"
    )
  }
  run()
  testthat::expect_identical(n_embedded, 2L)
  run()
  testthat::expect_identical(n_embedded, 2L)
})

testthat::test_that("embed_corpus re-embeds changed rows and keeps each id once", {
  proj <- make_tmp_corpus_project()
  backend <- openalexVectorComp::backend_config(provider = "hf")
  run_no <- 0L
  run <- function(label = "corpus") {
    run_no <<- run_no + 1L
    testthat::with_mocked_bindings(
      openalexVectorComp::embed_corpus(
        project_folder = proj,
        backend = backend,
        label = label,
        verbose = FALSE
      ),
      embed_texts = function(texts, backend) {
        matrix(
          c(run_no, 1),
          nrow = length(texts),
          ncol = 2,
          byrow = TRUE,
          dimnames = list(NULL, c("V1", "V2"))
        )
      },
      .package = "openalexVectorComp"
    )
  }
  set_w2_title <- function(title) {
    unlink(file.path(proj, "corpus"), recursive = TRUE)
    arrow::write_dataset(
      data.frame(
        id = c("W1", "W2"),
        title = c("Alpha", title),
        abstract = c("A abstract", "B abstract"),
        stringsAsFactors = FALSE
      ),
      path = file.path(proj, "corpus"),
      format = "parquet"
    )
  }
  read_label <- function() {
    as.data.frame(arrow::open_dataset(label_dir))[, c(
      "id",
      "text_hash",
      "V1",
      "batch"
    )]
  }

  model_dir <- run() # batch=1: W1, W2
  label_dir <- file.path(model_dir, "label=corpus")
  hash_w2_v1 <- read_label()$text_hash[read_label()$id == "W2"]

  # Changed W2 goes to batch=2; batch=1 is rewritten without it.
  set_w2_title("Beta changed")
  run()
  testthat::expect_setequal(list.files(label_dir), c("batch=1", "batch=2"))
  d <- read_label()
  testthat::expect_identical(sort(d$id), c("W1", "W2"))
  testthat::expect_identical(d$batch[d$id == "W1"], 1L)
  testthat::expect_identical(d$V1[d$id == "W2"], 2)
  testthat::expect_false(d$text_hash[d$id == "W2"] == hash_w2_v1)

  # Changing W2 again empties batch=2, which is removed.
  set_w2_title("Beta changed twice")
  run()
  testthat::expect_setequal(list.files(label_dir), c("batch=1", "batch=3"))
  d <- read_label()
  testthat::expect_identical(sort(d$id), c("W1", "W2"))
  testthat::expect_identical(d$V1[d$id == "W2"], 3)

  # Unchanged corpus: nothing is embedded or written.
  run()
  testthat::expect_setequal(list.files(label_dir), c("batch=1", "batch=3"))

  # Downstream distances see each corpus id once.
  run(label = "reference")
  out_dir <- openalexVectorComp::distance_reference_cosine(
    project_folder = proj,
    embeddings_dir = basename(model_dir),
    corpus_label = "corpus",
    reference_label = "reference",
    verbose = FALSE
  )
  mat <- arrow::read_parquet(file.path(out_dir, "pairwise-cosine.parquet"))
  testthat::expect_length(mat$id, 3L)
  testthat::expect_setequal(mat$id, c("centroid", "W1", "W2"))
})
