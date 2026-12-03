import 'package:flutter/material.dart';
import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/app/theme/typography.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

/// Top navy header displaying the KKFC logo, Multi-brand POS title,
/// and brand labels situated in the middle with decorative wave arcs.
class BrandPanel extends StatelessWidget {
  const BrandPanel({super.key, required this.compact, this.topPadding = 0.0});

  final bool compact;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: KkfcColors.shell, // Navy #19293E
      child: Stack(
        children: [
          const Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 260,
            child: CustomPaint(painter: _HeaderWavesPainter()),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? KkfcSpace.space4 : KkfcSpace.space6,
              topPadding + (compact ? KkfcSpace.space2 : KkfcSpace.space3),
              compact ? KkfcSpace.space4 : KkfcSpace.space6,
              compact ? KkfcSpace.space2 : KkfcSpace.space3,
            ),
            child: compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildBranding(context),
                      const SizedBox(height: KkfcSpace.space1),
                      Center(child: _buildBrands(context)),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _buildBranding(context),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Center(child: _buildBrands(context)),
                      ),
                      const Expanded(flex: 1, child: SizedBox.shrink()),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBranding(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: KkfcSpace.space3,
      runSpacing: KkfcSpace.space1,
      children: [
        Image.asset(
          'assets/images/logo_light.png',
          key: const ValueKey('brand-panel-logo'),
          height: compact ? 22.0 : 26.0,
          fit: BoxFit.contain,
          semanticLabel: 'KKFC',
          errorBuilder: (context, error, stackTrace) => Text(
            'KKFC',
            style: (compact ? KkfcTypography.text2xl : KkfcTypography.text3xl)
                .copyWith(
                  color: Colors.white,
                  fontWeight: KkfcFontWeights.bold,
                  letterSpacing: 1.5,
                ),
          ),
        ),
        Text(
          'Multi-brand POS',
          key: const ValueKey('brand-panel-title'),
          style: (compact ? KkfcTypography.textMd : KkfcTypography.textBase)
              .copyWith(
                color: Colors.white.withValues(alpha: 0.95),
                fontWeight: KkfcFontWeights.bold,
              ),
        ),
      ],
    );
  }

  /// Turns the maroon circular badge into a crisp white disc while knocking
  /// out the "gamcheon" lettering so the navy header shows through.
  static const ColorFilter _gamcheonWhiteFilter = ColorFilter.matrix(<double>[
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0,
    -1.2,
    0,
    1.2,
    0,
  ]);

  /// Keeps the dark brown monkey/wordmark and gold crown opaque white while
  /// dropping the cream outer halo and white face fill to transparent.
  static const ColorFilter _kingKungsWhiteFilter = ColorFilter.matrix(<double>[
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    -1.3,
    1.3,
    -30,
  ]);

  Widget _buildBrandLogo({
    required String assetPath,
    required String semanticLabel,
    required double height,
    ColorFilter? colorFilter,
  }) {
    final image = Image.asset(
      assetPath,
      key: ValueKey('brand-panel-logo-$semanticLabel'),
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      color: colorFilter == null ? Colors.white : null,
      colorBlendMode: colorFilter == null ? BlendMode.srcIn : null,
      semanticLabel: semanticLabel,
      errorBuilder: (_, _, _) => Text(
        semanticLabel,
        style: KkfcTypography.textXs.copyWith(color: Colors.white),
      ),
    );

    if (colorFilter != null) {
      return ColorFiltered(colorFilter: colorFilter, child: image);
    }
    return image;
  }

  Widget _buildBrands(BuildContext context) {
    final separatorStyle = KkfcTypography.textXs.copyWith(
      color: Colors.white.withValues(alpha: 0.45),
      fontWeight: KkfcFontWeights.regular,
    );

    return KeyedSubtree(
      key: const ValueKey('brand-panel-brands'),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: compact ? KkfcSpace.space1 : KkfcSpace.space2,
        runSpacing: 2,
        children: [
          _buildBrandLogo(
            assetPath: 'assets/images/aurelia.png',
            semanticLabel: "Aurelia's Inasal",
            height: compact ? 28.0 : 34.0,
          ),
          Text('·', style: separatorStyle),
          _buildBrandLogo(
            assetPath: 'assets/images/gamcheon.png',
            semanticLabel: 'Gamcheon',
            height: compact ? 36.0 : 44.0,
            colorFilter: _gamcheonWhiteFilter,
          ),
          Text('·', style: separatorStyle),
          _buildBrandLogo(
            assetPath: 'assets/images/king_kungs.png',
            semanticLabel: 'King Kungs Kafé',
            height: compact ? 26.0 : 32.0,
            colorFilter: _kingKungsWhiteFilter,
          ),
        ],
      ),
    );
  }
}

/// Backward compatibility alias for [HeaderWavesPainter].
typedef _HeaderWavesPainter = HeaderWavesPainter;
