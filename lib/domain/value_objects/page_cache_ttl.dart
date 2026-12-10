/// How long a source's page URLs stay valid (`docs/DATABASE.md` §3.5).
///
/// The value lives in `sources.config` as `pageUrlTtlMinutes`; anything that is
/// not a positive whole number of minutes falls back to [defaultPageUrlTtl].
const Duration defaultPageUrlTtl = Duration(minutes: 15);

/// The config key that overrides [defaultPageUrlTtl].
const String pageUrlTtlConfigKey = 'pageUrlTtlMinutes';

/// Reads `pageUrlTtlMinutes` from a source's decoded config.
///
/// A missing key, a non-numeric value, a non-integral number or a value <= 0
/// all fall back to [defaultPageUrlTtl]. Invalid config JSON is handled by the
/// repository before it reaches this function.
Duration pageUrlTtlFromConfig(Map<String, Object?> config) {
  final value = config[pageUrlTtlConfigKey];
  if (value is! num || value <= 0) {
    return defaultPageUrlTtl;
  }
  if (value is double && value != value.truncateToDouble()) {
    return defaultPageUrlTtl;
  }
  return Duration(minutes: value.toInt());
}
