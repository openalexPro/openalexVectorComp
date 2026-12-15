# Resolve the embeddings folder of one model below `project_folder/embeddings`.
# `embeddings_dir` names it (`"model_id=..."`); NULL takes the only `model_id=`
# folder, or the flat `embeddings/` folder of older projects. Several models and
# no `embeddings_dir` is an error: reading them together would mix models.
# Returns list(path, model_part), `model_part` naming the output partition.
.resolve_embeddings_dir <- function(project_folder, embeddings_dir = NULL) {
  emb <- normalizePath(file.path(project_folder, "embeddings"), mustWork = TRUE)
  meta_files <- c("embed_model.yaml", "_tei_info.yaml")
  if (!is.null(embeddings_dir)) {
    path <- normalizePath(file.path(emb, embeddings_dir), mustWork = TRUE)
  } else if (any(file.exists(file.path(emb, meta_files)))) {
    path <- emb
  } else {
    subs <- list.dirs(emb, full.names = TRUE, recursive = FALSE)
    subs <- subs[grepl("^model_id=", basename(subs))]
    if (length(subs) > 1) {
      stop(
        "Several models below ",
        emb,
        ": ",
        toString(basename(subs)),
        ". Choose one with `embeddings_dir`.",
        call. = FALSE
      )
    }
    path <- if (length(subs) == 1) subs[[1]] else emb
  }
  model_part <- basename(path)
  if (!grepl("^model_id=", model_part)) {
    meta_path <- file.path(path, meta_files)
    meta_path <- meta_path[file.exists(meta_path)]
    if (length(meta_path)) {
      meta <- try(backend_read(meta_path[[1]]), silent = TRUE)
      mid <- if (inherits(meta, "try-error")) NULL else meta$model
      if (!is.null(mid) && nzchar(mid)) {
        model_part <- paste0("model_id=", gsub("/", "_", mid, fixed = TRUE))
      }
    }
  }
  list(path = path, model_part = model_part)
}
