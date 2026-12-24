/// Copies the rules of an SVG's `<style>` block onto the elements that use them.
///
/// flutter_svg ignores `<style>`, which turns some logos into solid black shapes.
/// This handles what drawing tools export: plain class selectors, without nesting.
String inlineSvgStyles(String svg) {
  final block = RegExp(r'<style[^>]*>(.*?)</style>', dotAll: true);
  final rules = <String, String>{};
  for (final style in block.allMatches(svg)) {
    for (final rule in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(style[1]!)) {
      final body = rule[2]!.replaceAll(RegExp(r'\s+'), ' ').trim();
      for (final selector in rule[1]!.split(',')) {
        final name = selector.trim();
        if (!name.startsWith('.')) continue;
        final separator = body.endsWith(';') ? '' : ';';
        rules.update(
          name.substring(1),
          (old) => '$old$body$separator',
          ifAbsent: () => '$body$separator',
        );
      }
    }
  }
  if (rules.isEmpty) return svg;
  return svg.replaceAll(block, '').replaceAllMapped(RegExp(r'\sclass="([^"]*)"'), (match) {
    final style = match[1]!.split(RegExp(r'\s+')).map((name) => rules[name] ?? '').join();
    return style.isEmpty ? '' : ' style="${style.replaceAll('"', "'")}"';
  });
}
