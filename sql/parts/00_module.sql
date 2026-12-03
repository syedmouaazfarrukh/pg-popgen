-- Harry: preserved build smoke-test function.
CREATE FUNCTION popgen_version()
  RETURNS text
  AS 'MODULE_PATHNAME'
  LANGUAGE C IMMUTABLE STRICT PARALLEL SAFE;