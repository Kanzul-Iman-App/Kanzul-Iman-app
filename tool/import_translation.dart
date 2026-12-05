// Converts a Kanzul Iman translation from a text file (one verse per line,
// "surah|ayah|text") into assets/translations/kanzul_iman_<lang>.json.
//
//   dart run tool/import_translation.dart --lang en --in kanzul_iman_en.txt \
//       --translator "Imam Ahmad Raza Khan" --source "Publisher, edition"
//
// See assets/translations/README.md.
import 'dart:convert';
import 'dart:io';

import 'package:holy_quran/data/surah_meta.dart';

const _langs = {'en', 'hi'};

void main(List<String> args) {
  final opts = <String, String>{};
  for (var i = 0; i + 1 < args.length; i += 2) {
    if (!args[i].startsWith('--')) _fail('Unexpected argument ${args[i]}');
    opts[args[i].substring(2)] = args[i + 1];
  }
  final lang = opts['lang'];
  final input = opts['in'];
  if (lang == null || !_langs.contains(lang) || input == null) {
    _fail('Usage: dart run tool/import_translation.dart --lang en|hi '
        '--in <file.txt> [--translator <name>] [--source <edition>] '
        '[--out <file.json>]');
  }
  final id = 'kanzul_iman_$lang';
  final out = opts['out'] ?? 'assets/translations/$id.json';

  final verses = <String, String>{};
  final errors = <String>[];
  final lines = File(input).readAsLinesSync(encoding: utf8);
  for (var n = 0; n < lines.length; n++) {
    var line = lines[n].trim();
    if (n == 0 && line.startsWith('﻿')) line = line.substring(1);
    if (line.isEmpty || line.startsWith('#')) continue;
    final m = RegExp(r'^(\d+)\s*[|\t]\s*(\d+)\s*[|\t]\s*(.+)$').firstMatch(line);
    if (m == null) {
      errors.add('line ${n + 1}: expected "surah|ayah|text"');
      continue;
    }
    final s = int.parse(m[1]!), a = int.parse(m[2]!);
    if (s < 1 || s > 114 || a < 1 || a > kSurahs[s - 1].ayahs) {
      errors.add('line ${n + 1}: there is no ayah $s:$a');
      continue;
    }
    final key = '$s:$a';
    if (verses.containsKey(key)) errors.add('line ${n + 1}: $key appears twice');
    verses[key] = m[3]!.trim();
  }

  final missing = <String>[
    for (final s in kSurahs)
      for (var a = 1; a <= s.ayahs; a++)
        if (!verses.containsKey('${s.number}:$a')) '${s.number}:$a'
  ];
  if (errors.isNotEmpty) {
    stderr.writeln(errors.take(50).join('\n'));
    _fail('${errors.length} error(s); nothing written.');
  }

  // Keep the verses in Quran order.
  final ordered = <String, String>{
    for (final s in kSurahs)
      for (var a = 1; a <= s.ayahs; a++)
        if (verses.containsKey('${s.number}:$a'))
          '${s.number}:$a': verses['${s.number}:$a']!
  };
  File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'id': id,
    'language': lang,
    'title': 'Kanzul Iman',
    'translator': opts['translator'] ?? 'Imam Ahmad Raza Khan',
    'source': opts['source'] ?? '',
    'verses': ordered,
  }));
  stdout.writeln('Wrote $out: ${ordered.length} of 6236 verses.');
  if (missing.isNotEmpty) {
    stdout.writeln('Missing ${missing.length} verse(s), e.g. '
        '${missing.take(10).join(', ')}');
  }
}

Never _fail(String msg) {
  stderr.writeln(msg);
  exit(1);
}
