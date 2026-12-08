import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shows PRIVACY_POLICY.md (bundled as an asset), with light formatting.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: FutureBuilder<String>(
        future: rootBundle.loadString('PRIVACY_POLICY.md'),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final widgets = <Widget>[];
          for (final line in snap.data!.split('\n')) {
            if (line.trim().isEmpty) continue;
            if (line.startsWith('# ')) {
              widgets.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(line.substring(2), style: t.headlineSmall)));
            } else if (line.startsWith('## ')) {
              widgets.add(Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 6),
                child: Text(line.substring(3), style: t.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ));
            } else if (line.startsWith('- ')) {
              widgets.add(Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('•  '),
                  Expanded(child: Text(line.substring(2))),
                ]),
              ));
            } else {
              widgets.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(line)));
            }
          }
          return ListView(padding: const EdgeInsets.all(16), children: widgets);
        },
      ),
    );
  }
}
