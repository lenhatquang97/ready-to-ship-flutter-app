String redactSecrets(String input, Iterable<String> secretValues) {
  var redacted = input;
  for (final secret in secretValues.where((value) => value.isNotEmpty)) {
    redacted = redacted.replaceAll(secret, '[REDACTED]');
  }
  redacted = redacted.replaceAll(
    RegExp(
      r'((?:API_KEY|TOKEN|PASSWORD|SECRET)\s*[=:]\s*)[^\s,;]+',
      caseSensitive: false,
    ),
    r'$1[REDACTED]',
  );
  return redacted;
}
