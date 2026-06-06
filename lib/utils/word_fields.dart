/// Helpers for vocab word field names.
///
/// `target` = the language being learned (e.g. Greek).
/// `native` = the user's native language meaning (e.g. English).
///
/// Legacy fields `word` and `translation` are supported during migration.

const String kTargetField = 'target';
const String kNativeField = 'native';
const String kLegacyTargetField = 'word';
const String kLegacyNativeField = 'translation';

String wordTarget(Map<String, dynamic> data) =>
    (data[kTargetField] ?? data[kLegacyTargetField] ?? '').toString();

String wordNative(Map<String, dynamic> data) =>
    (data[kNativeField] ?? data[kLegacyNativeField] ?? '').toString();

Map<String, String> wordFieldsPayload({
  required String target,
  required String native,
}) =>
    {
      kTargetField: target,
      kNativeField: native,
    };

/// Normalise a map that may use old or new field names into target/native only.
Map<String, dynamic> normalizeWordFields(Map<String, dynamic> data) {
  final result = Map<String, dynamic>.from(data);
  result[kTargetField] = wordTarget(result);
  result[kNativeField] = wordNative(result);
  result.remove(kLegacyTargetField);
  result.remove(kLegacyNativeField);
  return result;
}
