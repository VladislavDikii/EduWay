import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../test_screen.dart';

class TopicsPage extends StatefulWidget {
  final String selectedSubject;
  final String userName;
  final Color surfaceColor;
  final Color textColor;
  final Color subtitleColor;
  final bool isDarkMode;
  final Future<List<dynamic>> Function(String) fetchTopics;
  final Future<List<dynamic>> Function(int) fetchQuestions;

  const TopicsPage({
    super.key,
    required this.selectedSubject,
    required this.userName,
    required this.surfaceColor,
    required this.textColor,
    required this.subtitleColor,
    required this.isDarkMode,
    required this.fetchTopics,
    required this.fetchQuestions,
  });

  @override
  State<TopicsPage> createState() => _TopicsPageState();
}

class _TopicsPageState extends State<TopicsPage> {
  late Future<List<dynamic>> _topicsFuture;
  bool _loadingQuestions = false;

  @override
  void initState() {
    super.initState();
    _reloadTopics();
  }

  @override
  void didUpdateWidget(covariant TopicsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSubject != widget.selectedSubject) {
      _reloadTopics();
    }
  }

  void _reloadTopics() {
    _topicsFuture = widget.fetchTopics(widget.selectedSubject);
  }

  Future<void> _openTopic(int realTopicId, String topicName) async {
    if (_loadingQuestions) return;
    setState(() => _loadingQuestions = true);
    try {
      final questions = await widget.fetchQuestions(realTopicId);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TestScreen(
            topicIds: [realTopicId],
            topicTitle: topicName,
            subjectTitle: widget.selectedSubject,
            questions: questions,
            isDarkMode: widget.isDarkMode,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingQuestions = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _topicsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          final message =
              snapshot.error.toString().replaceFirst('Exception: ', '');
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded,
                    color: Colors.redAccent, size: 40),
                const SizedBox(height: 12),
                Text(
                  'Помилка завантаження тем: $message',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 15),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _reloadTopics();
                    });
                  },
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  label: const Text('Повторити',
                      style: TextStyle(color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          );
        }

        final dbTopics = snapshot.data ?? [];

        return SingleChildScrollView(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: widget.surfaceColor.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: widget.isDarkMode
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.05),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.selectedSubject,
                  style: GoogleFonts.pixelifySans(
                    textStyle: TextStyle(
                      color: widget.textColor,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Обирайте тему для перегляду та проходження квитків:',
                  style: TextStyle(color: widget.subtitleColor, fontSize: 14),
                ),
                const SizedBox(height: 20),
                if (dbTopics.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20.0),
                    child: Text(
                      'Теми не знайдені.',
                      style: TextStyle(color: widget.subtitleColor),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: dbTopics.length,
                    itemBuilder: (context, index) {
                      final topicData = dbTopics[index];
                      final int realTopicId = topicData['id'] ?? (index + 1);
                      final int pos = topicData['pos'] ?? (index + 1);

                      final String topicName =
                          topicData['name'] ?? 'Тема $pos';
                      final String formattedTopicTitle =
                          'Тема $pos: $topicName';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: widget.isDarkMode
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: widget.isDarkMode
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.1),
                          ),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF2563EB),
                            child: Text(
                              '$pos',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            formattedTopicTitle,
                            style: TextStyle(
                              color: widget.textColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: widget.subtitleColor,
                            size: 16,
                          ),
                          onTap: () => _openTopic(realTopicId, topicName),
                        ),
                      );
                    },
                  ),
                if (dbTopics.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                     Navigator.of(context).push(
                       MaterialPageRoute(
                         builder: (context) => TestScreen(
                           topicIds: dbTopics
                               .map<int>((t) => t['id'] as int)
                               .toList(),
                           topicTitle: 'Усі теми',
                           subjectTitle: widget.selectedSubject,
                           questions: const [],
                           startImmediately: true,
                           isDarkMode: widget.isDarkMode,
                         ),
                       ),
                     );

                      },
                      icon: const Icon(Icons.play_arrow_rounded,
                          color: Colors.white),
                      label: const Text(
                        'START (Пройти всі теми)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
