import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/database/usage.dart';
import 'package:fl_clash/models/usage_period.dart';
import 'package:fl_clash/providers/usage.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'usage.dart';
import 'usage_summary.dart';

void showUsageDetail(
  BuildContext context, {
  required UsageDimension dimension,
  required String name,
  required String scope,
  required UsageRange range,
  required int from,
  required int to,
}) {
  showNestedSheet<void>(
    context,
    builder: (_) => UsageDetailSheet(
      dimension: dimension,
      name: name,
      scope: scope,
      range: range,
      from: from,
      to: to,
    ),
  );
}

String usageDimensionTitle(BuildContext context, UsageDimension dimension) {
  final l = context.appLocalizations;
  return switch (dimension) {
    UsageDimension.app => l.usageApps,
    UsageDimension.domain => l.usageDomains,
    UsageDimension.host => l.usageHosts,
    UsageDimension.node => l.usageNodes,
  };
}

String _maskDetailDomain(String rawName, {required bool revealed}) {
  if (revealed || rawName.isEmpty) return rawName;
  final parts = rawName.split('.');
  if (parts.length <= 1) {
    return '****';
  }
  final maskedFirst = parts.first.length <= 2
      ? '****'
      : '${parts.first.substring(0, 1)}****';
  return [maskedFirst, ...parts.skip(1)].join('.');
}

class UsageDetailSheet extends ConsumerWidget {
  const UsageDetailSheet({
    super.key,
    required this.dimension,
    required this.name,
    required this.scope,
    required this.range,
    required this.from,
    required this.to,
  });

  final UsageDimension dimension;
  final String name;
  final String scope;
  final UsageRange range;
  final int from;
  final int to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final state = ref.watch(
      usageDetailProvider(dimension, name, range, from, to),
    );
    final detail = state.value;
    final error = detail == null ? state.error : null;
    return DetailSheet(
      title: switch (dimension) {
        UsageDimension.app => l.usageAppDetail,
        UsageDimension.domain || UsageDimension.host => l.usageDomainDetail,
        UsageDimension.node => l.usageNodeDetail,
      },
      child: NullStatusSwitcher(
        isLoading: detail == null && error == null,
        child: error != null
            ? NullStatus(
                label: l.error,
                description: '$error',
                illustration: NullStatusIllustration.error,
              )
            : detail == null
            ? const SizedBox.shrink()
            : Builder(
                builder: (context) {
                  final content = SliverPadding(
                    padding: context.listInsets.page(
                      top: context.contentTopPadding,
                      bottom: 16 + context.bottomInset,
                    ),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: _Head(
                            dimension: dimension,
                            name: name,
                            share: detail.share,
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.only(top: 24),
                          sliver: SliverToBoxAdapter(
                            child: _Card(
                              scope: scope,
                              range: range,
                              from: from,
                              to: to,
                              detail: detail,
                            ),
                          ),
                        ),
                        NextFrame.sliver(
                          child: SliverMainAxisGroup(
                            slivers: [
                              for (final (other, rows) in detail.parts)
                                _part(context, other, rows),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                  return ArrivalCacheExtentBuilder(
                    builder: (cacheExtent) => CustomScrollView(
                      scrollCacheExtent: cacheExtent,
                      slivers: [content],
                    ),
                  );
                },
              ),
      ),
    );
  }
}

Widget _part(
  BuildContext context,
  UsageDimension dimension,
  List<UsageRank> rows,
) {
  final largest = usageLargest(rows);
  return generateSliverSection(
    title: usageDimensionTitle(context, dimension),
    items: rows,
    itemBuilder: (row) => MemoBuilder(
      inputs: [dimension, row, largest],
      builder: (_) =>
          UsageRankRow(dimension: dimension, rank: row, largest: largest),
    ),
  );
}

class _Head extends ConsumerStatefulWidget {
  const _Head({
    required this.dimension,
    required this.name,
    required this.share,
  });

  final UsageDimension dimension;
  final String name;
  final int share;

  @override
  ConsumerState<_Head> createState() => _HeadState();
}

class _HeadState extends ConsumerState<_Head> {
  bool _revealed = false;

  bool get _isDomain =>
      widget.dimension == UsageDimension.domain ||
      widget.dimension == UsageDimension.host;

  @override
  Widget build(BuildContext context) {
    final shown = usageItemName(
      context,
      ref,
      widget.dimension,
      widget.name,
    );
    final canToggle = _isDomain && widget.name.isNotEmpty;
    final titleText = canToggle
        ? _maskDetailDomain(shown, revealed: _revealed)
        : shown;

    return DetailHeader(
      well: widget.dimension == UsageDimension.app
          ? (size) => UsageAppMark(name: widget.name, shown: shown, size: size)
          : null,
      title: canToggle ? '$titleText ${_revealed ? "🙈" : "👁️"}' : titleText,
      subtitle: RecordLabelLine(
        text: widget.dimension == UsageDimension.app && shown != widget.name
            ? widget.name
            : '',
        labels: [
          RecordLabel(
            label: context.appLocalizations.usageShare(widget.share),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.scope,
    required this.range,
    required this.from,
    required this.to,
    required this.detail,
  });

  final String scope;
  final UsageRange range;
  final int from;
  final int to;
  final UsageDetail detail;

  int? get _selected {
    if (from != to) {
      return null;
    }
    for (var index = 0; index < detail.bars.length; index++) {
      if (usageDay(range.dateOfBar(index)) == from) {
        return index;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return UsageCard(
      padding: LargeCardInsets.narrow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          UsageFigures(
            sum: detail.sum,
            caption: scope,
            style: AppTextStyle.title1,
            ringSize: 70,
          ),
          if (detail.bars.isNotEmpty)
            UsageBars(
              range: range,
              bars: detail.bars,
              selected: _selected,
              height: 72,
            ),
          UsageSplit(sum: detail.sum),
        ],
      ),
    );
  }
}
