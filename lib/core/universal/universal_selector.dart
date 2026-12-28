import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// Tiny selector evaluator for universal scraper rules.
///
/// A rule is `selector` or `selector@attr`:
///  * `".result-item"`     → the element's text, trimmed
///  * `"a@href"`           → the `href` attribute
///  * `"img@data-src"`     → any attribute
///  * `"@href"`            → an attribute of the element the rule is read in
///    (a list item that *is* the link, which is how a chapter list reads)
///
/// A selector may be a CSS-ish chain (`".card .title"`) or a comma list of
/// fallbacks (`"h1, .title"`), the first hit winning. Kept deliberately small —
/// no full CSS engine — because a scraper config only ever needs a class/id/tag
/// path and an optional attribute.
class UniversalSelector {
  const UniversalSelector._();

  /// Parse an HTML document once per page.
  static dom.Document parse(String body) => html_parser.parse(body);

  /// Split `"a@href"` into selector + attribute. Attribute is null for text.
  static (String, String?) _split(String rule) {
    final at = rule.lastIndexOf('@');
    if (at < 0) return (rule.trim(), null);
    // `@attr`: the scoped element itself, which is the item when the item is
    // the link (a chapter list of plain anchors).
    if (at == 0) return ('', rule.substring(1).trim());
    return (rule.substring(0, at).trim(), rule.substring(at + 1).trim());
  }

  /// The comma-separated fallbacks of [rule], each already split into its
  /// selector and attribute. Split before the attribute is read: a fallback
  /// list like `".post-title a@href, h3 a@href"` puts an `@` in every part.
  static List<(String, String?)> _parts(String rule) => [
        for (final part in rule.split(','))
          if (part.trim().isNotEmpty) _split(part),
      ];

  /// The first element matching [rule]'s selector, or null.
  static dom.Element? firstElement(dom.Document doc, String rule) {
    for (final (sel, _) in _parts(rule)) {
      if (sel.isEmpty) continue;
      final el = _firstFor(doc, sel);
      if (el != null) return el;
    }
    return null;
  }

  /// Every element matching [rule]'s selector, in document order.
  static List<dom.Element> elements(dom.Document doc, String rule) {
    final out = <dom.Element>[];
    for (final (sel, _) in _parts(rule)) {
      if (sel.isEmpty) continue;
      out.addAll(_allFor(doc, sel));
    }
    return out;
  }

  /// Read one field: text, or an attribute when the rule says `@attr`.
  /// Returns null when nothing matches (callers drop empty fields). The first
  /// fallback that yields a value wins, so a page whose first selector is
  /// absent still reads from its second.
  static String? read(dom.Document doc, String rule) {
    for (final (sel, attr) in _parts(rule)) {
      final el = sel.isEmpty ? doc.documentElement : _firstFor(doc, sel);
      final v = _value(el, attr == null ? rule : '@$attr');
      if (v != null) return v;
    }
    return null;
  }

  /// Read a field from an already-scoped element (a list item).
  static String? readIn(dom.Element scope, String rule) {
    for (final (sel, attr) in _parts(rule)) {
      final el = sel.isEmpty ? scope : _firstFor(scope, sel);
      final v = _value(el, attr == null ? rule : '@$attr');
      if (v != null) return v;
    }
    return null;
  }

  static String? _value(dom.Element? el, String rule) {
    if (el == null) return null;
    final (_, attr) = _split(rule);
    final raw = attr != null
        ? (attr == 'text' ? el.text : el.attributes[attr])
        : el.text;
    final v = (raw ?? '').trim();
    return v.isEmpty ? null : v;
  }

  /// First descendant-or-self matching a single (non-comma) selector path.
  static dom.Element? _firstFor(dom.Node scope, String selector) {
    final els = _allFor(scope, selector);
    return els.isEmpty ? null : els.first;
  }

  /// All descendants matching a single (non-comma) selector path.
  static List<dom.Element> _allFor(dom.Node scope, String selector) {
    if (selector.isEmpty) return const [];
    final parts = selector.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return const [];

    // Walk the path one simple selector at a time.
    var current = <dom.Element>[
      if (scope is dom.Element) scope else ...scope.children,
    ];
    // If the first part is a descendant of `scope` (typical), start from all
    // elements under scope; if scope itself matches, keep it (readIn case).
    for (var i = 0; i < parts.length; i++) {
      final simple = parts[i];
      final isFirst = i == 0;
      final next = <dom.Element>[];
      final pool = isFirst
          ? _descendantsAndSelf(scope)
          : current.expand(_descendantsAndSelf);
      for (final el in pool) {
        if (_matchesSimple(el, simple)) next.add(el);
      }
      if (isFirst) {
        // For the first part, if scope itself is not the target we still want
        // matches anywhere beneath it, which `pool` already covers.
      }
      current = next;
      if (current.isEmpty) return const [];
    }
    return current;
  }

  static Iterable<dom.Element> _descendantsAndSelf(dom.Node node) sync* {
    if (node is dom.Element) yield node;
    for (final c in node.children) {
      yield* _descendantsAndSelf(c);
    }
  }

  /// Match one simple selector: `tag`, `.class`, `#id`, `[attr]`, `[attr=val]`.
  static bool _matchesSimple(dom.Element el, String simple) {
    var rest = simple;
    // Compound selectors like `a.btn` or `.card.alt` are split by the
    // leading token rules below; handle the common single-form cases plus
    // stacked class/id/attr by peeling them off.
    // Tag name prefix.
    final tagMatch = RegExp(r'^[a-zA-Z][a-zA-Z0-9-]*').firstMatch(rest);
    if (tagMatch != null) {
      if (el.localName?.toLowerCase() != tagMatch.group(0)!.toLowerCase()) {
        return false;
      }
      rest = rest.substring(tagMatch.group(0)!.length);
    }
    // Peel `.class`, `#id`, `[attr]`, `[attr=val]` in any order.
    final token = RegExp(r'(?:\.([\w-]+)|#([\w-]+)|\[([\w-]+)(?:([~|^$*]?)=([^\]]+))?\])');
    var consumed = 0;
    for (final m in token.allMatches(rest)) {
      consumed += m.group(0)!.length;
      if (m.group(1) != null) {
        if (!el.classes.contains(m.group(1))) return false;
      } else if (m.group(2) != null) {
        if (el.id != m.group(2)) return false;
      } else if (m.group(3) != null) {
        final name = m.group(3)!;
        final op = m.group(4) ?? '';
        final want = m.group(5)?.replaceAll(RegExp(r'''^["']|["']$'''), '');
        if (!el.attributes.containsKey(name)) return false;
        if (want != null) {
          final have = el.attributes[name] ?? '';
          final ok = switch (op) {
            '*' => have.contains(want),
            '^' => have.startsWith(want),
            r'$' => have.endsWith(want),
            '~' => have.split(' ').contains(want),
            '|' => have == want || have.startsWith('$want-'),
            _ => have == want,
          };
          if (!ok) return false;
        }
      }
    }
    // Anything left over is unsupported syntax — treat as a non-match so a
    // bad rule drops the field instead of silently matching everything.
    if (consumed < rest.length) return false;
    return true;
  }
}

/// Substitute `{query}`, `{page}`, `{href}`, `{id}`, `{ep}`, `{lang}` in a
/// template and resolve the result against a base URL.
String resolveTemplate(
  String template, {
  String base = '',
  String? query,
  int? page,
  String? href,
  String? id,
  String? ep,
  String? lang,
}) {
  var out = template
      .replaceAll('{query}', Uri.encodeQueryComponent(query ?? ''))
      .replaceAll('{q}', Uri.encodeQueryComponent(query ?? ''))
      .replaceAll('{page}', (page ?? 1).toString())
      .replaceAll('{href}', href ?? '')
      .replaceAll('{id}', id ?? '')
      .replaceAll('{ep}', ep ?? '')
      .replaceAll('{lang}', lang ?? '');
  if (out.startsWith('http://') || out.startsWith('https://')) return out;
  final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  final p = out.startsWith('/') ? out : '/$out';
  return '$b$p';
}
