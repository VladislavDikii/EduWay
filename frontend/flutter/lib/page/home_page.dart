// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../test_screen.dart';
import '../ticket_history_screen.dart';
import 'ticket_setup_dialog.dart';

class HomePage extends StatefulWidget {
  final String userName;
  final Color surfaceColor;
  final Color textColor;
  final Color subtitleColor;
  final Color primaryBlue;
  final Map<String, String> currentQuote;
  final Function(String) onSubjectTap;
  final VoidCallback onQuoteTap;

  const HomePage({
    super.key,
    required this.userName,
    required this.surfaceColor,
    required this.textColor,
    required this.subtitleColor,
    required this.primaryBlue,
    required this.currentQuote,
    required this.onSubjectTap,
    required this.onQuoteTap,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<dynamic>> _subjectsFuture;
  late Future<List<dynamic>> _lastTicketFuture;

  @override
  void initState() {
    super.initState();
    _reloadSubjects();
    _loadLastTicket();
  }

  void _reloadSubjects() {
    _subjectsFuture = ApiService.fetchSubjects();
  }

  void _loadLastTicket() {
    final user = widget.userName.isNotEmpty
        ? widget.userName
        : (AuthService.username ?? '');
    _lastTicketFuture = ApiService.fetchTicketsHistory(user, limit: 1);
  }

  String _formatDate(String? iso) {
    if (iso == null) return 'Невідомо';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.$y • $hh:$mm';
  }

  Future<void> _startTest(Map subject) async {
    final int subjectId = (subject['id'] as num?)?.toInt() ?? 0;
    final String title = subject['name']?.toString() ?? 'Предмет';
    final int maxQuestions = (subject['questions'] as num?)?.toInt() ?? 0;

    if (maxQuestions < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('У цьому предметі поки немає питань')),
      );
      return;
    }

    final n = await showTicketSetupDialog(
      context,
      subjectName: title,
      maxQuestions: maxQuestions,
    );
    if (n == null || !mounted) return;

    List<dynamic> topics;
    try {
      topics = await ApiService.fetchTopics(subjectId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
      return;
    }

    if (!mounted) return;
    if (topics.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('У цьому предметі поки немає тем')),
      );
      return;
    }

    final counts = distributeAcrossTopics(topics, n);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestScreen(
          topicIds: counts.keys.toList(),
          topicCounts: counts,
          topicTitle: 'Квиток ($n пит.)',
          subjectTitle: title,
          questions: const [],
          startImmediately: true,
         isDarkMode: widget.textColor.computeLuminance() > 0.5,
        ),
      ),
    );

    if (mounted) {
      setState(() {
        _loadLastTicket();
      });
    }
  }
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24.0),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E3A8A), Color(0xFF15131F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16.0),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12.0),
                        decoration: BoxDecoration(
                          color: widget.primaryBlue.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: const Icon(Icons.school,
                            color: Colors.blueAccent, size: 40),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Раді тебе бачити, ${widget.userName}!",
                              style: GoogleFonts.pixelifySans(
                                textStyle: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'EduWay допоможе тобі підготуватися до екзаменів і впевнено скласти їх.',
                              style: GoogleFonts.roboto(
                                  color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Мої предмети',
                          style: GoogleFonts.pixelifySans(
                            textStyle: TextStyle(
                              color: widget.textColor,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Обирай предмет, щоб почати підготовку',
                          style: GoogleFonts.roboto(
                              color: widget.subtitleColor, fontSize: 12),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.add, size: 18, color: Colors.white),
                      label: const Text('Додати предмет',
                          style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.primaryBlue,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FutureBuilder<List<dynamic>>(
                  future: _subjectsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (snapshot.hasError) {
                      final message = snapshot.error
                          .toString()
                          .replaceFirst('Exception: ', '');
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: widget.surfaceColor.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.redAccent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.cloud_off_rounded,
                                color: Colors.redAccent, size: 32),
                            const SizedBox(height: 8),
                            Text(
                              message,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: widget.textColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                setState(() {
                                  _reloadSubjects();
                                });
                              },
                              icon: const Icon(Icons.refresh_rounded,
                                  size: 18, color: Colors.white),
                              label: const Text('Повторити',
                                  style: TextStyle(color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.primaryBlue,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final subjects = snapshot.data ?? [];

                    if (subjects.isEmpty) {
                      return Text('Предмети відсутні',
                          style: TextStyle(color: widget.subtitleColor));
                    }

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.2,
                      ),
                      itemCount: subjects.length,
                      itemBuilder: (context, index) {
                        final subject = subjects[index] as Map;
                        final String title = subject['name'] ?? 'Предмет';
                        final int questionsCount = subject['questions'] ?? 0;

                        final Color iconBg = index % 2 == 0
                            ? widget.primaryBlue
                            : const Color(0xFF7C3AED);

                        return _buildSubjectCard(
                          title: title,
                          questionsCount: '$questionsCount питань',
                          icon: index % 2 == 0
                              ? Icons.calculate_outlined
                              : Icons.account_balance_outlined,
                          iconBgColor: iconBg,
                          onStartTap: () => _startTest(subject),
                          onViewTap: () => widget.onSubjectTap(title),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 1,
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16.0),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TicketHistoryScreen(
                          username: widget.userName,
                          isDark: widget.textColor.computeLuminance() > 0.5,
                        ),
                      ),
                    );
                    if (mounted) {
                      setState(() {
                        _loadLastTicket();
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: widget.surfaceColor.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                        color: widget.textColor.withValues(alpha: 0.05),
                      ),
                    ),
                    child: FutureBuilder<List<dynamic>>(
                      future: _lastTicketFuture,
                      builder: (context, snapshot) {
                        final bool hasError = snapshot.hasError;
                        final list = snapshot.data ?? [];
                        final lastTicket = (!hasError && list.isNotEmpty)
                            ? Map<String, dynamic>.from(list.first as Map)
                            : null;

                        final String topicTitle = hasError
                            ? 'Помилка завантаження'
                            : (lastTicket != null
                                ? (lastTicket['topic']?.toString() ?? 'Тест')
                                : 'Немає пройдених квитків');

                        final bool isFinished = lastTicket != null &&
                            lastTicket['finished_at'] != null;

                        final String dateText = hasError
                            ? 'Натисніть, щоб спробувати ще раз'
                            : (lastTicket != null
                                ? _formatDate((lastTicket['finished_at'] ??
                                        lastTicket['created_at'])
                                    ?.toString())
                                : 'Натисніть, щоб відкрити історію');

                        final String badgeText = hasError
                            ? 'Збій'
                            : (lastTicket == null
                                ? 'Історія'
                                : (isFinished
                                    ? '${lastTicket['score']}/${lastTicket['total']}'
                                    : 'У процесі'));

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      hasError
                                          ? Icons.error_outline_rounded
                                          : Icons.access_time_rounded,
                                      color: hasError
                                          ? Colors.redAccent
                                          : Colors.blueAccent,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Останній квиток',
                                      style: TextStyle(
                                        color: widget.textColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: widget.subtitleColor,
                                  size: 18,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              topicTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: widget.textColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    dateText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: widget.subtitleColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (hasError
                                            ? Colors.redAccent
                                            : const Color(0xFF6D28D9))
                                        .withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: hasError
                                          ? Colors.redAccent
                                          : const Color(0xFFA78BFA),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: widget.onQuoteTap,
                  borderRadius: BorderRadius.circular(16.0),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      color: widget.surfaceColor.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                          color: widget.textColor.withValues(alpha: 0.05)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('“',
                            style: TextStyle(
                                color: Colors.blue,
                                fontSize: 36,
                                height: 0.8,
                                fontFamily: 'serif')),
                        Text(widget.currentQuote['text']!,
                            style: TextStyle(
                                color: widget.textColor,
                                fontSize: 12,
                                fontStyle: FontStyle.italic)),
                        const SizedBox(height: 8),
                        Text(widget.currentQuote['author']!,
                            style: TextStyle(
                                color: widget.subtitleColor, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectCard({
    required String title,
    required String questionsCount,
    required IconData icon,
    required Color iconBgColor,
    required VoidCallback onStartTap,
    required VoidCallback onViewTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: widget.surfaceColor.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: widget.textColor.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10.0),
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              IconButton(
                icon: Icon(Icons.more_vert,
                    color: widget.subtitleColor, size: 18),
                onPressed: () {},
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.roboto(
                color: widget.textColor,
                fontWeight: FontWeight.bold,
                fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(questionsCount,
              style: GoogleFonts.roboto(
                  color: widget.subtitleColor, fontSize: 12)),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: onStartTap,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.primaryBlue,
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.play_arrow_rounded,
                            size: 16, color: Colors.white),
                        SizedBox(width: 4),
                        Text('Тест',
                            style:
                                TextStyle(fontSize: 11, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onViewTap,
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    side: BorderSide(
                        color: widget.subtitleColor.withValues(alpha: 0.3)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.article_outlined,
                            size: 16, color: widget.textColor),
                        const SizedBox(width: 4),
                        Text('Теми',
                            style: TextStyle(
                                fontSize: 11, color: widget.textColor)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
