.onLoad <- function(libname, pkgname) {
  openalexEcosystemCore::eco_register(
    "openalexVectorComp",
    api_key = openalexEcosystemCore::eco_setting(
      "API_embedding",
      openalexEcosystemCore::eco_is_string,
      "Keyring entry of the bearer token for the embedding backends (hf, openai)"
    )
  )
}
