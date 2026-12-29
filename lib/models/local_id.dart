import 'dart:math' as math;

final _random = math.Random();

/// Unique on one device: a microsecond timestamp plus a random suffix.
String newLocalId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-'
    '${_random.nextInt(0x7fffffff).toRadixString(36)}';
