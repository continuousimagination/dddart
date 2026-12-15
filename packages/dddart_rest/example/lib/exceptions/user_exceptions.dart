/// A rule on the input failed. Keep the submitted address out of the error.
class InvalidEmailException implements Exception {
  const InvalidEmailException();
}

/// A different user already has this email in the example's directory.
class DuplicateEmailException implements Exception {
  const DuplicateEmailException();
}
