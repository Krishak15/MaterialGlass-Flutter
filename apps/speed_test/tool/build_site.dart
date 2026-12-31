// Makes the pages around the live demo:
//
//   flutter build web --wasm -t lib/site.dart \
//     --base-href /MaterialGlass-Flutter/ --no-web-resources-cdn
//   dart run tool/build_site.dart
//
// The text comes from the package's README and doc/components.md, and the code
// samples from test/site_snippets.dart. Run it in apps/speed_test.
import 'dart:convert';
import 'dart:io';

const String site = 'https://krishak15.github.io/MaterialGlass-Flutter/';
const String repository = 'https://github.com/Krishak15/MaterialGlass-Flutter';
const String pub = 'https://pub.dev/packages/material_liquid_glass';
const String package = '../../packages/material_liquid_glass';
const String out = 'build/web';

/// A page that shows a section of a document.
class Guide {
  const Guide(
    this.title,
    this.file,
    this.sections,
    this.description, {
    this.demo,
  });
  final String title;
  final String file;
  final List<String> sections;

  /// What search results show.
  final String description;

  /// The page of the sandbox in the preview.
  final String? demo;
}

const List<Guide> guides = [
  Guide(
    'Getting started',
    'README.md',
    ['Install', 'Quick start'],
    'Add Material liquid glass to a Flutter app: install the package and draw '
        'your first glass button.',
  ),
  Guide(
    'Shader warm-up',
    'README.md',
    ['Warm up the shader'],
    'Load the liquid glass shader before the first frame, so glass shows at '
        'once in your Flutter app.',
  ),
  Guide(
    'The look',
    'README.md',
    ['Change the look'],
    'Bevel, refraction, color fringe, blur and tint: every setting for the '
        'look of liquid glass in Flutter.',
  ),
  Guide(
    'Clear glass',
    'README.md',
    ['Clear glass'],
    'Real clear liquid glass for Flutter: refraction, color fringe, light and '
        'shadow, with text that turns light or dark to stay readable.',
    demo: 'clear-glass',
  ),
  Guide(
    'Interaction',
    'README.md',
    ['Keyboard, mouse and disabled'],
    'Keyboard focus, hover and disabled states of the liquid glass components, '
        'and glass that shrinks in and out.',
  ),
  Guide(
    'Your own glass',
    'README.md',
    ['Make your own glass'],
    'Turn any Flutter widget into liquid glass, and let shapes melt into each '
        'other in a group.',
  ),
  Guide(
    'Engines',
    'README.md',
    ['Choose how glass is drawn', 'Performance'],
    'How Material Liquid Glass gets the pixels behind the glass on phones, '
        'desktops and the web, and how to keep it fast.',
  ),
  Guide(
    'Flat glass',
    'doc/components.md',
    ['Flat glass'],
    'Many liquid glass controls on one glass panel in Flutter, for the cost of '
        'a single piece of glass.',
    demo: 'tool-panel',
  ),
  Guide(
    'Large text',
    'doc/components.md',
    ['Large text'],
    'How the liquid glass components grow with the text size that people set '
        'on their phone.',
  ),
  Guide(
    'Testing',
    'README.md',
    ['Test an app that uses it'],
    'Widget and golden tests for Flutter apps with liquid glass, without a '
        'GPU.',
  ),
  Guide(
    'Known limits',
    'README.md',
    ['Known limits'],
    'What is untested or missing in Material Liquid Glass for Flutter, before '
        'you build on it.',
  ),
];

/// The components, by the headings in doc/components.md.
const Map<String, List<String>> components = {
  'Buttons': [
    'Button',
    'Icon button',
    'Button group',
    'Split button',
    'Morph',
    'Magnet',
  ],
  'Controls': [
    'Segmented button',
    'Switch',
    'Slider',
    'Search bar',
    'Media controls',
    'Petal wheel',
  ],
  'Bars and menus': [
    'Navigation bar',
    'Floating toolbar',
    'FAB menu',
    'Popover',
    'Menu',
    'Radial menu',
    'Dialog',
    'Bottom sheet',
    'Toast',
    'Tool panel',
    'Progressive blur',
  ],
};

String slug(String title) => title.toLowerCase().replaceAll(' ', '-');

String escape(String text) =>
    const HtmlEscape(HtmlEscapeMode.element).convert(text);
String attribute(String text) =>
    const HtmlEscape(HtmlEscapeMode.attribute).convert(text);

Never fail(String message) {
  stderr.writeln('build_site: $message');
  exit(1);
}

/// The text below each `## ` heading.
Map<String, String> sectionsOf(String file) {
  final sections = <String, String>{};
  String? title;
  var lines = <String>[];
  void close() {
    if (title != null) sections[title] = lines.join('\n').trim();
    lines = [];
  }

  var code = false;
  for (final line in File('$package/$file').readAsLinesSync()) {
    if (line.startsWith('```')) code = !code;
    if (!code && line.startsWith('## ')) {
      close();
      title = line.substring(3).trim();
    } else {
      lines.add(line);
    }
  }
  close();
  return sections;
}

/// Reads the code samples, without what only makes them compile.
Map<String, String> readSnippets() {
  final source = File('test/site_snippets.dart').readAsStringSync();
  final state = <String, String>{
    for (final match in RegExp(
      r'^(enum (\w+) .*)$',
      multiLine: true,
    ).allMatches(source))
      match[2]!: match[1]!,
    for (final match
        in RegExp(
          r'^  ((?!//)\S[^=(]*?\b(_\w+)(?: =|\()[^;}]*[;}])',
          multiLine: true,
        ).allMatches(
          source.substring(
            source.indexOf('  // state\n'),
            source.indexOf('  // end\n'),
          ),
        ))
      match[2]!: match[1]!.replaceAll('\n  ', '\n'),
  };
  if (state.length < 5) fail('No state in test/site_snippets.dart.');
  final snippets = <String, String>{};
  String? page;
  var lines = <String>[];
  final start = RegExp(r'^\s*// ([a-z]+(?:-[a-z]+)*)$');
  final pages = {for (final names in components.values) ...names.map(slug)};
  for (final line in File('test/site_snippets.dart').readAsLinesSync()) {
    if (page == null) {
      final name = start.firstMatch(line)?[1];
      if (name != null && pages.contains(name)) page = name;
    } else if (line.trim() == '// end') {
      while (lines.last.trim().isEmpty) {
        lines.removeLast();
      }
      final indent = lines
          .where((line) => line.trim().isNotEmpty)
          .map((line) => line.length - line.trimLeft().length)
          .reduce((a, b) => a < b ? a : b);
      var text = [
        for (final line in lines)
          line.trim().isEmpty ? '' : line.substring(indent),
      ].join('\n');
      String used({required bool inState}) => [
        for (final MapEntry(key: name, value: code) in state.entries)
          if (name.startsWith('_') == inState &&
              RegExp('(?<!\\w)$name\\b').hasMatch(text))
            code,
      ].join('\n');
      final fields = used(inState: true);
      final types = used(inState: false);
      if (text.startsWith('return ')) {
        text =
            '// In its build method.\n'
            'final scheme = Theme.of(context).colorScheme;\n$text';
      }
      snippets[page] = [
        if (types.isNotEmpty) types,
        if (fields.isNotEmpty) '// In your State.\n$fields',
        text,
      ].join('\n\n');
      page = null;
      lines = [];
    } else {
      lines.add(line);
    }
  }
  return snippets;
}

// Code.

const Set<String> _keywords = {
  'as', 'async', 'await', 'bool', 'class', 'const', 'double', 'dynamic', //
  'else', 'enum', 'extends', 'false', 'final', 'for', 'if', 'import', 'in',
  'int', 'is', 'late', 'new', 'null', 'required', 'return', 'static', 'super',
  'switch', 'this', 'true', 'var', 'void', 'while', 'with',
};

final RegExp _token = RegExp(
  r"(//[^\n]*)|('(?:\\.|[^'\\])*'|"
  r'"(?:\\.|[^"\\])*")'
  r'|(@?[A-Za-z_$][\w$]*)|(\b\d[\w.]*)',
);

String highlight(String code, String language) {
  if (language != 'dart') return escape(code);
  final html = StringBuffer();
  var end = 0;
  for (final match in _token.allMatches(code)) {
    html.write(escape(code.substring(end, match.start)));
    end = match.end;
    final text = match[0]!;
    final kind = match[1] != null
        ? 'c'
        : match[2] != null
        ? 's'
        : match[4] != null
        ? 'n'
        : _keywords.contains(text)
        ? 'k'
        : RegExp(r'^_?[A-Z]').hasMatch(text)
        ? 't'
        : null;
    html.write(
      kind == null
          ? escape(text)
          : '<span class="$kind">${escape(text)}</span>',
    );
  }
  html.write(escape(code.substring(end)));
  return html.toString();
}

String codeBlock(String code, String language) =>
    '<div class="code"><button type="button" class="copy" hidden>Copy</button>'
    '<pre tabindex="0"><code>${highlight(code, language)}</code></pre></div>\n';

// Markdown: as much of it as the documents use.

String linkTo(String target) {
  if (target.startsWith('http')) return target;
  if (target.startsWith('#')) {
    final page = {
      'warm-up-the-shader': 'shader-warm-up',
      'make-your-own-glass': 'your-own-glass',
      'known-limits': 'known-limits',
      'clear-glass': 'clear-glass',
      'change-the-look': 'the-look',
      'large-text': 'large-text',
      'flat-glass': 'flat-glass',
    }[target.substring(1)];
    if (page != null) return '$page/';
    return '$repository/tree/main/packages/material_liquid_glass$target';
  }
  final path = Uri.parse('packages/material_liquid_glass/')
      .resolve(target)
      .toString();
  return '$repository/blob/main/$path';
}

String inline(String text) {
  final html = StringBuffer();
  final pattern = RegExp(r'`([^`]+)`|\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)]+)\)');
  var end = 0;
  for (final match in pattern.allMatches(text)) {
    html.write(escape(text.substring(end, match.start)));
    end = match.end;
    if (match[1] case final code?) {
      html.write('<code>${escape(code)}</code>');
    } else if (match[2] case final strong?) {
      html.write('<strong>${inline(strong)}</strong>');
    } else {
      html.write(
        '<a href="${attribute(linkTo(match[4]!))}"'
        '${linkTo(match[4]!).startsWith('http') ? '' : ' data-nav'}>'
        '${inline(match[3]!)}</a>',
      );
    }
  }
  html.write(escape(text.substring(end)));
  return html.toString();
}

String plain(String text) => text
    .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (match) => match[1]!)
    .replaceAll(RegExp(r'[`*]'), '');

List<String> cells(String row) => [
  for (final cell in row.substring(1, row.lastIndexOf('|')).split('|'))
    cell.trim(),
];

String table(List<String> rows) {
  final head = cells(rows.first);
  final body = rows.skip(2).map(cells);
  if (head.first == 'Parameter' && head.length == 4) {
    return '<dl class="api">\n${body.map((row) {
      final [name, type, fallback, text] = row;
      final note = switch (fallback) {
        '**required**' => '<span class="note">Required</span>',
        '*optional*' => '',
        _ => '<span class="note">Default ${inline(fallback)}</span>',
      };
      return '<div><dt>${inline(name)} <span class="type">'
          '${escape(plain(type))}</span></dt>'
          '<dd>${inline(text)} $note</dd></div>\n';
    }).join()}</dl>\n';
  }
  String row(List<String> cells, String tag) =>
      '<tr>${cells.map((cell) => '<$tag>${inline(cell)}</$tag>').join()}</tr>\n';
  return '<div class="table" tabindex="0"><table>\n'
      '<thead>${row(head, 'th')}</thead>\n'
      '<tbody>${body.map((cells) => row(cells, 'td')).join()}</tbody>\n'
      '</table></div>\n';
}

/// [heading] is the level that a `### ` gets on the page.
String markdown(String text, {int heading = 3}) {
  final html = StringBuffer();
  final lines = text.split('\n');
  final item = RegExp(r'^(?:-|\d+\.) ');
  bool starts(String line) =>
      line.isEmpty ||
      line.startsWith('```') ||
      line.startsWith('|') ||
      line.startsWith('### ') ||
      item.hasMatch(line);
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    if (line.trim().isEmpty) {
      i++;
    } else if (line.startsWith('```')) {
      final code = <String>[];
      for (i++; i < lines.length && !lines[i].startsWith('```'); i++) {
        code.add(lines[i]);
      }
      i++;
      html.write(codeBlock(code.join('\n'), line.substring(3).trim()));
    } else if (line.startsWith('|')) {
      final rows = <String>[];
      for (; i < lines.length && lines[i].startsWith('|'); i++) {
        rows.add(lines[i]);
      }
      html.write(table(rows));
    } else if (line.startsWith('### ')) {
      html.writeln('<h$heading>${inline(line.substring(4))}</h$heading>');
      i++;
    } else if (item.hasMatch(line)) {
      final tag = line.startsWith('-') ? 'ul' : 'ol';
      final items = <String>[];
      for (; i < lines.length && lines[i].isNotEmpty; i++) {
        if (item.hasMatch(lines[i])) {
          items.add(lines[i].replaceFirst(item, ''));
        } else {
          items.last += ' ${lines[i].trim()}';
        }
      }
      html.writeln(
        '<$tag>${items.map((text) => '<li>${inline(text)}</li>').join()}</$tag>',
      );
    } else {
      final words = <String>[line];
      for (i++; i < lines.length && !starts(lines[i]); i++) {
        words.add(lines[i]);
      }
      html.writeln('<p>${inline(words.join(' '))}</p>');
    }
  }
  return html.toString();
}

/// The paragraphs before the first table, list, code or heading.
(List<String>, String) splitIntro(String text) {
  final blocks = text.split(RegExp(r'\n\s*\n'));
  final intro = blocks
      .takeWhile((block) => !RegExp(r'^(\||-|`{3}|#|\d+\.)').hasMatch(block))
      .toList();
  return (
    [for (final block in intro) block.replaceAll('\n', ' ')],
    blocks.skip(intro.length).join('\n\n'),
  );
}

// Pages.

class Page {
  Page({
    required this.title,
    required this.group,
    required this.description,
    required this.body,
    this.path = '',
    this.demo,
    this.type,
    this.heading,
    this.lead = '',
  });

  final String title;
  final String group;
  final String description;
  final String body;
  final String path;

  /// The page of the sandbox in the preview.
  final String? demo;

  /// The name of the class.
  final String? type;
  final String? heading;
  final String lead;
}

String shell(Page page, List<Page> pages) {
  final at = pages.indexOf(page);
  final title = page.path.isEmpty
      ? 'Material Liquid Glass for Flutter: live demo and docs'
      : '${page.type == null
                ? page.title
                : !page.type!.startsWith('Glass')
                ? '${page.title} for Flutter'
                : 'Liquid glass ${page.title.replaceFirstMapped(RegExp('^[A-Z](?=[a-z])'), (m) => m[0]!.toLowerCase())} for Flutter'}'
            ' | Material Liquid Glass';
  final groups = <String, List<Page>>{};
  for (final page in pages) {
    groups.putIfAbsent(page.group, () => []).add(page);
  }
  String href(Page page) => page.path.isEmpty ? './' : '${page.path}/';
  final nav = [
    for (final MapEntry(:key, :value) in groups.entries)
      '<section><h2>$key</h2><ul>${[for (final link in value) '<li><a href="${href(link)}" data-nav'
            '${link == page ? ' aria-current="page"' : ''}>'
            '${escape(link.title)}</a></li>'].join()}</ul></section>',
  ].join('\n');
  String step(int to, String name) {
    if (to < 0 || to >= pages.length) return '<span></span>';
    return '<a href="${href(pages[to])}" data-nav rel="$name">'
        '<small>${name == 'prev' ? 'Previous' : 'Next'}</small>'
        '${escape(pages[to].title)}</a>';
  }

  final url = '$site${page.path.isEmpty ? '' : '${page.path}/'}';
  final values = {
    'title': escape(title),
    'description': attribute(page.description),
    'canonical': page.path == '404'
        ? '<meta name="robots" content="noindex">'
        : '<link rel="canonical" href="$url">\n'
              '  <meta property="og:url" content="$url">',
    'demo': attribute(page.demo ?? ''),
    'demo-hidden': page.demo == null ? 'hidden' : '',
    'nav': nav,
    'heading': escape(page.heading ?? page.title),
    'type': page.type == null ? '' : '<code>${escape(page.type!)}</code>',
    'lead': page.lead,
    'body': page.body,
    'steps': '${step(at - 1, 'prev')}${step(at + 1, 'next')}',
    'here': page.path.isEmpty ? './' : '${page.path}/',
    'site': site,
    'repository': repository,
    'pub': pub,
  };
  return File('tool/site.html').readAsStringSync().replaceAllMapped(
    RegExp(r'\{\{([a-z-]+)\}\}'),
    (match) => values[match[1]] ?? fail('No value for ${match[0]}.'),
  );
}

void main() {
  final web = Directory(out);
  if (!File('$out/flutter_bootstrap.js').existsSync()) {
    fail('Run "flutter build web -t lib/site.dart" first.');
  }
  final documents = {
    for (final file in ['README.md', 'doc/components.md'])
      file: sectionsOf(file),
  };
  final reference = documents['doc/components.md']!;
  final snippets = readSnippets();

  final known = {
    for (final names in components.values) ...names,
    for (final guide in guides)
      if (guide.file == 'doc/components.md') ...guide.sections,
  };
  for (final title in reference.keys) {
    if (!known.contains(title)) fail('"$title" is in no group of pages.');
  }

  final version = RegExp(
    r'^version: (\S+)',
    multiLine: true,
  ).firstMatch(File('$package/pubspec.yaml').readAsStringSync())![1]!;
  final install =
      '${codeBlock('flutter pub add material_liquid_glass', 'sh')}'
      '<p>These pages are for version $version.</p>\n';
  final status = RegExp(r'^> (\*\*Status:(?:.*\n> )*.*)$', multiLine: true)
      .firstMatch(File('$package/README.md').readAsStringSync())?[1]
      ?.replaceAll('\n> ', ' ');
  if (status == null) fail('No status in README.md.');
  final ported = RegExp(r'\[?`?(Glass\w+)`?.*\| *This port')
      .allMatches(File('$package/README.md').readAsStringSync())
      .map((match) => match[1]!)
      .toSet();
  if (ported.isEmpty) fail('No components of this port in README.md.');
  final componentPages = <Page>[];
  final list = StringBuffer();
  for (final MapEntry(key: group, value: names) in components.entries) {
    for (final name in names) {
      final text = reference[name] ?? fail('No section "$name".');
      final snippet = snippets[slug(name)] ?? fail('No code for "$name".');
      // The first heading is the component, and what is below it introduces it.
      // The radial menu starts with its controller, so it has no text of its
      // own here.
      final type = RegExp(r'### `(\w+)`').firstMatch(text)![1]!;
      final main = name == 'Radial menu' ? 'GlassRadialMenu' : type;
      final own = text.substring(text.indexOf('\n') + 1).trim();
      final (intro, rest) = name == 'Radial menu'
          ? (
              ['Actions around a held finger. Hold, slide to one and lift.'],
              text,
            )
          : splitIntro(own);
      final summary = intro.first;
      list.writeln(
        '<li><a href="${slug(name)}/" data-nav><strong>${escape(name)}</strong>'
        '<span>${inline(summary)}</span></a></li>',
      );
      componentPages.add(
        Page(
          title: name,
          group: group,
          path: slug(name),
          demo: slug(name),
          type: main,
          description:
              '${plain(summary)} Try $main live in your browser, with code and '
              'every parameter.',
          lead: '<p>${inline(summary)}</p>',
          body:
              '<h2>Installation</h2>\n$install'
              '<h2>Usage</h2>\n${codeBlock(snippet, 'dart')}'
              '${main.startsWith('Glass') ? '<p>${snippet.contains('GlassScope(') ? 'Use this as the <code>GlassScope</code> of the screen.' : 'Glass needs a <code>GlassScope</code> around it.'} '
                        '<a href="getting-started/" data-nav>Getting started</a> '
                        'shows how.</p>\n' : ''}'
              '${[for (final text in intro.skip(1)) '<p>${inline(text)}</p>\n'].join()}'
              '<h2>API reference</h2>\n'
              '${name == 'Radial menu' ? '' : '<h3><code>$main</code></h3>\n'}'
              '${markdown(rest)}',
        ),
      );
    }
  }

  final pages = [
    Page(
      title: 'Overview',
      group: 'Guides',
      heading: 'Material liquid glass for Flutter',
      demo: 'all-together',
      description:
          'Material 3 Expressive liquid glass components for Flutter. '
          'Real-time refraction, chromatic aberration and progressive blur. '
          'Try them live in your browser.',
      lead:
          '<p>Glass that bends, blurs and tints what is behind it. Pieces that '
          'come close melt into one and pinch off again. For Android, iOS, web, '
          'macOS, Windows and Linux.</p>',
      body:
          '<h2>Installation</h2>\n$install'
          '<p>Then follow <a href="getting-started/" data-nav>Getting started'
          '</a>.</p>\n<p>${inline(status)}</p>\n'
          '<h2>Components</h2>\n<ul class="cards">\n$list</ul>\n'
          '<h2>Credits</h2>\n<p>A port of '
          '<a href="https://github.com/Rahkeen/MaterialGlass">MaterialGlass</a> '
          'by Rikin Marfatia, for Jetpack Compose. MIT license.</p>\n'
          '<p>${[for (final name in ported) '<code>$name</code>'].join(', ')} '
          'are additions of this port, built on that glass. Please '
          '<a href="$repository/issues">send problems with them here</a>, not '
          'to Rikin.</p>\n',
    ),
    for (final guide in guides)
      () {
        final sections = documents[guide.file]!;
        final texts = [
          for (final title in guide.sections)
            sections[title] ?? fail('No section "$title" in ${guide.file}.'),
        ];
        return Page(
          title: guide.title,
          group: 'Guides',
          path: slug(guide.title),
          demo: guide.demo,
          description: guide.description,
          body: [
            for (final (i, title) in guide.sections.indexed)
              '${guide.sections.length > 1 ? '<h2>${escape(title)}</h2>\n' : ''}'
                  '${markdown(texts[i], heading: guide.sections.length > 1 ? 3 : 2)}',
          ].join(),
        );
      }(),
    ...componentPages,
  ];

  for (final page in pages) {
    final folder = Directory(
      page.path.isEmpty ? web.path : '${web.path}/${page.path}',
    )..createSync(recursive: true);
    File('${folder.path}/index.html').writeAsStringSync(shell(page, pages));
  }
  File('$out/404.html').writeAsStringSync(
    shell(
      Page(
        title: 'Page not found',
        group: '',
        path: '404',
        description: 'This page is not here.',
        body:
            '<p>This page is not here. Go to the '
            '<a href="./" data-nav>overview</a>.</p>',
      ),
      pages,
    ),
  );
  File('$out/sitemap.xml').writeAsStringSync(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    '${[for (final page in pages) '  <url><loc>$site${page.path.isEmpty ? '' : '${page.path}/'}</loc></url>\n'].join()}'
    '</urlset>\n',
  );
  stdout.writeln('Made ${pages.length} pages in $out.');
}
