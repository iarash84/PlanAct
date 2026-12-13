import 'package:flutter/material.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';

/// Type identity only, independent of status and the selected theme preset.
abstract final class PersonalOccasionPalette {
  static ({Color foreground, Color container}) colors(
    PersonalOccasionType type,
    Brightness brightness,
  ) {
    final dark = brightness == Brightness.dark;
    final identity = switch (type) {
      PersonalOccasionType.birthday => CommitmentColor.amber,
      PersonalOccasionType.wedding => CommitmentColor.rose,
      PersonalOccasionType.acquaintance => CommitmentColor.violet,
      PersonalOccasionType.death => null,
      PersonalOccasionType.other => CommitmentColor.blue,
    };
    return (
      foreground: identity == null
          ? Color(dark ? 0xffbecbd5 : 0xff4b5e6d)
          : CommitmentIdentityPalette.background(identity, brightness),
      container: Color(switch (type) {
        PersonalOccasionType.birthday => dark ? 0xff342b1a : 0xfffff2d9,
        PersonalOccasionType.wedding => dark ? 0xff35232c : 0xfffbeaf0,
        PersonalOccasionType.acquaintance => dark ? 0xff2e2438 : 0xfff3eafa,
        PersonalOccasionType.death => dark ? 0xff263039 : 0xffeaf0f4,
        PersonalOccasionType.other => dark ? 0xff202e3d : 0xffe8f2fd,
      }),
    );
  }
}
