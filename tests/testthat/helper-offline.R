# Offline test helpers: no network, no keyring.

# Make eco_key("openalexVectorComp") return `value` (`NA`: no key) for the
# calling test only (keyring's env backend, no real keyring touched).
ovc_local_token <- function(value = "test-token", env = parent.frame()) {
  ovc_ns(".local_api_key")(if (!is.na(value)) value, env = env)
  invisible(value)
}

ovc_token <- function() openalexEcosystemCore::eco_key("openalexVectorComp")

ovc_ns <- function(name) getFromNamespace(name, "openalexVectorComp")
