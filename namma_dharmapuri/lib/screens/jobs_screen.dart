import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models.dart';
import '../widgets.dart';

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});
  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  String? _area;

  @override
  Widget build(BuildContext context) {
    final repo = RepoScope.of(context);
    final jobs =
        repo.jobs.where((j) => _area == null || j.taluk == _area).toList();
    final counts = <String, int>{};
    for (final j in repo.jobs) {
      if (j.taluk != null) counts[j.taluk!] = (counts[j.taluk!] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Local jobs')),
      body: Column(
        children: [
          if (repo.jobs.isNotEmpty)
            AreaChips(
                selected: _area,
                counts: counts,
                onSelected: (a) => setState(() => _area = a)),
          Expanded(
            child: RefreshIndicator(
              onRefresh: repo.refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (jobs.isEmpty)
                    EmptyState(
                      icon: Icons.work_off_outlined,
                      text: repo.loading
                          ? 'Loading…'
                          : 'No job openings right now.\nLocal businesses post jobs on mydharmapuri.com – check back soon.',
                      action: OutlinedButton.icon(
                        onPressed: () =>
                            openWeb(context, '${AppConfig.website}/jobs'),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Post a job on the website'),
                      ),
                    ),
                  for (final j in jobs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: JobTile(job: j),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class JobTile extends StatelessWidget {
  final Job job;
  const JobTile({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = [job.jobType, job.taluk].whereType<String>().join(' · ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => JobDetailScreen(job: job))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.work_rounded,
                    color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    if (job.businessName != null) Text(job.businessName!),
                    if (meta.isNotEmpty)
                      Text(meta,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (job.salary != null)
                Text('₹${job.salary}',
                    style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class JobDetailScreen extends StatelessWidget {
  final Job job;
  const JobDetailScreen({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repo = RepoScope.of(context);
    final place = repo.placeById(job.placeId);

    Widget row(IconData icon, String label, String value) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: theme.colorScheme.primary),
          title: Text(label, style: theme.textTheme.labelMedium),
          subtitle: Text(value, style: theme.textTheme.bodyLarge),
        );

    return Scaffold(
      appBar: AppBar(actions: [
        IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => shareJob(job)),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Text(job.title,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800)),
          if (job.businessName != null)
            Text(job.businessName!, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          if (job.salary != null) row(Icons.payments_rounded, 'Salary', '₹${job.salary} / month'),
          if (job.jobType != null) row(Icons.schedule_rounded, 'Job type', job.jobType!),
          if (job.openings != null) row(Icons.group_rounded, 'Openings', '${job.openings}'),
          if (job.address != null || job.taluk != null)
            row(Icons.location_on_rounded, 'Location', job.address ?? job.taluk!),
          if (job.expiresOn != null) row(Icons.event_rounded, 'Apply before', job.expiresOn!),
          if (job.description != null) ...[
            const SizedBox(height: 8),
            Text('Description', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            SelectableText(job.description!, style: theme.textTheme.bodyLarge),
          ],
          const SizedBox(height: 20),
          if (job.phone != null)
            FilledButton.icon(
              onPressed: () => callNumber(context, job.phone!),
              icon: const Icon(Icons.call_rounded),
              label: const Text('Call employer'),
            ),
          if (place != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => openPlace(context, place),
              icon: const Icon(Icons.storefront_rounded),
              label: Text('View ${place.name}'),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Jobs are posted by local businesses. Never pay any fee to apply for a job.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
        ],
      ),
    );
  }
}
