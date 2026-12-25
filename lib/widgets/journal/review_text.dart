import 'package:imoyu/models/day_review.dart';
import 'package:imoyu/widgets/common/style.dart';
import 'package:material_ui/material_ui.dart';

class ReviewText extends StatefulWidget {
  final DayReview review;
  const ReviewText(this.review, {super.key});
  @override
  State<ReviewText> createState() => _ReviewTextState();
}

class _ReviewTextState extends State<ReviewText> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final review = widget.review, lines = review.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        t(review.headline, 15),
        for (final line in lines.take(expanded ? lines.length : 1))
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: t(line, 14, w: FontWeight.w500),
          ),
        if (lines.length > 1)
          InkWell(
            onTap: () => setState(() => expanded = !expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  t(
                    expanded ? '收起点评' : '再看${lines.length - 1}条点评',
                    14,
                    color: blue,
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: blue,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
