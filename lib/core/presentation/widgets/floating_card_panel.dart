import 'package:flutter/material.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// A scrollable card can shrink while its separate close control stays visible.
class FloatingCardPanel extends StatelessWidget {
  final Widget child;
  final String closeIdentifier;

  const FloatingCardPanel({
    super.key,
    required this.child,
    required this.closeIdentifier,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: GlassSurface(
            intensity: GlassIntensity.sheet,
            borderRadius: Dimens.borderRadiusXL,
            child: child,
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Semantics(
            identifier: closeIdentifier,
            child: GlassSurface(
              intensity: GlassIntensity.regular,
              borderRadius: BorderRadius.circular(28),
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: S.of(context).dialogCloseLabel,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(56),
                  shape: const CircleBorder(),
                  foregroundColor: theme.colorScheme.onSurface,
                ),
                icon: const Icon(Icons.close_rounded, size: 26),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
