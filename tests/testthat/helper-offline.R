# Offline test helpers: no network, no keyring.

# Make the package use `value` as API key (`NA`: no key) for the calling test
# only; no keyring is touched.
ovc_local_token <- function(value = "test-token", env = parent.frame()) {
  ovc_ns(".local_api_key")(if (!is.na(value)) value, env = env)
  invisible(value)
}

ovc_token <- function() ovc_ns(".ovc_key")()

ovc_ns <- function(name) getFromNamespace(name, "openalexVectorComp")
