import 'package:flutter/material.dart';
import 'package:opennutritracker/core/presentation/widgets/glass_surface.dart';
import 'package:opennutritracker/generated/l10n.dart';

class AppModalSheet extends StatelessWidget {
  final Widget child;
  final String identifier;
  final EdgeInsetsGeometry padding;
  final bool scrollable;
  final ScrollController? controller;
  final VoidCallback? onClose;
  final Key? panelKey;
  final String? closeIdentifier;

  const AppModalSheet({
    super.key,
    required this.child,
    required this.identifier,
    this.padding = const EdgeInsets.all(20),
    this.scrollable = true,
    this.controller,
    this.onClose,
    this.panelKey,
    this.closeIdentifier,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = scrollable
        ? Scrollbar(
            controller: controller,
            thumbVisibility: controller != null,
            child: SingleChildScrollView(
              controller: controller,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: padding,
              child: child,
            ),
          )
        : Padding(padding: padding, child: child);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: GlassSurface(
                key: panelKey,
                intensity: GlassIntensity.sheet,
                borderRadius: BorderRadius.circular(28),
                padding: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: colors.onSurfaceVariant.withValues(
                                alpha: 0.30,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Semantics(
                              identifier:
                                  closeIdentifier ?? '$identifier-close',
                              container: true,
                              child: IconButton.filledTonal(
                                tooltip: S.of(context).dialogCloseLabel,
                                style: IconButton.styleFrom(
                                  minimumSize: const Size.square(44),
                                  backgroundColor: colors.surfaceContainerHigh,
                                  foregroundColor: colors.onSurface,
                                ),
                                onPressed:
                                    onClose ??
                                    () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.close_rounded, size: 20),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Flexible(child: content),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
