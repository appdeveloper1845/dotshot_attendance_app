import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/leave_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';

/// Data model for card-style leave type option
class LeaveTypeOption {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isEmployeeRequestable;

  const LeaveTypeOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.isEmployeeRequestable = true,
  });
}

/// Professional popup dialog for employee leave requests, styled to match the
/// Admin Panel's Declare Admin Leave dialog with card-style selection,
/// multi-date picker, employee designation badge, and validation.
class EmployeeLeaveDialog extends StatefulWidget {
  final String employeeId;
  final String? initialDate; // YYYY-MM-DD
  final VoidCallback? onSubmitted;

  const EmployeeLeaveDialog({
    super.key,
    required this.employeeId,
    this.initialDate,
    this.onSubmitted,
  });

  static Future<bool?> show(
    BuildContext context, {
    required String employeeId,
    String? initialDate,
    VoidCallback? onSubmitted,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => EmployeeLeaveDialog(
        employeeId: employeeId,
        initialDate: initialDate,
        onSubmitted: onSubmitted,
      ),
    );
  }

  @override
  State<EmployeeLeaveDialog> createState() => _EmployeeLeaveDialogState();
}

class _EmployeeLeaveDialogState extends State<EmployeeLeaveDialog> {
  static const int _maxReasonLength = 300;

  // Leave types consistent with Admin Panel palette & data models
  static const List<LeaveTypeOption> _leaveTypeOptions = [
    LeaveTypeOption(
      id: 'Casual Leave',
      title: 'Casual Leave',
      subtitle: 'Planned personal time off or vacation',
      icon: Icons.event_available_rounded,
      color: Color(0xFF10B981), // Emerald
    ),
    LeaveTypeOption(
      id: 'Sick Leave',
      title: 'Sick Leave',
      subtitle: 'Medical care, recovery, or medical appointments',
      icon: Icons.healing_rounded,
      color: Color(0xFF3B82F6), // Blue
    ),
    LeaveTypeOption(
      id: 'Emergency Leave',
      title: 'Emergency Leave',
      subtitle: 'Urgent unplanned personal or family circumstances',
      icon: Icons.warning_amber_rounded,
      color: Color(0xFFF97316), // Orange
    ),
    LeaveTypeOption(
      id: 'Office Leave',
      title: 'Office Leave',
      subtitle: 'Official duty, off-site client meetings, or field visits',
      icon: Icons.business_outlined,
      color: Color(0xFF06B6D4), // Cyan
    ),
    LeaveTypeOption(
      id: 'Custom Leave',
      title: 'Custom Leave',
      subtitle: 'Special circumstances, study, or compensatory leave',
      icon: Icons.star_outline_rounded,
      color: Color(0xFFA855F7), // Purple
    ),
  ];

  late String _selectedLeaveType;
  final List<String> _selectedDates = [];
  final TextEditingController _reasonController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _isSubmitting = false;
  String? _errorMessage;
  String _employeeName = 'Employee';
  String _designation = 'Team Member';
  bool _isLoadingUserData = true;

  @override
  void initState() {
    super.initState();
    _selectedLeaveType = _leaveTypeOptions.first.id;

    if (widget.initialDate != null && widget.initialDate!.trim().isNotEmpty) {
      _selectedDates.add(widget.initialDate!.trim());
    }

    _loadEmployeeData();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployeeData() async {
    try {
      final name = await AttendanceService.instance.resolveCurrentEmployeeName();
      final desig = await AttendanceService.instance.resolveCurrentEmployeeDesignation();
      if (mounted) {
        setState(() {
          _employeeName = name;
          _designation = desig;
          _isLoadingUserData = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingUserData = false);
      }
    }
  }

  String _formatDateDisplay(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return dateKey;
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final mIndex = int.tryParse(parts[1]) ?? 0;
    final monthName = (mIndex >= 1 && mIndex <= 12) ? months[mIndex] : parts[1];
    return '${parts[2]} $monthName ${parts[0]}';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialDate = _selectedDates.isNotEmpty
        ? (DateTime.tryParse(_selectedDates.last) ?? today)
        : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(today) ? today : initialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      helpText: 'SELECT LEAVE DATE',
      confirmText: 'ADD DATE',
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: isDark ? Brightness.dark : Brightness.light,
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: isDark ? AppColors.card : Colors.white,
              onSurface: isDark ? AppColors.white : const Color(0xFF1E293B),
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null) {
      final formatted =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';

      if (_selectedDates.contains(formatted)) {
        setState(() {
          _errorMessage = '$formatted is already selected.';
        });
        return;
      }

      setState(() {
        _selectedDates.add(formatted);
        _selectedDates.sort();
        _errorMessage = null;
      });
    }
  }

  void _removeDate(String date) {
    setState(() {
      _selectedDates.remove(date);
      if (_selectedDates.isEmpty) {
        _errorMessage = 'Please select at least one leave date.';
      }
    });
  }

  Future<void> _handleSubmit() async {
    setState(() => _errorMessage = null);

    if (_selectedDates.isEmpty) {
      setState(() => _errorMessage = 'Please select at least one date for your leave request.');
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _errorMessage = 'Please enter a reason or message for your leave request.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final leaveController = Get.isRegistered<LeaveController>()
          ? Get.find<LeaveController>()
          : Get.put<LeaveController>(LeaveController());
      final result = await leaveController.submitMultiDateLeave(
        employeeId: widget.employeeId,
        selectedDates: _selectedDates,
        leaveType: _selectedLeaveType,
        reason: reason,
        designation: _designation,
      );

      if (!mounted) return;

      if (result.success) {
        Navigator.of(context).pop(true);
        widget.onSubmitted?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    result.message,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            margin: const EdgeInsets.all(16),
          ),
        );
      } else if (result.message != 'Session changed.') {
        setState(() {
          _isSubmitting = false;
          _errorMessage = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Failed to submit leave request: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: appColors.card,
      elevation: 24,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: appColors.borderLight.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 540,
          maxHeight: 720,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              _buildHeader(appColors, isDark),

              // Scrollable Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Employee Info & Designation Badge Card
                        _buildEmployeeInfoCard(appColors, isDark),
                        const SizedBox(height: 18),

                        // Leave Type Selection Header
                        _buildSectionTitle(
                          appColors,
                          'Leave Type',
                          icon: Icons.category_rounded,
                        ),
                        const SizedBox(height: 10),

                        // Card-Style Selection Grid/List
                        _buildLeaveTypeGrid(appColors, isDark),
                        const SizedBox(height: 18),

                        // Applicable Dates Section
                        _buildDatesSection(appColors, isDark),
                        const SizedBox(height: 18),

                        // Reason / Message Section
                        _buildReasonSection(appColors, isDark),

                        // Error Banner
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 14),
                          _buildErrorBanner(appColors),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Actions Divider & Buttons
              _buildBottomActions(appColors, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(dynamic appColors, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: appColors.card2,
        border: Border(
          bottom: BorderSide(
            color: appColors.borderLight.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.event_note_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Apply for Leave',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: appColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Submit leave request for admin review and approval',
                  style: TextStyle(
                    fontSize: 12,
                    color: appColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close_rounded,
              color: appColors.textMuted,
              size: 20,
            ),
            splashRadius: 20,
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeInfoCard(dynamic appColors, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: appColors.inputFillSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: appColors.borderLight.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary.withValues(alpha: 0.15),
            child: Text(
              _employeeName.isNotEmpty ? _employeeName[0].toUpperCase() : 'E',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _employeeName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: appColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: appColors.borderLight.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        widget.employeeId,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: appColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.work_outline_rounded,
                      size: 12,
                      color: appColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _isLoadingUserData ? 'Loading position...' : _designation,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(
    dynamic appColors,
    String title, {
    required IconData icon,
    Widget? trailing,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: appColors.textPrimary,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
        ?trailing,
      ],
    );
  }

  Widget _buildLeaveTypeGrid(dynamic appColors, bool isDark) {
    return Column(
      children: _leaveTypeOptions.map((opt) {
        final isSelected = _selectedLeaveType == opt.id;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () {
              setState(() {
                _selectedLeaveType = opt.id;
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? opt.color.withValues(alpha: isDark ? 0.15 : 0.08)
                    : (appColors.card2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? opt.color
                      : appColors.borderLight.withValues(alpha: 0.4),
                  width: isSelected ? 1.5 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: opt.color.withValues(alpha: 0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: opt.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      opt.icon,
                      color: opt.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opt.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected ? opt.color : appColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          opt.subtitle,
                          style: TextStyle(
                            fontSize: 11,
                            color: appColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? opt.color : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? opt.color : appColors.textMuted.withValues(alpha: 0.4),
                        width: 2,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDatesSection(dynamic appColors, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          appColors,
          'Applicable Dates',
          icon: Icons.calendar_month_rounded,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _selectedDates.isNotEmpty
                  ? AppColors.primary.withValues(alpha: 0.15)
                  : appColors.borderLight.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${_selectedDates.length} ${_selectedDates.length == 1 ? "day" : "days"}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _selectedDates.isNotEmpty ? AppColors.primary : appColors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Add Date Button
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text(
            'Add Date',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary, width: 1.2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
        const SizedBox(height: 10),

        // Date Chips
        if (_selectedDates.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: appColors.card2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: appColors.borderLight.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: appColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No dates selected. Click "Add Date" to select one or multiple days.',
                    style: TextStyle(
                      fontSize: 12,
                      color: appColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _selectedDates.map((date) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.event_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _formatDateDisplay(date),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: appColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => _removeDate(date),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: appColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildReasonSection(dynamic appColors, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionTitle(
              appColors,
              'Reason / Message',
              icon: Icons.chat_bubble_outline_rounded,
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _reasonController,
              builder: (context, value, child) {
                final length = value.text.length;
                final isNearLimit = length > _maxReasonLength * 0.9;
                return Text(
                  '$length / $_maxReasonLength',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isNearLimit ? AppColors.error : appColors.textMuted,
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _reasonController,
          maxLines: 4,
          maxLength: _maxReasonLength,
          buildCounter: (
            context, {
            required currentLength,
            required isFocused,
            maxLength,
          }) =>
              null, // Custom counter above
          style: TextStyle(
            fontSize: 13,
            color: appColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: 'Please state the specific reason for requesting leave...',
            hintStyle: TextStyle(
              fontSize: 12,
              color: appColors.textMuted.withValues(alpha: 0.6),
            ),
            filled: true,
            fillColor: appColors.card2,
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: appColors.borderLight.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: appColors.borderLight.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.error,
                width: 1.5,
              ),
            ),
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Reason / message is required.';
            }
            if (val.trim().length < 5) {
              return 'Please enter at least 5 characters.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildErrorBanner(dynamic appColors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(dynamic appColors, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: appColors.card2,
        border: Border(
          top: BorderSide(
            color: appColors.borderLight.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: appColors.textMuted,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text(
              'Cancel',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _handleSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.send_rounded, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Submit Leave Request',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
