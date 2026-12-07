import 'package:InstiApp/src/utils/responsive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Responsive keeps both the instance and static scaling APIs',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(822, 1834)),
      child: Builder(builder: (context) {
        ctx = context;
        return const SizedBox();
      }),
    ));

    // Instance API: 411 x 914 design.
    final r = Responsive(ctx);
    expect(r.w(100), closeTo(200, 1e-9));
    expect(r.h(100), closeTo(200.656455, 1e-6));
    expect(r.sp(10), closeTo(20, 1e-9));
    expect(Responsive(ctx, bottomPadding: 6).h(914), closeTo(1828, 1e-9));

    // Static API: 412 x 917 design.
    expect(Responsive.width(412, ctx), closeTo(822, 1e-9));
    expect(Responsive.height(917, ctx), closeTo(1834, 1e-9));
    expect(Responsive.text(206, ctx), closeTo(411, 1e-9));
  });
}
