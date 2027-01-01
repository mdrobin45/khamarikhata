/// Reusable widgets that mirror the CSS classes in ui-design/assets/styles.css.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../app/theme.dart';

// ---------------------------------------------------------------------------
// Illustrations and logo
// ---------------------------------------------------------------------------

class Svg extends StatelessWidget {
  const Svg(this.asset, {super.key, this.size, this.width, this.height});
  final String asset;
  final double? size;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        asset,
        width: width ?? size,
        height: height ?? size,
        fit: BoxFit.contain,
      );
}

/// Logo + "খামারি খাতা" wordmark (.logo).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 28, this.light = false, this.subtitle});
  final double size;
  final bool light;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Svg('assets/svg/logo.svg', size: size * 1.7),
        const SizedBox(width: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('খামারি খাতা',
                style: AppFonts.heading(
                    size: size,
                    weight: FontWeight.w800,
                    color: light ? Colors.white : AppColors.green,
                    height: 1)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(subtitle!,
                    style: AppFonts.body(
                        size: 12,
                        weight: FontWeight.w500,
                        color: light ? const Color(0xFFD5E8CC) : AppColors.textSub)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Rounded square with an illustration (.ptile).
class PicTile extends StatelessWidget {
  const PicTile(this.asset, {super.key, this.size = 104});
  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: AppColors.tileGreen, borderRadius: BorderRadius.circular(size * 0.17)),
        alignment: Alignment.center,
        child: Svg(asset, size: size * 0.88),
      );
}

/// Round icon holder (.circ).
class Circ extends StatelessWidget {
  const Circ({super.key, this.icon, this.asset, this.tone = Tone.green, this.size = 52});
  final IconData? icon;
  final String? asset;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = tone.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: asset != null
          ? Svg(asset!, size: size * 0.7)
          : Icon(icon, color: c.fg, size: size * 0.5),
    );
  }
}

/// Rounded-square icon holder (.sq).
class Sq extends StatelessWidget {
  const Sq({super.key, required this.icon, this.tone = Tone.green, this.size = 48});
  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = tone.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
      alignment: Alignment.center,
      child: Icon(icon, color: c.fg, size: 24),
    );
  }
}

// ---------------------------------------------------------------------------
// Tones
// ---------------------------------------------------------------------------

class ToneColors {
  const ToneColors(this.bg, this.fg, [this.border]);
  final Color bg;
  final Color fg;
  final Color? border;
}

enum Tone {
  green(ToneColors(AppColors.greenTag, AppColors.greenTagText, Color(0xFFDCE8CF))),
  yellow(ToneColors(AppColors.yellowTag, AppColors.yellowTagText, AppColors.yellowBorder)),
  red(ToneColors(AppColors.redTag, AppColors.redTagText, AppColors.redBorder)),
  blue(ToneColors(AppColors.blueTag, AppColors.blueTagText)),
  grey(ToneColors(AppColors.greyTag, AppColors.greyTagText)),
  dark(ToneColors(AppColors.green, Colors.white));

  const Tone(this.colors);
  final ToneColors colors;
}

// ---------------------------------------------------------------------------
// Containers
// ---------------------------------------------------------------------------

enum CardStyle { normal, tinted, selected, yellow, red }

/// .card, .card.t, .card.sel, .card.y
class KCard extends StatelessWidget {
  const KCard({
    super.key,
    required this.child,
    this.style = CardStyle.normal,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  final Widget child;
  final CardStyle style;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, width) = switch (style) {
      CardStyle.normal => (AppColors.paper, AppColors.border, 1.5),
      CardStyle.tinted => (AppColors.greenTint, const Color(0xFFD7E8C4), 1.5),
      CardStyle.selected => (AppColors.greenSel, AppColors.greenSelBorder, 2.0),
      CardStyle.yellow => (const Color(0xFFFFF9DC), const Color(0xFF8DBF5A), 2.0),
      CardStyle.red => (AppColors.redSoft, AppColors.redBorder, 1.5),
    };
    final radius = BorderRadius.circular(18);
    return Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: border, width: width),
            boxShadow: style == CardStyle.normal
                ? const [BoxShadow(color: Color(0x0D28461E), blurRadius: 6, offset: Offset(0, 2))]
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Section header strip (.sec).
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.icon, this.trailing});
  final String title;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration:
          BoxDecoration(color: AppColors.section, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: AppColors.green, size: 24),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(title, style: AppFonts.heading(size: 19))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Plain heading with optional "সব দেখুন →" action.
class TitleRow extends StatelessWidget {
  const TitleRow(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.heading(size: 22, weight: FontWeight.w800))),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(action!, style: AppFonts.body(size: 15, weight: FontWeight.w600, color: AppColors.green)),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward, size: 18, color: AppColors.green),
            ]),
          ),
      ],
    );
  }
}

enum TileTone { green, red, yellow, white, dark }

/// Stat tile (.tile) with label and big value.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.tone = TileTone.green,
    this.asset,
    this.icon,
    this.valueColor,
    this.sub,
    this.valueSize = 26,
    this.onTap,
  });
  final String label;
  final String value;
  final TileTone tone;
  final String? asset;
  final IconData? icon;
  final Color? valueColor;
  final String? sub;
  final double valueSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = switch (tone) {
      TileTone.green => (AppColors.greenTint, const Color(0xFFDCE8CF)),
      TileTone.red => (AppColors.redSoft, AppColors.redBorder),
      TileTone.yellow => (AppColors.yellowSoft, AppColors.yellowBorder),
      TileTone.white => (AppColors.paper, AppColors.border),
      TileTone.dark => (const Color(0xFF16632F), const Color(0xFF16632F)),
    };
    final dark = tone == TileTone.dark;
    final radius = BorderRadius.circular(18);
    return Material(
      color: bg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration:
              BoxDecoration(borderRadius: radius, border: Border.all(color: border, width: 1.5)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                if (asset != null) ...[Svg(asset!, size: 28), const SizedBox(width: 6)],
                if (icon != null) ...[
                  Icon(icon, size: 20, color: dark ? Colors.white : AppColors.greenMid),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.body(
                          size: 14,
                          weight: FontWeight.w500,
                          height: 1.3,
                          color: dark ? const Color(0xFFD5E8CC) : const Color(0xFF3F4E42))),
                ),
              ]),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: AppFonts.number(
                        size: valueSize,
                        color: valueColor ?? (dark ? Colors.white : AppColors.text))),
              ),
              if (sub != null)
                Text(sub!,
                    style: AppFonts.body(
                        size: 13, color: dark ? const Color(0xFFD5E8CC) : AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small metric box used in batch detail grids.
class MetricBox extends StatelessWidget {
  const MetricBox({
    super.key,
    required this.value,
    required this.label,
    this.unit,
    this.tone = TileTone.green,
    this.valueColor,
  });
  final String value;
  final String label;
  final String? unit;
  final TileTone tone;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = switch (tone) {
      TileTone.green => (AppColors.greenTint, const Color(0xFFDCE8CF)),
      TileTone.red => (AppColors.redSoft, AppColors.redBorder),
      TileTone.yellow => (AppColors.yellowSoft, AppColors.yellowBorder),
      TileTone.white || TileTone.dark => (AppColors.paper, AppColors.border),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: 1.5)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(TextSpan(children: [
              TextSpan(
                  text: value,
                  style: AppFonts.number(
                      size: 22,
                      color: valueColor ??
                          (tone == TileTone.red ? AppColors.red : AppColors.text))),
              if (unit != null)
                TextSpan(text: ' $unit', style: AppFonts.body(size: 13, color: AppColors.textMuted)),
            ])),
          ),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.body(size: 13, color: AppColors.textSub, height: 1.25)),
        ],
      ),
    );
  }
}

/// A grid with [columns] equal-width columns where each row is as tall as
/// its tallest item (at least [minItemHeight]). Unlike a fixed aspect ratio,
/// text never gets clipped on narrow screens or with a large font.
class GridRows extends StatelessWidget {
  const GridRows({
    super.key,
    required this.columns,
    required this.children,
    this.spacing = 8,
    this.runSpacing = 8,
    this.minItemHeight = 0,
  });
  final int columns;
  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final double minItemHeight;

  @override
  Widget build(BuildContext context) {
    final rows = (children.length / columns).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) SizedBox(height: runSpacing),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) SizedBox(width: spacing),
                  Expanded(
                    child: r * columns + c < children.length
                        ? ConstrainedBox(
                            constraints: BoxConstraints(minHeight: minItemHeight),
                            child: children[r * columns + c],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tags, chips, progress
// ---------------------------------------------------------------------------

/// .tag
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tone = Tone.green, this.icon});
  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = tone.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 15, color: c.fg), const SizedBox(width: 4)],
        Text(text,
            maxLines: 1,
            style: AppFonts.body(size: 13, weight: FontWeight.w600, color: c.fg, height: 1.2)),
      ]),
    );
  }
}

/// Thin progress bar (.bar5). [value] in 0..1.
class ProgressBar5 extends StatelessWidget {
  const ProgressBar5(this.value, {super.key, this.color = AppColors.greenBright});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 11,
        child: LinearProgressIndicator(
          value: value < 0 ? 0.0 : (value > 1 ? 1.0 : value),
          backgroundColor: AppColors.barTrack,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      ),
    );
  }
}

/// Onboarding step indicator (.steps).
class StepsBar extends StatelessWidget {
  const StepsBar({super.key, required this.current, required this.total});
  final int current; // 1-based
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= total; i++) ...[
          if (i > 1) const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                color: i == current
                    ? AppColors.green
                    : i < current
                        ? AppColors.limeSoft
                        : const Color(0xFFDCE0D6),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

enum BtnStyle { primary, outline, light, danger, dangerSolid }

/// .btn and its variants.
class KButton extends StatelessWidget {
  const KButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = BtnStyle.primary,
    this.small = false,
    this.leading,
    this.trailingIcon,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final Widget? leading;
  final BtnStyle style;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (style) {
      BtnStyle.primary => (AppColors.green, Colors.white, null),
      BtnStyle.outline => (AppColors.paper, AppColors.green, AppColors.green),
      BtnStyle.light => (const Color(0xFFE6F2DA), AppColors.green, null),
      BtnStyle.danger => (AppColors.paper, AppColors.redDark, const Color(0xFFE2B3AA)),
      BtnStyle.dangerSolid => (AppColors.redDark, Colors.white, null),
    };
    final radius = BorderRadius.circular(small ? 14 : 18);
    final disabled = onPressed == null;
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Material(
        color: bg,
        borderRadius: radius,
        elevation: 0,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: small ? 46 : 56),
            padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: border != null ? Border.all(color: border, width: 2) : null,
              boxShadow: style == BtnStyle.primary && !disabled
                  ? const [BoxShadow(color: Color(0x33155E2C), blurRadius: 8, offset: Offset(0, 3))]
                  : null,
            ),
            child: Row(
              mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                if (icon != null) ...[Icon(icon, color: fg, size: small ? 20 : 24), const SizedBox(width: 8)],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: AppFonts.heading(size: small ? 17 : 20, color: fg, height: 1.2)),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, color: fg, size: small ? 20 : 24),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom area holding the main action buttons (.foot).
///
/// Buttons share the width equally. A child may already be an [Expanded]
/// (to set its flex); spacer [SizedBox]es are ignored, the gap is added here.
class FootBar extends StatelessWidget {
  const FootBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = [for (final c in children) if (c is! SizedBox) c];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              items[i] is Flexible ? items[i] : Expanded(child: items[i]),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Selection controls
// ---------------------------------------------------------------------------

/// A wrap of pills where one (or several) can be selected (.pills / .pill.on).
class PillGroup<T> extends StatelessWidget {
  const PillGroup({
    super.key,
    required this.options,
    required this.labelOf,
    required this.isSelected,
    required this.onTap,
  });
  final List<T> options;
  final String Function(T) labelOf;
  final bool Function(T) isSelected;
  final void Function(T) onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options) Pill(labelOf(o), selected: isSelected(o), onTap: () => onTap(o)),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.selected, this.onTap, this.small = false});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(999);
    return Material(
      color: selected ? AppColors.green : AppColors.pillBg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: small ? 34 : 44),
          padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
                color: selected ? AppColors.green : AppColors.pillBorder, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (selected) ...[
              Icon(Icons.check, size: small ? 15 : 18, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Text(label,
                style: AppFonts.body(
                    size: small ? 13 : 15,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? Colors.white : AppColors.text,
                    height: 1.2)),
          ]),
        ),
      ),
    );
  }
}

/// Segmented control (.seg). [square] uses the rounded-rect variant (.seg.rs).
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.labelOf,
    required this.selected,
    required this.onChanged,
    this.square = false,
    this.height = 50,
  });
  final List<T> options;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool square;
  final double height;

  @override
  Widget build(BuildContext context) {
    final outer = BorderRadius.circular(square ? 14 : 999);
    final inner = BorderRadius.circular(square ? 11 : 999);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.segBg,
        borderRadius: outer,
        border: Border.all(color: AppColors.segBorder, width: 1.5),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: Material(
                color: o == selected ? AppColors.green : Colors.transparent,
                borderRadius: inner,
                child: InkWell(
                  borderRadius: inner,
                  onTap: () => onChanged(o),
                  child: SizedBox(
                    height: height,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(labelOf(o),
                              maxLines: 1,
                              style: AppFonts.body(
                                  size: 15,
                                  weight: FontWeight.w600,
                                  color: o == selected ? Colors.white : AppColors.textLabel,
                                  height: 1.2)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Square checkbox (.cbx).
class CheckBox30 extends StatelessWidget {
  const CheckBox30({super.key, required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: checked ? const Color(0xFF2E8B3A) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: checked ? null : Border.all(color: const Color(0xFFA3AE9F), width: 2.5),
      ),
      child: checked ? const Icon(Icons.check, color: Colors.white, size: 22) : null,
    );
  }
}

/// Round radio (.radio).
class Radio28 extends StatelessWidget {
  const Radio28({super.key, required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: checked ? AppColors.green : Colors.transparent,
        shape: BoxShape.circle,
        border: checked ? null : Border.all(color: const Color(0xFF9AA79D), width: 2.5),
      ),
      child: checked ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------

/// Input formatter that turns Bangla digits into ASCII as the user types,
/// so either keyboard works for numbers.
class AsciiDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final b = StringBuffer();
    for (final r in newValue.text.runes) {
      if (r >= 0x09E6 && r <= 0x09EF) {
        b.writeCharCode(48 + r - 0x09E6);
      } else {
        b.writeCharCode(r);
      }
    }
    final t = b.toString();
    if (t == newValue.text) return newValue;
    return newValue.copyWith(text: t);
  }
}

/// Text field styled like .inp, with optional leading icon/prefix and unit suffix.
class KInput extends StatelessWidget {
  const KInput({
    super.key,
    this.controller,
    this.hint,
    this.icon,
    this.prefix,
    this.suffix,
    this.number = false,
    this.decimal = true,
    this.multiline = false,
    this.big = false,
    this.onChanged,
    this.textColor,
    this.keyboardType,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
  });
  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final String? prefix;
  final String? suffix;
  final bool number;
  final bool decimal;
  final bool multiline;
  final bool big;
  final ValueChanged<String>? onChanged;
  final Color? textColor;
  final TextInputType? keyboardType;
  final bool autofocus;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final style = big
        ? AppFonts.number(size: 28, color: textColor ?? AppColors.text)
        : AppFonts.body(size: 18, color: textColor ?? AppColors.text);
    return Container(
      constraints: BoxConstraints(minHeight: multiline ? 88 : (big ? 64 : 54)),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEF9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.inputBorder, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (icon != null)
            Container(
              padding: EdgeInsets.only(right: 10, top: multiline ? 14 : 0),
              margin: const EdgeInsets.only(right: 10),
              decoration: const BoxDecoration(
                  border: Border(right: BorderSide(color: Color(0xFFD6E2CA), width: 1.5))),
              child: Icon(icon, color: AppColors.greenMid, size: 22),
            ),
          if (prefix != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(prefix!, style: AppFonts.body(size: 18, color: AppColors.textMuted)),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              autofocus: autofocus,
              textAlign: textAlign,
              keyboardType: keyboardType ??
                  (number
                      ? TextInputType.numberWithOptions(decimal: decimal)
                      : multiline
                          ? TextInputType.multiline
                          : TextInputType.text),
              inputFormatters: number ? [AsciiDigitsFormatter()] : null,
              minLines: multiline ? 2 : 1,
              maxLines: multiline ? 4 : 1,
              style: style,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: AppFonts.body(size: 17, color: const Color(0xFF9AA79D)),
                contentPadding: EdgeInsets.symmetric(vertical: multiline ? 14 : 14),
              ),
            ),
          ),
          if (suffix != null)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(suffix!, style: AppFonts.body(size: 15, color: AppColors.textMuted)),
            ),
        ],
      ),
    );
  }
}

/// Label above a field (.fld + .lbl).
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.required = false, this.helper});
  final String label;
  final Widget child;
  final bool required;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: label),
          if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.red)),
        ]), style: AppFonts.body(size: 16, weight: FontWeight.w700, color: AppColors.textLabel)),
        const SizedBox(height: 6),
        child,
        if (helper != null) ...[
          const SizedBox(height: 4),
          Text(helper!, style: AppFonts.muted(size: 13)),
        ],
      ],
    );
  }
}

/// Label on the left, control on the right (.frow).
class FormRow extends StatelessWidget {
  const FormRow({
    super.key,
    required this.label,
    required this.child,
    this.icon,
    this.sub,
    this.last = false,
    this.labelWidth = 132,
  });
  final String label;
  final String? sub;
  final IconData? icon;
  final Widget child;
  final bool last;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.divider, width: 1.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, color: AppColors.greenMid, size: 22),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppFonts.body(size: 16, weight: FontWeight.w600, height: 1.25)),
                    if (sub != null) Text(sub!, style: AppFonts.muted(size: 13)),
                  ],
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// A tappable box that looks like an input and shows a value (for pickers).
class PickerBox extends StatelessWidget {
  const PickerBox({super.key, required this.text, this.onTap, this.highlight = false, this.icon});
  final String text;
  final VoidCallback? onTap;
  final bool highlight;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: highlight ? AppColors.yellowToday : const Color(0xFFFFFEF9),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
                color: highlight ? const Color(0xFFE9C94A) : AppColors.inputBorder, width: 1.5),
          ),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, color: AppColors.greenMid, size: 22), const SizedBox(width: 8)],
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.body(size: 16, weight: FontWeight.w500)),
            ),
            const Icon(Icons.keyboard_arrow_down, color: AppColors.textSub),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bars
// ---------------------------------------------------------------------------

/// Dark green top bar (.gbar) used on inner screens.
class GreenBar extends StatelessWidget implements PreferredSizeWidget {
  const GreenBar({super.key, required this.title, this.actions, this.color, this.showBack = true});
  final String title;
  final List<Widget>? actions;
  final Color? color;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 72,
      backgroundColor: color ?? AppColors.greenBar,
      foregroundColor: Colors.white,
      automaticallyImplyLeading: showBack,
      leading: showBack && Navigator.of(context).canPop()
          ? IconButton(
              icon: const Icon(Icons.arrow_back, size: 28),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      titleSpacing: showBack ? 0 : 16,
      title: Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppFonts.heading(size: 22, color: Colors.white, height: 1.2)),
      actions: actions,
    );
  }
}

/// Small rounded "অফলাইনেও" badge shown in bars.
class OfflineBadge extends StatelessWidget {
  const OfflineBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, color: Colors.white, size: 18),
        const SizedBox(width: 4),
        Text('অফলাইনেও', style: AppFonts.body(size: 13, weight: FontWeight.w600, color: Colors.white)),
      ]),
    );
  }
}

/// Thin divider between list rows (.li border-top).
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1.5, color: AppColors.divider);
}

/// Shows a short message at the bottom.
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Empty-state block with an illustration.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.asset, required this.title, this.message, this.action});
  final String asset;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          PicTile(asset, size: 120),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: AppFonts.heading(size: 22)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, textAlign: TextAlign.center, style: AppFonts.muted(size: 15)),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}
