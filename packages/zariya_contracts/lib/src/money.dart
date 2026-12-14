import 'package:flutter/foundation.dart';

/// A non-negative amount of Indian money, stored as whole paise.
///
/// Integer-only on purpose: never represent money as a double.
@immutable
class Money implements Comparable<Money> {
  Money(this.paise) {
    if (paise < 0) throw ArgumentError.value(paise, 'paise', 'Money cannot be negative');
  }

  factory Money.ofRupees(int rupees) {
    if (rupees > _maxRupees) throw ArgumentError.value(rupees, 'rupees', 'Amount is too large');
    return Money(rupees * 100);
  }

  static const _maxRupees = 0x7FFFFFFFFFFFFFFF ~/ 100;

  final int paise;

  int get rupees => paise ~/ 100;
  int get paiseRemainder => paise % 100;
  bool get isZero => paise == 0;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => 'Money($paise paise)';
}
