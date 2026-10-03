import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/controllers/eod_controller.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'sheets/eod_bottom_sheet.dart';
import 'widgets/eod_card.dart';
import 'widgets/eod_empty_state.dart';
import 'widgets/eod_skeleton_list.dart';
export 'services/eod_service.dart';
export 'sheets/eod_bottom_sheet.dart';
export 'widgets/eod_card.dart';
export 'widgets/eod_empty_state.dart';
export 'widgets/eod_skeleton_list.dart';

/// Firebase Real-time List View Page
class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  String _employeeId = '';
  bool _isLoadingEmployee = true;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
        _isLoadingEmployee = false;
      });
    }
    if (Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      EodController.instance.syncWithUser(uid);
    }
  }

  Filter? _buildEodFilter(String? currentUserId) {
    if (currentUserId == null) return null;
    if (_employeeId.isNotEmpty && _employeeId != currentUserId) {
      return Filter.or(
        Filter('userId', isEqualTo: currentUserId),
        Filter('uid', isEqualTo: currentUserId),
        Filter('employeeId', isEqualTo: _employeeId),
        Filter('empId', isEqualTo: _employeeId),
        Filter('userId', isEqualTo: _employeeId),
      );
    }
    return Filter.or(
      Filter('userId', isEqualTo: currentUserId),
      Filter('uid', isEqualTo: currentUserId),
    );
  }

  Future<void> _onRefresh() async {
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        final filter = _buildEodFilter(uid);
        if (filter != null) {
          await FirebaseFirestore.instance
              .collection('eod_reports')
              .where(filter)
              .get(const GetOptions(source: Source.serverAndCache));
          EodController.instance.syncWithUser(uid);
        }
      }
    } catch (e) {
      debugPrint('EOD refresh error: $e');
      if (mounted) {
        UIHelpers.showRefreshErrorSnackBar(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 19,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        titleSpacing: Navigator.canPop(context) ? 0 : 18,
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Daily Reports',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            GestureDetector(
              onTap: () {
                showEodBottomSheet(context);
              },
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.orange, AppColors.orange2],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44FF7414),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, color: Colors.white, size: 16),
                    SizedBox(width: 2),
                    Text(
                      'File EOD',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox()
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Divider(
            color: context.appColors.border,
            height: 1.5,
            thickness: 1.5,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          color: AppColors.primary,
          backgroundColor: Theme.of(context).cardColor,
          child: (Firebase.apps.isNotEmpty && currentUserId == null)
              ? LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: const EodEmptyState(
                        title: 'Not Signed In',
                        message: 'Please sign in to view your daily EOD reports',
                      ),
                    ),
                  ),
                )
              : (Firebase.apps.isEmpty)
                  ? ListenableBuilder(
                      listenable: EodController.instance,
                      builder: (context, _) {
                        final reports = EodController.instance.reports;
                        if (reports.isEmpty) {
                          return LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: const EodEmptyState(),
                              ),
                            ),
                          );
                        }
                        return ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
                          itemCount: reports.length,
                          itemBuilder: (context, index) {
                            final reportData = reports[index];
                            final docId = reportData['docId']?.toString() ??
                                'offline_$index';
                            return EodCard(
                              report: reportData,
                              docId: docId,
                              index: index,
                            );
                          },
                        );
                      },
                    )
                  : (_isLoadingEmployee || _buildEodFilter(currentUserId) == null)
                      ? const EodSkeletonList()
                      : StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('eod_reports')
                              .where(_buildEodFilter(currentUserId)!)
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                              return const EodSkeletonList();
                            }

                        if (snapshot.hasError) {
                          return SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height * 0.7,
                              child: Center(
                                child: Text(
                                  'Error loading reports: ${snapshot.error}',
                                  style: TextStyle(
                                    color: context.appColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }

                        final docs = List<QueryDocumentSnapshot>.from(
                          snapshot.data?.docs ?? [],
                        );

                        if (docs.isEmpty) {
                          return LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: const EodEmptyState(),
                              ),
                            ),
                          );
                        }

                        // Sort user reports: newest date first, then newest timestamp
                        docs.sort((a, b) {
                          final dataA = a.data() as Map<String, dynamic>;
                          final dataB = b.data() as Map<String, dynamic>;
                          final dateA = dataA['date']?.toString() ?? '';
                          final dateB = dataB['date']?.toString() ?? '';
                          final cmp = dateB.compareTo(dateA);
                          if (cmp != 0) return cmp;

                          final timeA =
                              (dataA['createdAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              (dataA['updatedAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              0;
                          final timeB =
                              (dataB['createdAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              (dataB['updatedAt'] as Timestamp?)
                                  ?.millisecondsSinceEpoch ??
                              0;
                          return timeB.compareTo(timeA);
                        });

                        return ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final reportData = doc.data() as Map<String, dynamic>;
                            return EodCard(
                              report: reportData,
                              docId: doc.id,
                              index: index,
                            );
                          },
                        );
                      },
                    ),
        ),
      ),
    );
  }
}
