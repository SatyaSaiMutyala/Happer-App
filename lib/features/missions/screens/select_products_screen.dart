import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'package:happer_app/features/missions/bindings/missions_binding.dart';
import 'package:happer_app/features/missions/data/models/mission_model.dart';
import 'package:happer_app/features/missions/data/repositories/missions_repository.dart';
import 'package:happer_app/l10n/app_localizations.dart';
import 'package:happer_app/shared/widgets/happer_app_bar.dart';

/// Lets a Creator pick products to tag on a selfie from one of their active
/// Missions. Pops with the chosen [MissionModel], or null if cancelled.
///
/// The "Happer Catalog" tab is a stub for now — browsing the full brand
/// catalog here is a separate, not-yet-built flow.
class SelectProductsScreen extends StatefulWidget {
  const SelectProductsScreen({super.key});

  @override
  State<SelectProductsScreen> createState() => _SelectProductsScreenState();
}

class _SelectProductsScreenState extends State<SelectProductsScreen> {
  late final MissionsRepository _repo;
  int _tabIndex = 0;
  bool _isLoading = true;
  String? _error;
  List<MissionModel> _missions = [];
  int _totalRecords = 0;
  MissionModel? _selected;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<MissionsRepository>()) {
      MissionsBinding().dependencies();
    }
    _repo = Get.find<MissionsRepository>();
    _fetchMissions();
  }

  Future<void> _fetchMissions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await _repo.getActiveMissions();
      if (!mounted) return;
      setState(() {
        _missions = result.missions;
        _totalRecords = result.totalRecords;
        _selected = result.missions.isNotEmpty ? result.missions.first : null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = AppLocalizations.of(context).failedToLoadMissions;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: HapperAppBar(title: l10n.selectProductsTitle),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _buildTabSelector(l10n),
          ),
          Expanded(
            child: _tabIndex == 0
                ? _buildActiveMissionsTab(l10n)
                : _buildHapperCatalogTab(l10n),
          ),
        ],
      ),
    );
  }

  Widget _buildTabSelector(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F1FB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(child: _buildTab(l10n.activeMissionsTab, 0)),
          Expanded(child: _buildTab(l10n.happerCatalogTitle, 1)),
        ],
      ),
    );
  }

  Widget _buildTab(String label, int index) {
    final isActive = _tabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _tabIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Lato',
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: isActive ? const Color(0xFF6C4FD1) : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveMissionsTab(AppLocalizations l10n) {
    if (_isLoading) return _buildShimmerList();
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(onPressed: _fetchMissions, child: Text(l10n.retry)),
            ],
          ),
        ),
      );
    }
    if (_missions.isEmpty) {
      return Center(child: Text(l10n.noActiveMissionsMessage));
    }
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: [
              Text(
                l10n.chooseAMissionLabel,
                style: const TextStyle(
                  fontFamily: 'Lato',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ..._missions.map(_buildMissionCard),
              if (_totalRecords > _missions.length) ...[
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    l10n.viewAllMissionsLabel(_totalRecords),
                    style: const TextStyle(
                      fontFamily: 'Lato',
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6C4FD1),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        _buildContinueButton(l10n),
      ],
    );
  }

  Widget _buildMissionCard(MissionModel mission) {
    final isSelected = _selected?.id == mission.id;
    return GestureDetector(
      onTap: () => setState(() => _selected = mission),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF3F1FB) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF6C4FD1) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF6C4FD1)
                      : Colors.grey.shade400,
                  width: 1.5,
                ),
                color: Colors.white,
              ),
              alignment: Alignment.center,
              child: isSelected
                  ? Container(
                      width: 11,
                      height: 11,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF6C4FD1),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: mission.thumbnailUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: mission.thumbnailUrl,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => _missionThumbPlaceholder(),
                    )
                  : _missionThumbPlaceholder(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mission.brandName.isNotEmpty
                        ? mission.brandName
                        : mission.name,
                    style: const TextStyle(
                      fontFamily: 'Lato',
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  if (mission.subtitle.isNotEmpty ||
                      mission.brandName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        mission.subtitle.isNotEmpty
                            ? mission.subtitle
                            : mission.name,
                        style: TextStyle(
                          fontFamily: 'Lato',
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _missionThumbPlaceholder() => Container(
        width: 52,
        height: 52,
        color: Colors.grey.shade200,
        child: const Icon(Icons.shopping_bag_outlined,
            size: 22, color: Colors.grey),
      );

  Widget _buildContinueButton(AppLocalizations l10n) {
    final canContinue = _selected != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, 16 + MediaQuery.of(context).padding.bottom),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed:
              canContinue ? () => Navigator.of(context).pop(_selected) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black,
            disabledBackgroundColor: Colors.grey.shade300,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: Text(l10n.continueButton),
        ),
      ),
    );
  }

  Widget _buildHapperCatalogTab(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_outlined,
                size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              l10n.comingSoonTitle,
              style: const TextStyle(
                fontFamily: 'Lato',
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.happerCatalogComingSoonMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lato',
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      itemCount: 4,
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 78,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
