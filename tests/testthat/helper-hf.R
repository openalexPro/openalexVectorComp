# HF token for live tests: keyring entry "API_huggingface", else env var
# HF_TOKEN, else the package's key.
ovc_hf_token <- function() {
  token <- tryCatch(keyring::key_get("API_huggingface"), error = function(e) "")
  if (!nzchar(token)) {
    token <- Sys.getenv("HF_TOKEN")
  }
  if (!nzchar(token)) {
    token <- openalexEcosystemCore::eco_key("openalexVectorComp") %||% ""
  }
  trimws(token)
}

ovc_skip_if_no_hf <- function(env = parent.frame()) {
  token <- ovc_hf_token()
  testthat::skip_if(
    !nzchar(token),
    "A Hugging Face token is required for HF integration tests."
  )
  ovc_local_token(token, env = env)

  probe <- try(
    httr2::request(
      "https://router.huggingface.co/hf-inference/models/BAAI/bge-small-en-v1.5"
    ) |>
      httr2::req_method("POST") |>
      httr2::req_headers(
        Authorization = paste("Bearer", token),
        `Content-Type` = "application/json"
      ) |>
      httr2::req_body_json(list(inputs = "ping")) |>
      httr2::req_error(is_error = function(resp) FALSE) |>
      httr2::req_perform(),
    silent = TRUE
  )
  if (inherits(probe, "try-error")) {
    testthat::skip("Hugging Face embedding endpoint is not reachable.")
  }
  status <- httr2::resp_status(probe)
  testthat::skip_if(
    status %in% c(401L, 403L),
    "Hugging Face token was rejected for integration tests."
  )
  testthat::skip_if(
    status >= 500L,
    "Hugging Face embedding endpoint is temporarily unavailable."
  )
}

ovc_hf_backend <- function(max_batch_size = 8L) {
  backend_config(
    provider = "hf",
    model = "BAAI/bge-small-en-v1.5",
    max_batch_size = as.integer(max_batch_size),
    retries = 1
  )
}
