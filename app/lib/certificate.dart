// Certificates: a finished unit gives a certificate with the pupil's name. It is shown once when earned,
// kept in the profile, and can be shared as a picture (to parents in a messenger, for example).
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'avatars.dart';
import 'cloud.dart' show siteUrl;
import 'course.dart';
import 'i18n.dart';
import 'karen.dart';
import 'save.dart';
import 'theme.dart';

class Cert {
  final Track track;
  final int unit;
  const Cert(this.track, this.unit);
  String get key => '${track.id}:$unit';
  Unit get u => track.units[unit];
}

List<Cert> earnedCerts() => [
      for (final t in tracks)
        for (var i = 0; i < t.units.length; i++)
          if (t.units[i].lessons.isNotEmpty && t.units[i].lessons.every((l) => save.done.contains(l.id))) Cert(t, i),
    ];

/// Certificates earned but not shown yet; they are marked as shown.
List<Cert> takeNewCerts() {
  final fresh = earnedCerts().where((c) => !save.certs.contains(c.key)).toList();
  if (fresh.isNotEmpty) {
    save.certs.addAll(fresh.map((c) => c.key));
    save.store();
  }
  return fresh;
}

String _today() {
  final d = bishkekNow();
  return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class CertificateCard extends StatelessWidget {
  final Cert c;
  const CertificateCard(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    const paper = Color(0xFFFFFBF0), ink = Color(0xFF1F1D2B), gold = Color(0xFFD9A21B);
    final name = save.name.isEmpty ? tr('Ученик') : save.name;
    return SizedBox(
      width: 360,
      height: 500,
      child: Container(
        decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.p, width: 8)),
        padding: const EdgeInsets.all(8),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: gold, width: 2.5)),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var k = 0; k < 5; k++) Icon(Icons.star_rounded, color: gold, size: k == 2 ? 30 : 20),
            ]),
            const SizedBox(height: 4),
            Text(tr('ГРАМОТА'), style: tx(38, w: FontWeight.w900, color: C.pd, ls: 4)),
            const SizedBox(height: 6),
            Text(tr('награждается'), style: tx(16, w: FontWeight.w700, color: const Color(0xFF77738A))),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              AvatarPic(save.avatar, size: 46, acc: save.acc),
              const SizedBox(width: 10),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: tx(30, w: FontWeight.w900, color: ink)))),
            ]),
            const SizedBox(height: 12),
            Text(tr('за прохождение раздела'), style: tx(15, w: FontWeight.w700, color: const Color(0xFF77738A))),
            const SizedBox(height: 4),
            Text('«${c.u.title}»', textAlign: TextAlign.center, style: tx(22, w: FontWeight.w900, color: ink, h: 1.15)),
            Text(c.track.title, style: tx(15, w: FontWeight.w800, color: C.p)),
            const Spacer(),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Karen(size: 78, mood: Mood.cheer),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_today(), style: tx(14, w: FontWeight.w800, color: ink)),
                  Text(tr('Учитель: сова Карэн'), style: tx(13, w: FontWeight.w700, color: const Color(0xFF77738A))),
                  const SizedBox(height: 4),
                  Text('Mental Math', style: tx(16, w: FontWeight.w900, color: C.p)),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class CertificateScreen extends StatefulWidget {
  final Cert c;
  final bool fresh; // just earned: Karen congratulates
  const CertificateScreen(this.c, {super.key, this.fresh = false});
  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  final shot = GlobalKey();
  bool busy = false;

  Future<void> share() async {
    setState(() => busy = true);
    try {
      final b = shot.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png!.buffer.asUint8List(), mimeType: 'image/png', name: 'gramota.png')],
        fileNameOverrides: ['gramota.png'],
        text: tr('Моя грамота в Mental Math: {url}', {'url': siteUrl}),
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Не получилось отправить. Сделай снимок экрана.'), style: tx(16, w: FontWeight.w800, color: Colors.white)), backgroundColor: C.snack, behavior: SnackBarBehavior.floating));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Align(alignment: Alignment.centerLeft, child: IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: C.mut, size: 30))),
              if (widget.fresh) Text(tr('Раздел пройден! Вот твоя грамота'), textAlign: TextAlign.center, style: tx(22, w: FontWeight.w900, color: C.p)),
              const SizedBox(height: 10),
              Expanded(child: FittedBox(child: RepaintBoundary(key: shot, child: CertificateCard(widget.c)))),
              const SizedBox(height: 14),
              BigButton(busy ? tr('Минутку…') : tr('Отправить грамоту'), onTap: busy ? null : share),
              const SizedBox(height: 6),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('ГОТОВО'), style: tx(16, w: FontWeight.w900, color: C.p))),
            ]),
          ),
        ),
      );
}

/// Shows the certificates just earned, one after another.
Future<void> showNewCerts(BuildContext context) async {
  for (final c in takeNewCerts()) {
    if (!context.mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => CertificateScreen(c, fresh: true)));
  }
}
