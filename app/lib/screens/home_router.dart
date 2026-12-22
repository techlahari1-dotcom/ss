import 'package:flutter/material.dart';
import '../core/session.dart';
import '../widgets/shell.dart';
import 'admin/overview.dart';
import 'admin/students.dart';
import 'admin/fees.dart';
import 'admin/marksheet.dart';
import 'admin/timetable.dart';
import 'parent/parent_pages.dart';
import 'shared/messages.dart';
import 'shared/notices.dart';
import 'shared/settings.dart';
import 'teacher/teacher_pages.dart';

class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});
  @override
  Widget build(BuildContext context) {
    switch (context.session.role) {
      case 'PRINCIPAL':
      case 'OFFICE':
        return AdminShell(items: [
          NavItem(Icons.dashboard_rounded, 'Overview', (_) => const OverviewPage()),
          NavItem(Icons.school_rounded, 'Students', (_) => const StudentsPage()),
          NavItem(Icons.currency_rupee_rounded, 'Fees', (_) => const FeesPage()),
          NavItem(Icons.fact_check_rounded, 'Marksheet', (_) => const MarksheetPage()),
          NavItem(Icons.calendar_month_rounded, 'Timetable', (_) => const TimetablePage()),
          NavItem(Icons.campaign_rounded, 'Notices', (_) => const NoticesPage()),
          NavItem(Icons.chat_bubble_rounded, 'Messages', (_) => const MessagesPage()),
          NavItem(Icons.settings_rounded, 'Settings', (_) => const SettingsPage()),
        ]);
      case 'TEACHER':
        return MobileShell(items: [
          NavItem(Icons.home_rounded, 'Home', (_) => const TeacherHome()),
          NavItem(Icons.how_to_reg_rounded, 'Attendance', (_) => const TeacherAttendance()),
          NavItem(Icons.edit_note_rounded, 'Marks', (_) => const TeacherMarks()),
          NavItem(Icons.menu_book_rounded, 'Homework', (_) => const TeacherHomework()),
          NavItem(Icons.chat_bubble_rounded, 'Chat', (_) => const MessagesPage()),
        ]);
      case 'PARENT':
        return MobileShell(items: [
          NavItem(Icons.home_rounded, 'Home', (_) => const ParentHome()),
          NavItem(Icons.emoji_events_rounded, 'Results', (_) => const ParentResults()),
          NavItem(Icons.currency_rupee_rounded, 'Fees', (_) => const ParentFees()),
          NavItem(Icons.chat_bubble_rounded, 'Chat', (_) => const MessagesPage()),
          NavItem(Icons.campaign_rounded, 'Notices', (_) => const NoticesPage()),
        ]);
      default:
        return const Scaffold(body: Center(child: Text('This account type is not supported.')));
    }
  }
}
