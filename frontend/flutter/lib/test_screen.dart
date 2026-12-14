// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'dart:async';

class TestScreen extends StatefulWidget {
  final List<int> topicIds;
  final String topicTitle;
  final List<dynamic> dynamicQuestions;
  final String subjectTitle;
  final bool startImmediately;
  final bool isDarkMode;

  final Map<int, int>? topicCounts;

  const TestScreen({
    super.key,
    required this.topicIds,
    required List<dynamic> questions,
    required this.topicTitle,
    required this.subjectTitle,
    this.startImmediately = false,
    this.isDarkMode = true,
    this.topicCounts,
  }) : dynamicQuestions = questions;

  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  static const int _singleTopicSize = 5;
  static const int _allQuestions = 50;

  bool _isTestingMode = false;
  bool _loading = false;

  // Кеш уже створених квитків по topicId, щоб не плодити «сиріт» при повторній спробі
  final Map<int, Map<String, dynamic>> _drawnByTopic = {};

  List<Map<String, dynamic>> _runQuestions = [];
  final List<Map<String, dynamic>> _answers = [];
  final List<int> _ticketIds = [];
  final Set<int> _submittedIds = {};
  int _score = 0;
  int _total = 0;

  int _item = 0;
  int? _selected;

  // самоперевірка (SCRUM-22): після «Перевірити» показуємо правильну відповідь
  bool _checked = false;
  bool _checking = false;
  int? _correctIndex;

  Timer? _timer;
  int _secondsElapsed = 0;

  // Палітра під поточну тему
  Color get _bgColor =>
      widget.isDarkMode ? const Color(0xFF0E1224) : const Color(0xFFF4F6F9);
  Color get _surfaceColor =>
      widget.isDarkMode ? const Color(0xFF15131F) : Colors.white;
  Color get _textColor =>
      widget.isDarkMode ? Colors.white : const Color(0xFF1C1E22);
  Color get _subTextColor =>
      widget.isDarkMode ? Colors.white70 : const Color(0xFF6B7280);
  Color get _borderColor => widget.isDarkMode
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.black.withValues(alpha: 0.12);
  Color get _greenAccent =>
      widget.isDarkMode ? Colors.greenAccent : const Color(0xFF15803D);
  Color get _redAccent =>
      widget.isDarkMode ? Colors.redAccent : const Color(0xFFDC2626);

  void _startTimer() {
    _timer?.cancel();
    _secondsElapsed = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsElapsed++;
        });
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  String get _formattedTime {
    final minutes = (_secondsElapsed ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsElapsed % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void initState() {
    super.initState();
    if (widget.startImmediately) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startTicket());
    }
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  int _safeParseInt(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  int _getCorrectIndex(Map q) {
    final raw = q['correctIndex'] ?? q['correct_index'] ?? q['correct'];
    return _safeParseInt(raw);
  }

  List<String> _getOptions(Map q) {
    final rawOpts = q['options'] ?? q['answers'];
    if (rawOpts is List) {
      return rawOpts.map((e) => e.toString()).toList();
    }
    return [];
  }

  String _getQuestionText(Map q) {
    final text = q['question'] ?? q['text'] ?? q['title'];
    return text?.toString() ?? 'Питання без тексту';
  }

  Future<void> _startTicket() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final user = AuthService.username;
    if (user == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Спочатку увійди в акаунт')));
      if (widget.startImmediately) navigator.pop();
      return;
    }

    setState(() => _loading = true);
    try {
      for (final topicId in widget.topicIds) {
        if (_drawnByTopic.containsKey(topicId)) continue;
        final count = widget.topicCounts?[topicId] ??
            (widget.topicIds.length == 1 ? _singleTopicSize : _allQuestions);
        final data = await ApiService.drawTicket(user, topicId, count);
        _drawnByTopic[topicId] = data;
      }

      final ids = <int>[];
      final all = <Map<String, dynamic>>[];

      for (final topicId in widget.topicIds) {
        final data = _drawnByTopic[topicId]!;
        final ticketId = data['ticket_id'] as int;
        ids.add(ticketId);

        for (final q in data['questions'] as List) {
          final m = Map<String, dynamic>.from(q as Map);
          m['ticket_id'] = ticketId;
          all.add(m);
        }
      }

      _drawnByTopic.clear();
      all.shuffle();

      if (!mounted) return;
      setState(() {
        _ticketIds
          ..clear()
          ..addAll(ids);
        _submittedIds.clear();
        _runQuestions = all;
        _answers.clear();
        _score = 0;
        _total = 0;
        _item = 0;
        _selected = null;
        _resetCheck();
        _isTestingMode = true;
        _loading = false;
      });
      _startTimer();
    } catch (e) {
      debugPrint('Draw ticket error: $e');
      if (!mounted) return;
      setState(() => _loading = false);

      final createdCount = _drawnByTopic.length;
      final totalTopics = widget.topicIds.length;
      final msg = createdCount > 0
          ? 'Створено $createdCount з $totalTopics частин квитка, але стався збій мережі. Повторити для решти тем?'
          : 'Не вдалося створити квиток. Спробувати ще раз?';

      final retry = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surfaceColor,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Помилка створення квитка',
              style: TextStyle(color: _textColor)),
          content: Text(msg, style: TextStyle(color: _subTextColor)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Скасувати', style: TextStyle(color: _subTextColor)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
              ),
              child: const Text('Повторити',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (!mounted) return;
      if (retry == true) {
        await _startTicket();
      } else if (widget.startImmediately) {
        navigator.pop();
      }
    }
  }
  void _resetCheck() {
    _checked = false;
    _checking = false;
    _correctIndex = null;
  }

  Future<void> _checkAnswer() async {
    if (_selected == null || _checked || _checking) return;
    final q = _runQuestions[_item];
    final questionId = _safeParseInt(q['id'] ?? q['question_id']);
    final item = _item;

    setState(() => _checking = true);
    try {
      final correct = await ApiService.fetchCorrectIndex(questionId);
      if (!mounted || item != _item) return;
      setState(() {
        _correctIndex = correct;
        _checked = true;
        _checking = false;
      });
    } catch (e) {
      debugPrint('Check answer error: $e');
      if (!mounted) return;
      setState(() => _checking = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не вдалося перевірити відповідь')));
    }
  }

  Future<void> _nextQuestion() async {
    final q = _runQuestions[_item];

    final currentAnswer = {
      'ticket_id': q['ticket_id'],
      'question_id': q['id'],
      'chosen_index': _selected,
    };

    if (_item < _runQuestions.length - 1) {
      setState(() {
        _answers.add(currentAnswer);
        _item++;
        _selected = null;
        _resetCheck();
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final allAnswers = List<Map<String, dynamic>>.from(_answers)
        ..add(currentAnswer);

      for (final ticketId in _ticketIds) {
        if (_submittedIds.contains(ticketId)) continue;

        final mine = allAnswers
            .where((a) => a['ticket_id'] == ticketId)
            .map<Map<String, dynamic>>((a) => {
                  'question_id': a['question_id'],
                  'chosen_index': a['chosen_index'],
                })
            .toList();

        final result = await ApiService.submitTicket(
            ticketId, AuthService.username ?? '', mine,
            timeSpent: _secondsElapsed);
        _submittedIds.add(ticketId);
        _score += result['score'] as int;
        _total += result['total'] as int;
      }
      _stopTimer();

      if (!mounted) return;
      setState(() {
        _answers.add(currentAnswer);
        _loading = false;
      });
      _showResultDialog(_score, _total);
    } catch (e) {
      debugPrint('Submit error: $e');
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Не вдалося зберегти результат, спробуй ще раз')));
    }
  }

  void _showResultDialog(int score, int total) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: _surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Тест завершено!',
          style: GoogleFonts.pixelifySans(color: _textColor, fontSize: 24),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Твій результат: $score з $total правильних відповідей!',
              style: TextStyle(color: _subTextColor, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Витрачений час: $_formattedTime',
              style: TextStyle(
                color: _textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
            ),
            child:
                const Text('На головну', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmExit() async {
    if (!_isTestingMode) return true;

    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Вийти з квитка?', style: TextStyle(color: _textColor)),
        content: Text(
          'Ваш поточний прогрес у квитку буде втрачено.',
          style: TextStyle(color: _subTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Продовжити', style: TextStyle(color: _subTextColor)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Вийти', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return shouldLeave ?? false;
  }

  Future<void> _exitTicket() async {
    final leave = await _confirmExit();
    if (!leave || !mounted) return;
    _stopTimer();
    setState(() {
      _isTestingMode = false;
      _drawnByTopic.clear();
      _ticketIds.clear();
      _submittedIds.clear();
      _runQuestions = [];
      _answers.clear();
      _item = 0;
      _selected = null;
      _resetCheck();
    });
    if (widget.startImmediately && mounted) {
      Navigator.pop(context);
    }
  }
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isTestingMode,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && _isTestingMode) {
          await _exitTicket();
        }
      },
      child: Scaffold(
        backgroundColor: _bgColor,
        appBar: AppBar(
          backgroundColor: _surfaceColor,
          elevation: widget.isDarkMode ? 0 : 1,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textColor),
            onPressed: () async {
              if (_isTestingMode) {
                await _exitTicket();
              } else {
                Navigator.pop(context);
              }
            },
          ),
          title: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _textColor.withValues(alpha: 0.4),
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.subjectTitle,
                  style: TextStyle(color: _textColor, fontSize: 13),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _textColor.withValues(alpha: 0.4),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.topicTitle,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.pixelifySans(
                        color: _textColor, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            if (_isTestingMode)
              Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _textColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_outlined,
                            color: _subTextColor, size: 16),
                        const SizedBox(width: 4),
                        Text(
                          _formattedTime,
                          style: TextStyle(
                            color: _textColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: _isTestingMode
                  ? _buildTestMode()
                  : (widget.startImmediately
                      ? const Center(child: CircularProgressIndicator())
                      : _buildOverviewMode()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewMode() {
    if (widget.dynamicQuestions.isEmpty) {
      return Center(
        child: Text(
          'У цій темі поки немає завантажених питань.',
          style: TextStyle(color: _subTextColor, fontSize: 16),
        ),
      );
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    final int crossAxisCount = screenWidth < 700 ? 1 : 2;

    return Stack(
      children: [
        GridView.builder(
          padding: const EdgeInsets.only(bottom: 80.0),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: crossAxisCount == 1 ? 2.2 : 1.6,
          ),
          itemCount: widget.dynamicQuestions.length,
          itemBuilder: (context, qIndex) {
            final rawQ = widget.dynamicQuestions[qIndex];
            final Map q = (rawQ is Map) ? rawQ : {};

            final String questionText = _getQuestionText(q);
            final List<String> options = _getOptions(q);
            final int rawIdx = _getCorrectIndex(q);

            final int correctIdx =
                (rawIdx < options.length && rawIdx >= 0) ? rawIdx : 0;
            final String answerText =
                options.isNotEmpty ? options[correctIdx] : 'Варіанти відсутні';

            return Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: _surfaceColor,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: _borderColor),
                boxShadow: widget.isDarkMode
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Питання ${qIndex + 1}',
                    style: TextStyle(
                        color: _subTextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    questionText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: _textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.bold),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Divider(color: _borderColor, height: 1),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Відповідь: $answerText',
                        style: TextStyle(
                            color: _greenAccent,
                            fontSize: 14,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          bottom: 16,
          left: 0,
          right: 0,
          child: Center(
            child: SizedBox(
              width: 180,
              height: 50,
              child: ElevatedButton(
                onPressed: _loading ? null : _startTicket,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: widget.isDarkMode
                          ? Colors.white38
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  elevation: 8,
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        'START',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildTestMode() {
    if (_runQuestions.isEmpty) {
      return Center(
        child: Text('Питань немає', style: TextStyle(color: _textColor)),
      );
    }

    final Map currentQuestion = _runQuestions[_item];

    final int total = _runQuestions.length;
    final double progress = (_item + 1) / total;
    final String questionText = _getQuestionText(currentQuestion);
    final List<String> options = _getOptions(currentQuestion);
    final bool isLast = _item == total - 1;
    final Color disabledTextColor =
        widget.isDarkMode ? Colors.white38 : Colors.black38;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Питання ${_item + 1} з $total',
                  style: TextStyle(
                      color: _subTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: _textColor.withValues(alpha: 0.1),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20.0),
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    questionText,
                    style: GoogleFonts.roboto(
                        color: _textColor,
                        fontSize: 19,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 16),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final isSelected = _selected == index;
                    final isCorrectOption =
                        _checked && _correctIndex == index;
                    final isWrongSelected =
                        _checked && isSelected && _correctIndex != index;
                    final Color accent = isCorrectOption
                        ? _greenAccent
                        : isWrongSelected
                            ? _redAccent
                            : const Color(0xFF2563EB);
                    final bool highlighted = isSelected || isCorrectOption;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: highlighted
                            ? accent.withValues(alpha: 0.15)
                            : _surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: highlighted ? accent : _borderColor,
                          width: highlighted ? 2 : 1,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 2),
                        leading: CircleAvatar(
                          backgroundColor: highlighted
                              ? accent
                              : _textColor.withValues(alpha: 0.08),
                          child: Text(
                            String.fromCharCode(65 + index),
                            style: TextStyle(
                              color: highlighted
                                  ? (isCorrectOption && widget.isDarkMode
                                      ? Colors.black
                                      : Colors.white)
                                  : _subTextColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          options[index],
                          style: TextStyle(
                              color: _textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w500),
                        ),
                        trailing: isCorrectOption
                            ? Icon(Icons.check_circle, color: _greenAccent)
                            : isWrongSelected
                                ? Icon(Icons.cancel, color: _redAccent)
                                : null,
                        onTap: _checked
                            ? null
                            : () {
                                setState(() {
                                  _selected = index;
                                });
                              },
                      ),
                    );
                  },
                ),
                if (_checked) ...[
                  const SizedBox(height: 6),
                  _buildComparison(options),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: _loading ? null : _exitTicket,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _redAccent),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  'Вийти',
                  style: TextStyle(
                      color: _redAccent,
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: (_selected != null &&
                          !_checked &&
                          !_checking &&
                          !_loading)
                      ? _checkAnswer
                      : null,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: (_selected != null && !_checked)
                          ? _greenAccent
                          : _borderColor,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _checking
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: _greenAccent),
                        )
                      : Text(
                          'Перевірити',
                          style: TextStyle(
                            color: (_selected != null && !_checked)
                                ? _greenAccent
                                : disabledTextColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed:
                      (_selected != null && !_loading) ? _nextQuestion : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    disabledBackgroundColor:
                        _textColor.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          isLast ? 'Завершити тест' : 'Далі',
                          style: TextStyle(
                            color: _selected != null
                                ? Colors.white
                                : disabledTextColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildComparison(List<String> options) {
    String textOf(int? i) =>
        (i != null && i >= 0 && i < options.length) ? options[i] : '—';
    final bool isCorrect = _correctIndex != null && _selected == _correctIndex;

    Widget card(String label, int? idx, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      color: color, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                idx == null
                    ? 'Правильна відповідь недоступна'
                    : '${String.fromCharCode(65 + idx)}. ${textOf(idx)}',
                style: TextStyle(color: _textColor, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card('Твоя відповідь', _selected,
            isCorrect ? _greenAccent : _redAccent),
        const SizedBox(width: 12),
        card('Правильна відповідь', _correctIndex, _greenAccent),
      ],
    );
  }
}
