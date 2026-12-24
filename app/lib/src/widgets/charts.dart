import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../format.dart';
import '../theme.dart';
import 'brand.dart';

class ChartItem {
  const ChartItem({
    required this.label,
    required this.value,
    required this.valueLabel,
    required this.creator,
    this.onTap,
  });

  final String label;
  final double value;
  final String valueLabel;
  final Creator creator;
  final VoidCallback? onTap;
}

/// Rounds up to 1, 2, 2.5 or 5 times a power of ten, so axes end on a tidy number.
double niceCeiling(double value) {
  if (value <= 0) return 1;
  final power = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
  for (final step in [1.0, 2.0, 2.5, 5.0]) {
    if (value <= step * power) return step * power;
  }
  return 10 * power;
}

void _dashedLine(Canvas canvas, Offset from, Offset to, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1;
  final length = (to - from).distance;
  final step = (to - from) / length;
  for (var d = 0.0; d < length; d += 6) {
    canvas.drawLine(from + step * d, from + step * math.min(d + 2.5, length), paint);
  }
}

TextPainter _text(
  String text,
  TextStyle style, {
  double maxWidth = double.infinity,
  int? maxLines,
}) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
  textAlign: TextAlign.right,
  maxLines: maxLines,
  ellipsis: maxLines == null ? null : '…',
)..layout(maxWidth: maxWidth);

/// Finds what is under a finger, like hovering with a mouse on the site: tap, or
/// press and slide. With [slide], sliding sideways works without pressing first.
class _Explorer extends StatelessWidget {
  const _Explorer({
    required this.onTap,
    required this.onMove,
    required this.onLeave,
    required this.child,
    this.slide = false,
  });

  final ValueChanged<Offset> onTap;
  final ValueChanged<Offset> onMove;

  /// A mouse left. A lifted finger leaves the selection, so its card can be tapped.
  final VoidCallback onLeave;
  final bool slide;
  final Widget child;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onHover: (event) => onMove(event.localPosition),
    onExit: (_) => onLeave(),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          TapGestureRecognizer.new,
          (tap) => tap.onTapUp = (details) => onTap(details.localPosition),
        ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 220)),
              (press) => press
                ..onLongPressStart = ((details) => onMove(details.localPosition))
                ..onLongPressMoveUpdate = ((details) => onMove(details.localPosition)),
            ),
        if (slide)
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
                HorizontalDragGestureRecognizer.new,
                (drag) => drag
                  ..onStart = ((details) => onMove(details.localPosition))
                  ..onUpdate = ((details) => onMove(details.localPosition)),
              ),
      },
      child: child,
    ),
  );
}

/// The card next to the selected bar or dot.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.name,
    required this.creator,
    required this.facts,
    required this.onTap,
  });

  final String name;
  final Creator creator;
  final Map<String, String> facts;
  final VoidCallback? onTap;

  static const _width = 196.0;

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 11);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: _width,
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: BoxDecoration(
          color: context.colors.paper,
          border: Border.all(color: colorFor(context, creator)),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(color: Color(0x24000000), blurRadius: 14, offset: Offset(0, 4)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CreatorLogo(creator, size: 14),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            for (final MapEntry(:key, :value) in facts.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    Expanded(child: Text(key, style: small)),
                    const SizedBox(width: 8),
                    Text(
                      value,
                      style: small
                          .merge(tabular)
                          .copyWith(color: context.colors.ink, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            if (onTap != null) Text('Tap for details', style: small),
          ],
        ),
      ),
    );
  }
}

/// Puts the card beside, above or below the selection: the first place that covers the
/// fewest of the areas to [avoid].
class _CardPosition extends SingleChildLayoutDelegate {
  _CardPosition(this.anchor, {this.avoid = const []});

  final Offset anchor;
  final List<Rect> avoid;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size card) {
    const gap = 16.0;
    final left = anchor.dx - gap - card.width;
    final right = anchor.dx + gap;
    final middle = anchor.dx - card.width / 2;
    final beside = anchor.dy - card.height / 3;
    final onRight = anchor.dx <= size.width / 2;
    final selection = Rect.fromCircle(center: anchor, radius: 8);

    Offset? best;
    var fewest = double.infinity;
    for (final place in [
      Offset(onRight ? right : left, beside),
      Offset(onRight ? left : right, beside),
      for (final x in [middle, onRight ? right : left]) ...[
        Offset(x, anchor.dy - gap - card.height),
        Offset(x, anchor.dy + gap),
        Offset(x, 0),
        Offset(x, size.height),
      ],
    ]) {
      final inside = Offset(
        place.dx.clamp(0.0, math.max(0.0, size.width - card.width)),
        place.dy.clamp(0.0, math.max(0.0, size.height - card.height)),
      );
      final area = inside & card;
      // Hiding the selection itself is the last resort.
      final covered = avoid.where(area.overlaps).length + (area.overlaps(selection) ? 1000.0 : 0.0);
      if (covered < fewest) {
        best = inside;
        fewest = covered;
      }
    }
    return best!;
  }

  @override
  bool shouldRelayout(_CardPosition old) => anchor != old.anchor || avoid != old.avoid;
}

/// How strongly to draw what is not selected.
const _faded = 0.2;

/// The site's column chart: brand-colored bars, a logo under each, slanted names.
/// Scrolls sideways when the bars do not fit. Tap a bar, or press and slide, to see it.
class ColumnChart extends StatefulWidget {
  const ColumnChart({super.key, required this.items, required this.valueName, this.baseline = 0});

  final List<ChartItem> items;

  /// What the values are, for the card.
  final String valueName;

  /// Where bars start. Elo scores have no zero, so arena charts start higher.
  final double baseline;

  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart> {
  static const _plotHeight = 170.0;
  static const _labelHeight = 96.0;

  /// Room on the left for the first slanted name.
  static const _inset = 36.0;
  static const _minSlot = 34.0;

  final _scroll = ScrollController();
  int? _selected;

  @override
  void didUpdateWidget(ColumnChart old) {
    super.didUpdateWidget(old);
    final i = _selected;
    if (i == null) return;
    if (i >= widget.items.length || widget.items[i].label != old.items[i].label) _selected = null;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(int? index) {
    if (index == _selected) return;
    if (index != null) HapticFeedback.selectionClick();
    setState(() => _selected = index);
  }

  void _open(int index) {
    widget.items[index].onTap?.call();
    _select(null);
  }

  /// The width of one bar and its gap. If not all bars fit, the last visible one is
  /// cut in half, to show that there are more.
  static double _slotFor(double width, int count) {
    final room = width - _inset;
    if (room / count >= _minSlot) return room / count;
    return room / (math.max(1, (room / _minSlot - 0.5).floor()) + 0.5);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final top = items.map((i) => i.value).fold(0.0, math.max);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = _slotFor(constraints.maxWidth, items.length);
        final width = _inset + slot * items.length;
        final painter = _ColumnPainter(
          items: items,
          theme: context.colors,
          colors: [for (final i in items) colorFor(context, i.creator)],
          baseline: widget.baseline,
          inset: _inset,
          ceiling: widget.baseline == 0 ? niceCeiling(top) : top + (top - widget.baseline) * 0.15,
          selected: _selected,
        );
        int at(Offset position) =>
            ((position.dx - _inset) / slot).floor().clamp(0, items.length - 1);
        final chart = _Explorer(
          onTap: (position) =>
              at(position) == _selected ? _open(at(position)) : _select(at(position)),
          onMove: (position) => _select(at(position)),
          onLeave: () => _select(null),
          child: Stack(
            children: [
              Column(
                children: [
                  CustomPaint(size: Size(width, _plotHeight), painter: painter),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const SizedBox(width: _inset),
                      for (final (i, item) in items.indexed)
                        SizedBox(
                          width: slot,
                          child: Center(
                            child: Opacity(
                              opacity: _selected == null || _selected == i ? 1 : _faded,
                              child: CreatorLogo(item.creator, size: math.min(15, slot - 4)),
                            ),
                          ),
                        ),
                    ],
                  ),
                  CustomPaint(
                    size: Size(width, _labelHeight),
                    painter: _SlantedLabels(
                      [for (final i in items) i.label],
                      _inset,
                      _selected,
                      context.colors.ink,
                    ),
                  ),
                ],
              ),
              if (_selected case final i?)
                // Inside the scrolling part, over what is visible of it.
                Positioned(
                  left: _scroll.offset,
                  width: constraints.maxWidth,
                  top: 0,
                  bottom: 0,
                  child: CustomSingleChildLayout(
                    delegate: _CardPosition(
                      Offset(
                        _inset + slot * (i + 0.5) - _scroll.offset,
                        _plotHeight - painter.heightOf(items[i], _plotHeight),
                      ),
                    ),
                    child: _ChartCard(
                      name: items[i].label,
                      creator: items[i].creator,
                      facts: {widget.valueName: items[i].valueLabel},
                      onTap: items[i].onTap == null ? null : () => _open(i),
                    ),
                  ),
                ),
            ],
          ),
        );
        return TapRegion(
          onTapOutside: (_) => _select(null),
          child: Semantics(
            label: items.map((i) => '${i.label}: ${i.valueLabel}').join(', '),
            child: ExcludeSemantics(
              child: NotificationListener<ScrollStartNotification>(
                onNotification: (scroll) {
                  if (scroll.dragDetails != null) _select(null);
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  child: chart,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ColumnPainter extends CustomPainter {
  _ColumnPainter({
    required this.items,
    required this.theme,
    required this.colors,
    required this.baseline,
    required this.ceiling,
    required this.inset,
    required this.selected,
  });

  final int? selected;
  final List<ChartItem> items;
  final AppColors theme;
  final List<Color> colors;
  final double baseline;
  final double ceiling;
  final double inset;

  double heightOf(ChartItem item, double height) =>
      height * ((item.value - baseline) / (ceiling - baseline)).clamp(0.012, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    for (final share in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final y = size.height * (1 - share);
      _dashedLine(canvas, Offset(0, y), Offset(size.width, y), theme.grid);
    }
    final slot = (size.width - inset) / items.length;
    final barWidth = math.min(slot * 0.74, 40.0);

    // Values go inside the bars only if all of them fit, so a chart never mixes both.
    // Above the bars, long values like $14.89 shrink together until neighbours clear.
    const style = TextStyle(fontFamily: 'Inter', fontSize: 11, height: 1, letterSpacing: -0.2);
    final widest = items.map((i) => _text(i.valueLabel, style).width).fold(1.0, math.max);
    final inside = widest <= barWidth - 3 && items.every((i) => heightOf(i, size.height) > 30);
    final fontSize = inside ? 11.0 : math.min(11.0, 11 * (slot - 2) / widest);

    for (final (i, item) in items.indexed) {
      final height = heightOf(item, size.height);
      final strength = selected == null || selected == i ? 1.0 : _faded;
      final center = inset + slot * (i + 0.5);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(center - barWidth / 2, size.height - height, barWidth, height),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = colors[i].withValues(alpha: strength),
      );
      final label = _text(
        item.valueLabel,
        style.copyWith(
          fontSize: fontSize,
          color: (inside ? theme.textOn(colors[i]) : theme.ink).withValues(alpha: strength),
        ),
      );
      final y = inside ? size.height - (height + label.height) / 2 : size.height - height - 14;
      label.paint(canvas, Offset(center - label.width / 2, math.max(0, y)));
    }
  }

  @override
  bool shouldRepaint(_ColumnPainter old) =>
      items != old.items ||
      theme != old.theme ||
      ceiling != old.ceiling ||
      baseline != old.baseline ||
      selected != old.selected;
}

class _SlantedLabels extends CustomPainter {
  _SlantedLabels(this.labels, this.inset, this.selected, this.ink);

  final List<String> labels;
  final double inset;
  final int? selected;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = (size.width - inset) / labels.length;
    const style = TextStyle(fontFamily: 'Inter', fontSize: 10.5, height: 1.05);
    for (final (i, label) in labels.indexed) {
      final center = inset + slot * (i + 0.5);
      // Labels hang down and to the left, so the first ones have less room.
      final room = math.min(
        size.height / math.sin(math.pi / 3) - 14,
        (center - 9) / math.cos(math.pi / 3),
      );
      final strength = selected == null || selected == i ? 1.0 : _faded;
      final painter = _text(
        label,
        style.copyWith(color: ink.withValues(alpha: strength)),
        maxWidth: math.max(room, 48),
        maxLines: 2,
      );
      canvas
        ..save()
        ..translate(center, 6)
        ..rotate(-math.pi / 3);
      painter.paint(canvas, Offset(-painter.width, -painter.height / 2 + 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SlantedLabels old) =>
      labels != old.labels || selected != old.selected || ink != old.ink;
}

class ScatterPoint {
  const ScatterPoint({
    required this.x,
    required this.y,
    required this.creator,
    required this.name,
    required this.facts,
    this.label = '',
    this.onTap,
  });

  /// The full name and the numbers, for the card.
  final String name;
  final Map<String, String> facts;

  final double x;
  final double y;

  /// Drawn next to the dot if there is room.
  final String label;
  final Creator creator;
  final VoidCallback? onTap;
}

/// The x axis of a scatter chart: where a value goes, and which values get a mark.
abstract class ScatterAxis {
  const ScatterAxis();

  double position(double value) => value;

  /// Empty space on both sides, in [position] units.
  double padding(double min, double max) => math.max((max - min) * 0.04, 0.05);

  Iterable<(double, String)> marks(double min, double max);
}

/// For values that span several orders of magnitude, such as prices.
class LogAxis extends ScatterAxis {
  const LogAxis({this.unit = ''});

  /// Put in front of each number, such as "$".
  final String unit;

  @override
  double position(double value) => math.log(value) / math.ln10;

  @override
  double padding(double min, double max) => 0.1;

  @override
  Iterable<(double, String)> marks(double min, double max) sync* {
    for (var power = min.floor(); power <= max.ceil(); power++) {
      for (final step in [1, 3]) {
        final value = step * math.pow(10, power).toDouble();
        yield (value, '$unit${value >= 1 ? formatCompact(value) : value.toStringAsPrecision(1)}');
      }
    }
  }
}

/// For dates, as milliseconds since the epoch. Marks the start of quarters or years.
class DateAxis extends ScatterAxis {
  const DateAxis();

  static const _day = 86400000.0;

  @override
  double padding(double min, double max) => math.max((max - min) * 0.04, 10 * _day);

  @override
  Iterable<(double, String)> marks(double min, double max) sync* {
    final months = (max - min) / _day > 900 ? 12 : 3;
    var date = DateTime.utc(DateTime.fromMillisecondsSinceEpoch(min.round(), isUtc: true).year);
    while (date.millisecondsSinceEpoch <= max) {
      yield (
        date.millisecondsSinceEpoch.toDouble(),
        date.month == 1 ? '${date.year}' : formatMonth(date),
      );
      date = DateTime.utc(date.year, date.month + months);
    }
  }
}

/// Dots for two numbers per model. Tap a dot, or slide over the chart, to see it.
class ScatterChart extends StatefulWidget {
  const ScatterChart({
    super.key,
    required this.points,
    required this.xLabel,
    required this.yLabel,
    this.axis = const LogAxis(),
    this.lines = const [],
    this.lineColor,
  });

  final List<ScatterPoint> points;
  final String xLabel;
  final String yLabel;
  final ScatterAxis axis;

  /// Points to join with a line, in order.
  final List<List<ScatterPoint>> lines;

  /// One color for all lines, for lines that join different models. Without it each line
  /// is one model: it has the model's color and lights up as a whole.
  final Color? lineColor;

  @override
  State<ScatterChart> createState() => _ScatterChartState();
}

class _ScatterChartState extends State<ScatterChart> {
  static const _height = 260.0;

  int? _selected;

  @override
  void didUpdateWidget(ScatterChart old) {
    super.didUpdateWidget(old);
    final i = _selected;
    if (i == null) return;
    if (i >= widget.points.length || widget.points[i].name != old.points[i].name) _selected = null;
  }

  void _select(int? index) {
    if (index == _selected) return;
    if (index != null) HapticFeedback.selectionClick();
    setState(() => _selected = index);
  }

  void _open(int index) {
    widget.points[index].onTap?.call();
    _select(null);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final points = widget.points;
      final painter = _ScatterPainter(
        points: points,
        axis: widget.axis,
        lines: widget.lines,
        lineColor: widget.lineColor,
        theme: context.colors,
        colors: {for (final p in points) p: colorFor(context, p.creator)},
        selected: _selected == null ? null : points[_selected!],
      );
      final size = Size(constraints.maxWidth, _height);
      final small = Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 11);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.yLabel, style: small),
          const SizedBox(height: 6),
          TapRegion(
            onTapOutside: (_) => _select(null),
            child: Semantics(
              label:
                  'Scatter chart of ${widget.yLabel} against ${widget.xLabel} '
                  'for ${points.length} models',
              child: _Explorer(
                slide: true,
                onTap: (position) {
                  final (index, distance) = painter.nearest(size, position);
                  if (distance > 36) return _select(null);
                  index == _selected ? _open(index) : _select(index);
                },
                onMove: (position) => _select(painter.nearest(size, position).$1),
                onLeave: () => _select(null),
                child: Stack(
                  children: [
                    CustomPaint(size: size, painter: painter),
                    if (_selected case final i?)
                      Positioned.fill(
                        child: CustomSingleChildLayout(
                          delegate: _CardPosition(
                            painter.position(size, points[i]),
                            avoid: painter.litAreas(size),
                          ),
                          child: _ChartCard(
                            name: points[i].name,
                            creator: points[i].creator,
                            facts: points[i].facts,
                            onTap: points[i].onTap == null ? null : () => _open(i),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(widget.xLabel, style: small),
          ),
        ],
      );
    },
  );
}

class _ScatterPainter extends CustomPainter {
  _ScatterPainter({
    required this.points,
    required this.axis,
    required this.lines,
    required this.lineColor,
    required this.theme,
    required this.colors,
    required this.selected,
  }) : _maxY = niceCeiling(points.map((p) => p.y).reduce(math.max)) {
    final xs = points.map((p) => axis.position(p.x));
    final min = xs.reduce(math.min), max = xs.reduce(math.max);
    final padding = axis.padding(min, max);
    _minX = min - padding;
    _maxX = max + padding;
  }

  final List<ScatterPoint> points;
  final ScatterAxis axis;
  final List<List<ScatterPoint>> lines;
  final Color? lineColor;
  final AppColors theme;
  final Map<ScatterPoint, Color> colors;
  final ScatterPoint? selected;
  late final double _minX, _maxX;
  final double _maxY;

  static const _left = 26.0, _bottom = 20.0, _top = 6.0;

  double _x(Size size, double value) =>
      _left + (axis.position(value) - _minX) / (_maxX - _minX) * (size.width - _left - 8);

  Offset position(Size size, ScatterPoint p) =>
      Offset(_x(size, p.x), _top + (1 - p.y / _maxY) * (size.height - _bottom - _top));

  /// The lines that light up with the selected dot, because they are one model.
  Iterable<List<ScatterPoint>> get _litLines =>
      lineColor == null ? lines.where((line) => line.contains(selected)) : const [];

  Set<ScatterPoint> get _lit => {?selected, for (final line in _litLines) ...line};

  /// Names for the lit dots, except the selected one, which the card names.
  Map<ScatterPoint, (TextPainter, Offset)> _litNames(Size size) {
    final lit = _lit;
    return _place(size, {
      for (final p in lit)
        if (p != selected) p: p.name,
    }, lit);
  }

  /// Where the lit lines and names are, in small pieces, so the card can stay off them.
  List<Rect> litAreas(Size size) => [
    for (final line in _litLines)
      for (var i = 1; i < line.length; i++)
        for (var step = 0; step <= 8; step++)
          Rect.fromCircle(
            center: Offset.lerp(position(size, line[i - 1]), position(size, line[i]), step / 8)!,
            radius: 5,
          ),
    for (final (label, place) in _litNames(size).values) place & label.size,
  ];

  /// The index of the closest dot, and how far away it is.
  (int, double) nearest(Size size, Offset touch) {
    var best = (0, double.infinity);
    for (final (i, point) in points.indexed) {
      final distance = (position(size, point) - touch).distance;
      if (distance < best.$2) best = (i, distance);
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final marks = TextStyle(fontFamily: 'Inter', fontSize: 10, color: theme.muted);
    for (var i = 0; i <= 4; i++) {
      final value = _maxY * i / 4;
      final y = _top + (1 - i / 4) * (size.height - _bottom - _top);
      _dashedLine(canvas, Offset(_left, y), Offset(size.width, y), theme.grid);
      final label = _text(formatCompact(value), marks);
      label.paint(canvas, Offset(_left - 6 - label.width, y - label.height / 2));
    }
    var free = _left - 10;
    for (final (value, text) in axis.marks(_minX, _maxX)) {
      final mark = axis.position(value);
      if (mark < _minX || mark > _maxX) continue;
      final label = _text(text, marks);
      final left = math.min(_x(size, value) - label.width / 2, size.width - label.width);
      if (left < free) continue;
      label.paint(canvas, Offset(left, size.height - _bottom + 6));
      free = left + label.width + 8;
    }

    final lit = _lit;
    double strength(ScatterPoint p) => selected == null || lit.contains(p) ? 1 : _faded;

    for (final line in lines) {
      final path = Path()..addPolygon([for (final p in line) position(size, p)], false);
      final isLit = lineColor == null && lit.contains(line.first);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isLit ? 2 : 1.5
          ..color = (lineColor ?? colors[line.first]!).withValues(
            alpha: isLit ? 1 : 0.55 * (selected == null ? 1 : _faded),
          ),
      );
    }

    // Lit dots last, so none of the others cover them.
    for (final p in [...points.where((p) => !lit.contains(p)), ...lit]) {
      final center = position(size, p);
      final radius = p == selected ? 6.0 : 4.5;
      canvas
        ..drawCircle(center, radius + 1, Paint()..color = theme.paper)
        ..drawCircle(center, radius, Paint()..color = colors[p]!.withValues(alpha: strength(p)));
    }

    final names = _place(size, {
      for (final p in points)
        if (p.label.isNotEmpty) p: p.label,
    }, points);
    final litNames = _litNames(size);
    for (final MapEntry(key: point, value: (label, place)) in names.entries) {
      if (lit.contains(point)) continue;
      if (litNames.values.any((other) => (other.$2 & other.$1.size).overlaps(place & label.size))) {
        continue;
      }
      _name(point.label, strength(point)).paint(canvas, place);
    }
    for (final (label, place) in litNames.values) {
      label.paint(canvas, place);
    }
  }

  TextPainter _name(String text, double strength) => _text(
    text,
    TextStyle(
      fontFamily: 'Inter',
      fontSize: 10,
      color: theme.ink.withValues(alpha: strength),
    ),
    maxWidth: 130,
    maxLines: 1,
  );

  /// Places as many names as fit without covering another name or one of the [dots].
  Map<ScatterPoint, (TextPainter, Offset)> _place(
    Size size,
    Map<ScatterPoint, String> names,
    Iterable<ScatterPoint> dots,
  ) {
    final taken = [for (final p in dots) Rect.fromCircle(center: position(size, p), radius: 5)];
    final placed = <ScatterPoint, (TextPainter, Offset)>{};
    for (final MapEntry(key: point, value: name) in names.entries) {
      final label = _name(name, 1);
      for (final offset in [
        Offset(8, -label.height / 2),
        Offset(-8 - label.width, -label.height / 2),
        Offset(-label.width / 2, -9 - label.height),
        Offset(-label.width / 2, 9),
        Offset(-label.width - 2, -8 - label.height),
        Offset(2, -8 - label.height),
      ]) {
        final rect = (position(size, point) + offset) & label.size;
        final fits =
            rect.left >= _left &&
            rect.right <= size.width &&
            rect.top >= 0 &&
            !taken.any((t) => t.overlaps(rect));
        if (!fits) continue;
        placed[point] = (label, rect.topLeft);
        taken.add(rect);
        break;
      }
    }
    return placed;
  }

  @override
  bool shouldRepaint(_ScatterPainter old) =>
      points != old.points || selected != old.selected || theme != old.theme;
}

/// One labelled bar, for capability scores and comparisons.
class MeterRow extends StatelessWidget {
  const MeterRow({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.share,
    required this.color,
  });

  final String label;
  final String valueLabel;

  /// Bar length from 0 to 1, or null when not measured.
  final double? share;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
              const SizedBox(width: 12),
              Text(valueLabel, style: Theme.of(context).textTheme.labelLarge!.merge(tabular)),
            ],
          ),
          const SizedBox(height: 6),
          Bar(share: share, color: color),
        ],
      ),
    ),
  );
}

class Bar extends StatelessWidget {
  const Bar({super.key, required this.share, required this.color, this.height = 6});

  final double? share;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: Container(
      height: height,
      color: context.colors.surface,
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: (share ?? 0).clamp(0.0, 1.0),
        child: Container(color: color),
      ),
    ),
  );
}

/// An Elo score as a dot on a shared scale, with its confidence interval.
class IntervalBar extends StatelessWidget {
  const IntervalBar({
    super.key,
    required this.value,
    required this.margin,
    required this.min,
    required this.max,
    required this.color,
  });

  final double value;
  final double margin;
  final double min;
  final double max;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 10),
    painter: _IntervalPainter(this, context.colors.surface),
  );
}

class _IntervalPainter extends CustomPainter {
  _IntervalPainter(this.bar, this.track);

  final IntervalBar bar;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double v) => (v - bar.min) / math.max(bar.max - bar.min, 1) * size.width;
    final y = size.height / 2;
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(0, y), Offset(size.width, y), line(track, 4))
      ..drawLine(
        Offset(x(bar.value - bar.margin), y),
        Offset(x(bar.value + bar.margin), y),
        line(bar.color.withValues(alpha: 0.35), 4),
      )
      ..drawCircle(Offset(x(bar.value), y), 4, Paint()..color = bar.color);
  }

  @override
  bool shouldRepaint(_IntervalPainter old) => bar != old.bar || track != old.track;
}
