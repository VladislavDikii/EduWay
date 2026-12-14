import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:particles_fly/particles_fly.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/cupertino.dart';

import 'services/api_service.dart';
import 'page/home_page.dart';
import 'page/topics_page.dart';
import 'page/profile_page.dart';
import 'page/change_username_dialog.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  const HomeScreen({
    super.key,
    this.userName = 'Студент',
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isDarkMode = true;
  String _selectedTab = 'Home';
  String _selectedSubject = 'Математичний аналіз';
  late Map<String, String> _currentQuote;
  late String _userName;

  final List<Map<String, String>> _educationQuotes = [
    {
      'text': '"Наука — це організоване знання. Мудрість — це організоване життя."',
      'author': '— Іммануїл Кант'
    },
    {
      'text': '"Важливо не припиняти ставити запитання. Допитливість має власну причину існування."',
      'author': '— Альберт Ейнштейн'
    },
    {
      'text': '"Те, що ми знаємо — обмежене, а те, чого не знаємо — нескінченне."',
      'author': '— Ален Лазар Ампер'
    },
    {
      'text': '"Ніде нічому не навчишся, якщо не любиш свою справу."',
      'author': '— Галілео Галілей'
    },
    {
      'text': '"Знання — це сила, дія — це перемога."',
      'author': '— Френсіс Бекон'
    },
  ];

  @override
  void initState() {
    super.initState();
    _userName = widget.userName;
    _educationQuotes.shuffle();
    _currentQuote = _educationQuotes.first;
  }

  Future<List<dynamic>> _fetchQuestions(int topicId) {
    return ApiService.fetchQuestions(topicId);
  }

  Future<List<dynamic>> _fetchTopicsForSubject(String subjectName) async {
    final subjects = await ApiService.fetchSubjects();
    final matched = subjects.cast<Map>().where(
          (s) => s['name']?.toString() == subjectName,
        );
    final int subjectId = matched.isNotEmpty
        ? (matched.first['id'] as num).toInt()
        : (subjectName == 'Історія України' ? 2 : 1);
    return ApiService.fetchTopics(subjectId);
  }

  void _openSubjectTopics(String subjectName) {
    setState(() {
      _selectedSubject = subjectName;
      _selectedTab = 'Topics';
    });
  }

  void changeTab(String newTab) {
    setState(() {
      _selectedTab = newTab;
    });
  }

  Future<void> _openChangeUsername() async {
    final newName = await showChangeUsernameDialog(
      context,
      currentName: _userName,
    );
    if (newName == null || !mounted) return;
    setState(() {
      _userName = newName;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ім\'я користувача змінено')),
    );
  }

  void _onQuoteTap() {
    setState(() {
      final availableQuotes =
          _educationQuotes.where((q) => q != _currentQuote).toList();
      availableQuotes.shuffle();
      _currentQuote = availableQuotes.first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final double screenHeight = MediaQuery.of(context).size.height;

    final backgroundColor =
        _isDarkMode ? const Color(0xFF0E1224) : const Color(0xFFF4F6F9);
    final surfaceColor =
        _isDarkMode ? const Color(0xFF15131F) : Colors.white;
    final textColor =
        _isDarkMode ? Colors.white : const Color(0xFF1C1E22);
    final subtitleColor =
        _isDarkMode ? const Color(0xFF8A94A6) : const Color(0xFF6B7280);
    final iconColor =
        _isDarkMode ? Colors.white : const Color(0xFF1C1E22);
    const primaryBlue = Color(0xFF2563EB);

    final bool isHomeActive = _selectedTab == 'Home';
    final bool isTopicsActive = _selectedTab == 'Topics';
    final bool isYouActive = _selectedTab == 'You';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      color: backgroundColor,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            ParticlesFly(
              key: ValueKey(_isDarkMode),
              height: screenHeight,
              width: screenWidth,
              connectDots: true,
              numberOfParticles: 35,
              particleColor: _isDarkMode
                  ? Colors.white.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.2),
              maxParticleSize: 2.5,
              speedOfParticles: 0.8,
              lineColor: _isDarkMode
                  ? const Color.fromARGB(255, 252, 252, 252)
                      .withValues(alpha: 0.15)
                  : Colors.black.withValues(alpha: 0.08),
            ),
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
                child: Container(color: Colors.transparent),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    margin: const EdgeInsets.only(
                        left: 16.0, right: 16.0, top: 12.0, bottom: 8.0),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24.0, vertical: 10.0),
                    decoration: BoxDecoration(
                      color: surfaceColor.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                        color: _isDarkMode
                            ? const Color.fromARGB(255, 68, 73, 99)
                            : Colors.black.withValues(alpha: 0.1),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 12,
                          spreadRadius: 1,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              'EduWay',
                              style: GoogleFonts.pixelifySans(
                                textStyle: TextStyle(
                                  color: textColor,
                                  fontSize: 35,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            NavItem(
                              title: 'Home',
                              icon: CupertinoIcons.home,
                              isActive: isHomeActive,
                              textColor: textColor,
                              onTap: () => changeTab('Home'),
                            ),
                            const SizedBox(width: 12),
                            NavItem(
                              title: 'Topics',
                              icon: CupertinoIcons.doc_on_doc,
                              isActive: isTopicsActive,
                              textColor: textColor,
                              onTap: () => changeTab('Topics'),
                            ),
                            const SizedBox(width: 12),
                            NavItem(
                              title: 'You',
                              icon: CupertinoIcons.person,
                              isActive: isYouActive,
                              textColor: textColor,
                              onTap: () => changeTab('You'),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 300),
                                child: Icon(
                                  _isDarkMode
                                      ? Icons.light_mode
                                      : Icons.dark_mode,
                                  key: ValueKey(_isDarkMode),
                                  color: iconColor,
                                ),
                              ),
                              onPressed: () {
                                setState(() {
                                  _isDarkMode = !_isDarkMode;
                                });
                              },
                            ),
                            IconButton(
                              onPressed: _openChangeUsername,
                              tooltip: 'Змінити ім\'я',
                              icon: Icon(Icons.settings_rounded,
                                  color: iconColor),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(
                          left: 16.0, right: 16.0, bottom: 16.0, top: 8.0),
                      child: _buildBodyContent(
                          surfaceColor, textColor, subtitleColor, primaryBlue),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyContent(Color surfaceColor, Color textColor,
      Color subtitleColor, Color primaryBlue) {
    switch (_selectedTab) {
      case 'Topics':
        return TopicsPage(
          selectedSubject: _selectedSubject,
          userName: _userName,
          surfaceColor: surfaceColor,
          textColor: textColor,
          subtitleColor: subtitleColor,
          isDarkMode: _isDarkMode,
          fetchTopics: _fetchTopicsForSubject,
          fetchQuestions: _fetchQuestions,
        );
      case 'You':
        return ProfilePage(
          userName: _userName,
          surfaceColor: surfaceColor,
          textColor: textColor,
        );
      case 'Home':
      default:
        return HomePage(
          userName: _userName,
          surfaceColor: surfaceColor,
          textColor: textColor,
          subtitleColor: subtitleColor,
          primaryBlue: primaryBlue,
          currentQuote: _currentQuote,
          onSubjectTap: _openSubjectTopics,
          onQuoteTap: _onQuoteTap,
        );
    }
  }
}

class NavItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isActive;
  final Color textColor;
  final VoidCallback onTap;

  const NavItem({
    super.key,
    required this.title,
    required this.icon,
    required this.isActive,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = textColor == Colors.white
        ? const Color.fromARGB(255, 64, 82, 247)
        : const Color(0xFF2563EB);
    final inactiveColor = textColor.withValues(alpha: 0.6);

    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(
        icon,
        color: isActive ? activeColor : inactiveColor,
        size: 18,
      ),
      label: Text(
        title,
        style: TextStyle(
          color: isActive ? activeColor : textColor,
          fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
        ),
      ),
    );
  }
}
