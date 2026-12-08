abstract final class ApiConfig {
  static String? _savedBaseUrl;

  static String get baseUrl {
    if (_savedBaseUrl?.isNotEmpty == true) return _savedBaseUrl!;
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return _normalize(configured);

    // Use the live API by default. Local development can still override this
    // with --dart-define=API_BASE_URL=... or from the login screen settings.
    //return 'http://10.226.146.22/nabiul-edufy/api/v1';
    return 'https://bgpsjashore.edu.bd/api/v1';
  }

  static String get serverUrl {
    const suffix = '/api/v1';
    final value = baseUrl;
    return value.endsWith(suffix)
        ? value.substring(0, value.length - suffix.length)
        : value;
  }

  static void setBaseUrl(String? value) {
    final normalized = value?.trim();
    _savedBaseUrl = normalized?.isNotEmpty == true
        ? _normalize(normalized!)
        : null;
  }

  static String _normalize(String value) {
    final trimmed = _trimSlash(value);
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        uri.host.isNotEmpty &&
        (uri.path.isEmpty || uri.path == '/')) {
      return '$trimmed/api/v1';
    }
    return trimmed;
  }

  static String _trimSlash(String value) =>
      value.endsWith('/') ? value.substring(0, value.length - 1) : value;
}
