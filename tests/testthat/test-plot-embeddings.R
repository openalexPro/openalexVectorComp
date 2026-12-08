make_plot_embeddings_fixture <- function() {
  td <- tempfile("ovc_plot_")
  dir.create(td, recursive = TRUE, showWarnings = FALSE)
  emb_dir <- file.path(td, "emb")
  dir.create(emb_dir, recursive = TRUE, showWarnings = FALSE)

  set.seed(1)
  emb <- data.frame(
    id = paste0("W", 1:20),
    V1 = rnorm(20),
    V2 = rnorm(20),
    V3 = rnorm(20),
    stringsAsFactors = FALSE
  )
  arrow::write_dataset(emb, path = emb_dir, format = "parquet")

  labels_csv <- file.path(td, "labels.csv")
  utils::write.csv(
    data.frame(
      id = c("W1", "W2", "W10", "W11"),
      label = c("reference", "reference", "corpus", "corpus"),
      stringsAsFactors = FALSE
    ),
    labels_csv,
    row.names = FALSE
  )

  list(
    emb_dir = emb_dir,
    labels_csv = labels_csv
  )
}

testthat::test_that("plot_embeddings_pca returns ggplot for multiple labels formats", {
  fx <- make_plot_embeddings_fixture()

  labels_vec <- c(
    W1 = "reference",
    W2 = "reference",
    W10 = "corpus"
  )
  p1 <- plot_embeddings_pca(
    embeddings = fx$emb_dir,
    labels = labels_vec
  )
  testthat::expect_s3_class(p1, "ggplot")

  labels_lst <- list(reference = c("W1", "W2"), corpus = c("W10", "W11"))
  p2 <- plot_embeddings_pca(
    embeddings = fx$emb_dir,
    labels = labels_lst
  )
  testthat::expect_s3_class(p2, "ggplot")

  p3 <- plot_embeddings_pca(
    embeddings = fx$emb_dir,
    labels = fx$labels_csv
  )
  testthat::expect_s3_class(p3, "ggplot")
})

testthat::test_that("plot_embeddings_umap returns ggplot and supports sampling", {
  fx <- make_plot_embeddings_fixture()

  p <- plot_embeddings_umap(
    embeddings = fx$emb_dir,
    labels = fx$labels_csv,
    n_neighbors = 5,
    n_epochs = 10
  )
  testthat::expect_s3_class(p, "ggplot")

  p_sample <- plot_embeddings_umap(
    embeddings = fx$emb_dir,
    labels = list(reference = c("W1"), corpus = c("W2")),
    n_neighbors = 5,
    n_epochs = 10,
    sample_n = 10,
    seed = 123
  )
  testthat::expect_s3_class(p_sample, "ggplot")
})

testthat::test_that("plot embedding functions validate id csv schema and embedding columns", {
  fx <- make_plot_embeddings_fixture()
  bad_csv <- tempfile(fileext = ".csv")
  utils::write.csv(data.frame(not_id = c("W1")), bad_csv, row.names = FALSE)

  testthat::expect_error(
    plot_embeddings_pca(
      embeddings = fx$emb_dir,
      labels = bad_csv
    ),
    "must contain columns 'id' and 'label'"
  )

  testthat::expect_error(
    plot_embeddings_pca(
      embeddings = fx$emb_dir,
      labels = c("reference", "corpus")
    ),
    "`labels` must be one of"
  )

  testthat::expect_error(
    plot_embeddings_pca(
      embeddings = fx$emb_dir,
      labels = data.frame(id = c("W1", "W1"), label = c("a", "b"))
    ),
    "duplicated ids"
  )

  nov_dir <- tempfile("ovc_plot_nov_")
  dir.create(nov_dir, recursive = TRUE, showWarnings = FALSE)
  arrow::write_dataset(
    data.frame(id = c("A", "B"), stringsAsFactors = FALSE),
    path = nov_dir,
    format = "parquet"
  )

  testthat::expect_error(
    plot_embeddings_pca(
      embeddings = nov_dir,
      labels = data.frame(id = c("A", "B"), label = c("x", "y"))
    ),
    "No embedding columns"
  )
})

testthat::test_that("plot_embeddings_umap errors when no embedding columns exist", {
  fx <- make_plot_embeddings_fixture()
  no_v <- file.path(dirname(fx$emb_dir), "no_v")
  dir.create(no_v)
  arrow::write_parquet(
    data.frame(id = c("W1", "W2"), x = 1),
    file.path(no_v, "e.parquet")
  )
  testthat::expect_error(
    plot_embeddings_umap(embeddings = no_v, labels = fx$labels_csv),
    "No embedding columns"
  )
})
