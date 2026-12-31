import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/services/attendance_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../controllers/leave_controller.dart';
import '../models/day_attendance_info.dart';

class EditLeaveBottomSheet extends StatefulWidget {
  final LeaveRequest leave;
  final String employeeId;
  final List<String> leaveTypes;
  final String Function(String) formatDateKey;

  const EditLeaveBottomSheet({
    super.key,
    required this.leave,
    required this.employeeId,
    required this.leaveTypes,
    required this.formatDateKey,
  });

  static Future<void> show(
    BuildContext context, {
    required LeaveRequest leave,
    required String employeeId,
    required List<String> leaveTypes,
    required String Function(String) formatDateKey,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (modalContext) {
        return EditLeaveBottomSheet(
          leave: leave,
          employeeId: employeeId,
          leaveTypes: leaveTypes,
          formatDateKey: formatDateKey,
        );
      },
    );
  }

  @override
  State<EditLeaveBottomSheet> createState() => _EditLeaveBottomSheetState();
}

class _EditLeaveBottomSheetState extends State<EditLeaveBottomSheet> {
  late TextEditingController _reasonController;
  late String _selectedLeaveType;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(text: widget.leave.reason);
    _selectedLeaveType = widget.leave.leaveType;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final appColors = Theme.of(context).extension<AppThemeColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppThemeColors.dark
            : AppThemeColors.light);

    if (widget.leave.isFinalized) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cannot edit request: already ${widget.leave.status} by Admin.',
            ),
            backgroundColor: appColors.red,
          ),
        );
        Navigator.pop(context);
      }
      return;
    }

    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      return;
    }

    setState(() => _isSaving = true);

    final leaveController = Get.isRegistered<LeaveController>()
        ? Get.find<LeaveController>()
        : Get.put<LeaveController>(LeaveController());
    final currentUid = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;

    final result = await leaveController.updateLeave(
      leave: widget.leave,
      employeeId: widget.employeeId,
      leaveType: _selectedLeaveType,
      reason: reason,
      currentUserUid: currentUid,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.pop(context);
      if (result.success) {
        final formattedLeaveDate = CalendarAttendanceUtils.formatFullDateString(
          widget.leave.date,
        );
        NotificationService.instance.showLeaveRequestUpdatedNotification(
          formattedDate: formattedLeaveDate,
          leaveId: widget.leave.id,
          leaveType: _selectedLeaveType,
          employeeId: widget.employeeId,
        );
      } else if (result.message != 'Session changed.') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: appColors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + keyboardPadding),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : appColors.borderLight,
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: appColors.textMuted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Header Row: Title and Date Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: appColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.edit_note_rounded,
                        color: appColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Edit Leave Request',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(
                      0xFFA855F7,
                    ).withValues(alpha: isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    widget.formatDateKey(widget.leave.date),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFA855F7),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.leave.isFinalized) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: (widget.leave.isApproved ? appColors.green : appColors.red)
                      .withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (widget.leave.isApproved ? appColors.green : appColors.red)
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      widget.leave.isApproved
                          ? Icons.check_circle_outline_rounded
                          : Icons.cancel_outlined,
                      size: 16,
                      color: widget.leave.isApproved ? appColors.green : appColors.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This request has been finalized (${widget.leave.status}) and is read-only. Edits are disabled.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: widget.leave.isApproved ? appColors.green : appColors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Leave Type
            Text(
              'Leave Type',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: (widget.leaveTypes.contains(widget.leave.leaveType)
                      ? widget.leaveTypes
                      : [...widget.leaveTypes, widget.leave.leaveType])
                  .map((type) {
                final isSelected = _selectedLeaveType == type;
                return ChoiceChip(
                  label: Text(type),
                  selected: isSelected,
                  onSelected: widget.leave.isFinalized
                      ? null
                      : (selected) {
                          if (selected) {
                            setState(() => _selectedLeaveType = type);
                          }
                        },
                  selectedColor: appColors.primary.withValues(alpha: 0.18),
                  backgroundColor: isDark
                      ? const Color(0xFF1B2333)
                      : appColors.card2,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? appColors.primary
                        : appColors.textSecondary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isSelected
                          ? appColors.primary
                          : (isDark
                                ? Colors.transparent
                                : appColors.borderLight),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Message TextField
            Text(
              'Leave Reason / Message',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reasonController,
              readOnly: widget.leave.isFinalized,
              enabled: !widget.leave.isFinalized,
              maxLines: 4,
              style: TextStyle(color: appColors.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Enter your leave message or reason here...',
                hintStyle: TextStyle(color: appColors.textMuted, fontSize: 13),
                filled: true,
                fillColor: appColors.inputFill,
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : appColors.borderLight,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: appColors.primary, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Buttons: Cancel and Save Changes
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appColors.textSecondary,
                      side: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : appColors.borderLight,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: widget.leave.isFinalized || _isSaving
                        ? null
                        : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: appColors.primary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                      disabledForegroundColor: appColors.textMuted,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            widget.leave.isFinalized
                                ? Icons.lock_outline_rounded
                                : Icons.save_outlined,
                            size: 18,
                          ),
                    label: Text(
                      _isSaving
                          ? 'Saving...'
                          : (widget.leave.isFinalized
                              ? 'Read Only'
                              : 'Save Changes'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
