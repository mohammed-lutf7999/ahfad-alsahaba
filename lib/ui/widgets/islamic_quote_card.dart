import 'package:flutter/material.dart';

import '../../core/theme/app_custom_theme.dart';
import '../../data/models/quote_model.dart';
import 'islamic_quote_sheet.dart';

/// كبسولة نور وهداية المدمجة المتجاوبة بالهوية الملكية الأندلسية
/// توفر قراءة رشيقة للأقوال المأثورة بمساحة رأسية محسوبة (~92px)
/// مع إمكانية النقر لقراءة المقولة كاملة ونسخها أو مشاركتها كبطاقة مصوّرة
class IslamicQuoteCard extends StatefulWidget {
  final List<Quote> quotes;

  const IslamicQuoteCard({
    super.key,
    required this.quotes,
  });

  @override
  State<IslamicQuoteCard> createState() => _IslamicQuoteCardState();
}

class _IslamicQuoteCardState extends State<IslamicQuoteCard> {
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.quotes.isEmpty) {
      return const SizedBox.shrink();
    }

    final customTheme = AppCustomTheme.of(context);

    return SizedBox(
      height: 92,
      child: PageView.builder(
        controller: _pageController,
        itemCount: widget.quotes.length,
        onPageChanged: (index) {
          setState(() {
            _currentPage = index;
          });
        },
        itemBuilder: (context, index) {
          final quote = widget.quotes[index];
          return GestureDetector(
            onTap: () => showFullIslamicQuoteSheet(context, quote),
            behavior: HitTestBehavior.opaque,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: customTheme.sovereignAccent.withValues(alpha: 0.35),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '✨',
                              style: TextStyle(
                                fontSize: 11,
                                color: customTheme.sovereignAccent,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'قَبَس من نور • ${quote.title}',
                                style: TextStyle(
                                  color: customTheme.sovereignAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          widget.quotes.length,
                          (dotIndex) => AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(left: 3),
                            width: _currentPage == dotIndex ? 14 : 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _currentPage == dotIndex
                                  ? customTheme.sovereignAccent
                                  : Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(2),
                              boxShadow: _currentPage == dotIndex
                                  ? [
                                      BoxShadow(
                                        color: customTheme.sovereignAccent
                                            .withValues(alpha: 0.5),
                                        blurRadius: 4,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '« ${quote.text} »',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontFamily: 'Cairo',
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          '— ${quote.author}  •  ${quote.reference}',
                          style: TextStyle(
                            color: customTheme.textMuted,
                            fontSize: 10,
                            fontFamily: 'Cairo',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
