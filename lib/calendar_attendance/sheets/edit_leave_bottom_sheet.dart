import 'package:flutter/material.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';

class EditLeaveBottomSheet extends StatefulWidget {
  final LeaveRequest leave;
  final String employeeId;
  final List<String> leaveTypes;
  final List<String> quickMessages;
  final String Function(String) formatDateKey;

  const EditLeaveBottomSheet({
    super.key,
    required this.leave,
    required this.employeeId,
    required this.leaveTypes,
    required this.quickMessages,
    required this.formatDateKey,
  });

  static Future<void> show(
    BuildContext context, {
    required LeaveRequest leave,
    required String employeeId,
    required List<String> leaveTypes,
    required List<String> quickMessages,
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
          quickMessages: quickMessages,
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
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Leave message / reason cannot be empty.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final result = await AttendanceService.instance.updateLeaveRequest(
      requestId: widget.leave.id,
      employeeId: widget.employeeId,
      date: widget.leave.date,
      leaveType: _selectedLeaveType,
      reason: reason,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor:
              result.success ? const Color(0xFF10B981) : Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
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
                      child: Icon(Icons.edit_note_rounded,
                          color: appColors.primary, size: 20),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA855F7)
                        .withValues(alpha: isDark ? 0.18 : 0.10),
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
              children: widget.leaveTypes.map((type) {
                final isSelected = _selectedLeaveType == type;
                return ChoiceChip(
                  label: Text(type),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedLeaveType = type);
                    }
                  },
                  selectedColor: appColors.primary.withValues(alpha: 0.18),
                  backgroundColor:
                      isDark ? const Color(0xFF1B2333) : appColors.card2,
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

            // Quick Message Templates
            Text(
              'Quick Message Templates',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            ...widget.quickMessages.map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _reasonController.text = msg;
                      _reasonController.selection = TextSelection.fromPosition(
                        TextPosition(offset: _reasonController.text.length),
                      );
                    });
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color:
                          isDark ? const Color(0xFF161E2E) : appColors.card2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark
                            ? Colors.transparent
                            : appColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 13,
                          color: appColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            msg,
                            style: TextStyle(
                              fontSize: 11,
                              color: appColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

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
                  borderSide:
                      BorderSide(color: appColors.primary, width: 1.2),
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
                    onPressed: _isSaving ? null : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: appColors.primary,
                      foregroundColor: Colors.white,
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
                        : const Icon(
                            Icons.save_outlined,
                            size: 18,
                          ),
                    label: Text(
                      _isSaving ? 'Saving...' : 'Save Changes',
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
