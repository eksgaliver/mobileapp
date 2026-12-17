import 'dart:ui' show Offset, Size;

import 'structure.dart';

/// Tata letak bagan jabatan; logikanya sama dengan `lib/org-chart` di web:
/// hanya jabatan yang ditempatkan yang digambar, daun mengambil slot berikut,
/// atasan di tengah anaknya, dan titik `chartX/chartY` mengalahkan auto layout.
class OrgChartLayout {
  OrgChartLayout._({
    required this.placed,
    required this.library,
    required this.roots,
    required this.childrenOf,
    required this.nodes,
    required this.surface,
    required this.usingLibraryFallback,
  });

  static const double cardWidth = 236;
  static const double cardHeight = 168;
  static const double slot = 288;
  static const double row = 238;
  static const double pad = 20;

  final List<StructurePosition> placed;
  final List<StructurePosition> library;
  final List<StructurePosition> roots;
  final Map<String, List<StructurePosition>> childrenOf;
  final Map<String, Offset> nodes;
  final Size surface;

  /// True bila belum ada posisi ditempatkan dan semua jabatan dipakai agar
  /// layar tidak kosong (web menampilkan kanvas kosong).
  final bool usingLibraryFallback;

  factory OrgChartLayout.build(List<StructurePosition> all) {
    List<StructurePosition> placed = all
        .where((StructurePosition position) => position.chartPlaced)
        .toList();
    final bool fallback = placed.isEmpty && all.isNotEmpty;
    if (fallback) placed = List<StructurePosition>.of(all);

    final Map<String, StructurePosition> byId = <String, StructurePosition>{
      for (final StructurePosition position in placed) position.id: position,
    };
    final Map<String, List<StructurePosition>> childrenOf =
        <String, List<StructurePosition>>{};
    final List<StructurePosition> roots = <StructurePosition>[];
    for (final StructurePosition position in placed) {
      final String? parentId = position.parentId;
      if (parentId == null ||
          parentId == position.id ||
          !byId.containsKey(parentId)) {
        roots.add(position);
        continue;
      }
      childrenOf
          .putIfAbsent(parentId, () => <StructurePosition>[])
          .add(position);
    }
    int byName(StructurePosition a, StructurePosition b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    roots.sort(byName);
    for (final List<StructurePosition> list in childrenOf.values) {
      list.sort(byName);
    }

    final Map<String, Offset> auto = <String, Offset>{};
    int cursor = 0;
    double place(StructurePosition position, int depth, Set<String> ancestors) {
      final Set<String> next = <String>{...ancestors, position.id};
      final List<StructurePosition> children =
          (childrenOf[position.id] ?? const <StructurePosition>[])
              .where((StructurePosition child) => !next.contains(child.id))
              .toList();
      double center;
      if (children.isEmpty) {
        center = cursor * slot + slot / 2;
        cursor += 1;
      } else {
        final List<double> centers = children
            .map((StructurePosition child) => place(child, depth + 1, next))
            .toList();
        center = (centers.first + centers.last) / 2;
      }
      auto[position.id] = Offset(center - cardWidth / 2, pad + depth * row);
      return center;
    }

    for (final StructurePosition root in roots) {
      place(root, 0, <String>{});
    }

    final Map<String, Offset> nodes = <String, Offset>{};
    double maxX = 0;
    double maxY = 0;
    for (final StructurePosition position in placed) {
      final Offset base = auto[position.id] ?? const Offset(pad, pad);
      final Offset point = position.chartX != null && position.chartY != null
          ? Offset(position.chartX!, position.chartY!)
          : base;
      nodes[position.id] = point;
      if (point.dx + cardWidth > maxX) maxX = point.dx + cardWidth;
      if (point.dy + cardHeight > maxY) maxY = point.dy + cardHeight;
    }

    return OrgChartLayout._(
      placed: placed,
      library:
          all
              .where((StructurePosition position) => !placed.contains(position))
              .toList()
            ..sort((StructurePosition a, StructurePosition b) {
              final int department = (a.department ?? '').compareTo(
                b.department ?? '',
              );
              return department != 0 ? department : byName(a, b);
            }),
      roots: roots,
      childrenOf: childrenOf,
      nodes: nodes,
      surface: Size(
        maxX + 48 < 640 ? 640 : maxX + 48,
        maxY + 48 < 420 ? 420 : maxY + 48,
      ),
      usingLibraryFallback: fallback,
    );
  }

  /// Pasangan kartu yang harus dihubungkan garis pelaporan.
  List<StructureLink> reportLinks() {
    final Set<String> ids = placed
        .map((StructurePosition position) => position.id)
        .toSet();
    return placed
        .where(
          (StructurePosition position) =>
              position.parentId != null && ids.contains(position.parentId),
        )
        .map(
          (StructurePosition position) => StructureLink(
            id: 'report-${position.id}',
            positionId: position.parentId!,
            targetId: position.id,
            kind: 'report',
          ),
        )
        .toList();
  }
}
