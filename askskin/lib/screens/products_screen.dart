import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/skincare_catalog.dart';
import '../models/skin_analysis.dart';
import '../services/recommendation.dart';
import '../theme.dart';
import '../widgets/common.dart';

const kProductDisclaimer =
    '광고·제휴가 아닌 성분 기준 추천이에요. 가격·재고·전성분은 판매처에서 확인하고, 새 제품은 귀 뒤나 턱선에 먼저 테스트해 보세요.';

Future<void> openShopLink(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('링크를 열 수 없어요. 브라우저가 설치되어 있는지 확인해 주세요.')),
    );
  }
}

/// 진단 결과에 맞춘 성분 · 제품 추천
class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key, required this.analysis});
  final SkinAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final rec = recommendFor(analysis);
    final byCat = <ProductCategory, List<ProductPick>>{};
    for (final p in rec.products) {
      byCat.putIfAbsent(p.product.category, () => []).add(p);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: const AskSkinTopBar(title: '맞춤 제품 추천', dark: true),
      body: LeafBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 64, 20, 28),
            children: [
              _StateCard(analysis: analysis, notes: rec.notes),
              const SizedBox(height: 14),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Title('🧪 지금 필요한 성분'),
                    const SizedBox(height: 4),
                    const Text(
                      '눌러서 효과와 주의점을 확인해 보세요.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final p in rec.ingredients.take(6))
                      _IngredientTile(pick: p),
                  ],
                ),
              ),
              if (rec.avoid.isNotEmpty) ...[
                const SizedBox(height: 14),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Title('⚠️ 지금은 조심할 성분'),
                      const SizedBox(height: 8),
                      for (final i in rec.avoid)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${i.name}  ',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextSpan(
                                  text: i.caution,
                                  style: const TextStyle(
                                    color: AppColors.inkSoft,
                                  ),
                                ),
                              ],
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 10),
                child: Text(
                  '🛍 추천 제품',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final e in byCat.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
                  child: Text(
                    e.key.label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                for (final p in e.value) ...[
                  _ProductCard(pick: p),
                  const SizedBox(height: 10),
                ],
              ],
              const SizedBox(height: 12),
              const DisclaimerText(text: kProductDisclaimer, light: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
  );
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.analysis, required this.notes});
  final SkinAnalysis analysis;
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final counts = a.countsByType.entries
        .map((e) => '${e.key.replaceAll(' 여드름', '')} ${e.value}')
        .join(' · ');
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Title('이번 진단 기준'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (a.skinType.isNotEmpty) _Tag(a.skinType),
              _Tag('붉은기 ${a.redness}'),
              _Tag(a.troubles.isEmpty ? '트러블 없음' : '트러블 ${a.troubles.length}개'),
            ],
          ),
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              counts,
              style: const TextStyle(fontSize: 13, color: AppColors.inkSoft),
            ),
          ],
          for (final n in notes) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warn.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.warn.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.local_hospital_outlined,
                    color: AppColors.warn,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      n,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color ?? AppColors.chip,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.line),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
  );
}

/// 성분 한 줄 — 누르면 효과·주의점·성분으로 찾기 펼침
class _IngredientTile extends StatefulWidget {
  const _IngredientTile({required this.pick});
  final IngredientPick pick;
  @override
  State<_IngredientTile> createState() => _IngredientTileState();
}

class _IngredientTileState extends State<_IngredientTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final i = widget.pick.ingredient;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _open = !_open),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        i.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (widget.pick.reasons.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          widget.pick.reasons.join(' · '),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.leaf,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  color: AppColors.inkSoft,
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.alias,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  i.effect,
                  style: const TextStyle(fontSize: 13.5, height: 1.45),
                ),
                const SizedBox(height: 6),
                Text(
                  '주의: ${i.caution}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.inkSoft,
                  ),
                ),
                if (i.searchKeyword.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => openShopLink(
                      context,
                      oliveYoungSearch(i.searchKeyword),
                    ),
                    icon: const Icon(Icons.search_rounded, size: 18),
                    label: Text('올리브영에서 "${i.searchKeyword}" 찾기'),
                  ),
                ],
              ],
            ),
          ),
        const Divider(height: 1, color: AppColors.line),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.pick});
  final ProductPick pick;

  @override
  Widget build(BuildContext context) {
    final p = pick.product;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            p.brand,
            style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 2),
          Text(
            p.name,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(p.point, style: const TextStyle(fontSize: 13, height: 1.4)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in pick.matched)
                _Tag(
                  '✓ ${i.name}',
                  color: AppColors.leaf.withValues(alpha: 0.1),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  key: ValueKey('oy_${p.id}'),
                  onPressed: () =>
                      openShopLink(context, oliveYoungSearch(p.fullName)),
                  child: const Text('올리브영'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      openShopLink(context, googleShoppingSearch(p.fullName)),
                  child: const Text('구글 쇼핑'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
