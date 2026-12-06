import 'package:flutter/material.dart';

const kAppVersion = '1.0.0';

/// About dialog with credits; "View licenses" lists the font licence too.
void showAbout(BuildContext context) {
  showAboutDialog(
    context: context,
    applicationName: 'Holy Quran',
    applicationVersion: 'Version $kAppVersion',
    applicationIcon: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.asset('assets/images/logo.png', width: 52, height: 52),
    ),
    applicationLegalese: 'Read the Holy Quran in the Indo-Pak Mushaf style.',
    children: const [
      SizedBox(height: 18),
      _Credit('Quran text', 'Indo-Pak script, from quran8vs/IndoPak.'),
      _Credit('Font',
          'DigitalKhatt IndoPak. © 2024 Amine Anane, © 2024 Tarteel Inc. SIL Open Font License 1.1.'),
      _Credit('Recitation',
          'Audio from everyayah.com. Needs an internet connection.'),
      _Credit('Prayer times',
          'Calculated on the device with the Adhan library (MIT licence). City list from GeoNames (geonames.org), CC BY 4.0.'),
    ],
  );
}

class _Credit extends StatelessWidget {
  final String title;
  final String text;
  const _Credit(this.title, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text.rich(TextSpan(children: [
          TextSpan(
              text: '$title: ',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          TextSpan(text: text),
        ])),
      );
}
