import 'package:flutter/material.dart';

import '../models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static const _allLabel = 'Semua Perangkat';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final logs = s.filteredLogs;
    final dangerCount = logs.where((l) => l.danger).length;
    final deviceCount = logs.map((l) => l.name).toSet().length;

    // kelompokkan per tanggal
    final children = <Widget>[];
    DateTime? lastDay;
    for (final l in logs) {
      final day = DateTime(l.at.year, l.at.month, l.at.day);
      if (lastDay != day) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 10),
          child: Text(formatDate(day), style: const TextStyle(color: C.textDim, fontSize: 14.5)),
        ));
        lastDay = day;
      }
      children.add(_LogCard(log: l));
    }
    if (logs.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: Text('Tidak ada aktivitas pada filter ini.', style: C.dim)),
      ));
    }

    final categoryItems = [_allLabel, ...DeviceCategory.values.map((c) => c.label)];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('HelmGuard · Halo, ${s.userName}', style: C.dim),
                    const SizedBox(height: 4),
                    const Text('Riwayat', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              HgAvatar(s.userInitials, size: 50),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                const Icon(Icons.history, color: C.blueSoft, size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${logs.length} aktivitas · $dangerCount bahaya',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text('Dalam ${s.period.summary} · $deviceCount perangkat', style: C.dim),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: HgDropdown<String>(
                  icon: Icons.layers_outlined,
                  label: s.filterCategory?.label ?? 'Semua perangkat',
                  items: categoryItems,
                  itemLabel: (e) => e,
                  onSelected: (e) => s.setCategory(
                    e == _allLabel ? null : DeviceCategory.values.firstWhere((c) => c.label == e),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HgDropdown<HistoryPeriod>(
                  icon: Icons.calendar_month_outlined,
                  label: s.period.label,
                  items: HistoryPeriod.values,
                  itemLabel: (p) => p.label,
                  onSelected: s.setPeriod,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: s.setQuery,
            decoration: InputDecoration(
              hintText: 'Cari Nama Perangkat',
              hintStyle: const TextStyle(color: C.textDim),
              suffixIcon: const Icon(Icons.search, color: C.textDim),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.cardBorder)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.cardBorder)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: C.blue)),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log});
  final ActivityLog log;

  @override
  Widget build(BuildContext context) {
    final danger = log.danger;
    final color = danger ? C.red : C.blueSoft;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: danger ? C.redBg : C.navy,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(danger ? Icons.warning_amber_rounded : Icons.verified_user_outlined, color: color, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(log.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(log.place, style: C.dim.copyWith(fontSize: 15), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(log.category.label, style: C.dim.copyWith(fontSize: 14)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatTime(log.at), style: C.dim.copyWith(fontSize: 15)),
              const SizedBox(height: 14),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 5),
                  Text(danger ? 'Bahaya' : 'Aman', style: TextStyle(color: color, fontSize: 14)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
