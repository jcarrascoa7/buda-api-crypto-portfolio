# Rails parsea el body JSON con JSON.parse y su límite por defecto de 100
# niveles de anidación. El portafolio usa 2 ({"portfolio": {"BTC": 1}}), así
# que cualquier JSON con más de 4 niveles se rechaza con 400 antes de llegar
# al controlador. Nunca JSON.load ni create_additions.
JSON_PARAMS_MAX_NESTING = 4

ActionDispatch::Request.parameter_parsers = ActionDispatch::Request.parameter_parsers.merge(
  json: lambda do |raw_post|
    data = JSON.parse(raw_post, max_nesting: JSON_PARAMS_MAX_NESTING)
    data.is_a?(Hash) ? data : { _json: data }
  end
)
